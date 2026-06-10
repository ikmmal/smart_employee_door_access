import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/attendance_record.dart';

/// Service for managing attendance records with Firestore
class AttendanceService {
  static final AttendanceService _instance = AttendanceService._internal();
  factory AttendanceService() => _instance;
  AttendanceService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collection = 'attendance';

  String _buildDayKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year$month$day';
  }

  String _buildDailyDocId(String visitorId, DateTime date) {
    return '${visitorId}_${_buildDayKey(date)}';
  }

  /// New check-in sessions use a unique id so multiple in/out pairs are
  /// allowed on the same calendar day.
  String _buildSessionDocId(String visitorId, DateTime when) {
    return '${visitorId}_${_buildDayKey(when)}_${when.millisecondsSinceEpoch}';
  }

  bool _isSameDay(DateTime left, DateTime right) {
    return left.year == right.year &&
        left.month == right.month &&
        left.day == right.day;
  }

  /// Record check-in for an employee
  Future<AttendanceRecord> recordCheckIn({
    required String visitorId,
    required String location,
    String? nfcTagId,
    String? userUid,
    String? employeeId,
    String? userEmail,
    String? userName,
    List<String> identityKeys = const [],
  }) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final normalizedIdentityKeys = _normalizedIdentityKeys(
      visitorId,
      identityKeys,
    );
    
    final openSession = await getTodayRecord(
      visitorId,
      identityKeys: identityKeys,
    );

    if (openSession != null) {
      throw Exception('Already checked in. Please check out first.');
    }

    // Create new session record (multiple sessions per day allowed).
    final docRef = _firestore
        .collection(_collection)
        .doc(_buildSessionDocId(visitorId, now));
    final record = AttendanceRecord(
      id: docRef.id,
      visitorId: visitorId,
      userUid: userUid,
      employeeId: employeeId,
      userEmail: userEmail,
      userName: userName,
      identityKeys: normalizedIdentityKeys,
      date: today,
      checkInTime: now,
      location: location,
      nfcTagId: nfcTagId,
      isVerified: true,
    );
    
    await docRef.set(record.toFirestore());
    return record;
  }

  /// Record check-out for an employee
  Future<AttendanceRecord> recordCheckOut({
    required String visitorId,
    String? nfcTagId,
    String? userUid,
    String? employeeId,
    String? userEmail,
    String? userName,
    List<String> identityKeys = const [],
  }) async {
    final now = DateTime.now();
    final normalizedIdentityKeys = _normalizedIdentityKeys(
      visitorId,
      identityKeys,
    );
    
    // Get today's record
    final existingRecord = await getTodayRecord(
      visitorId,
      identityKeys: identityKeys,
    );
    
    if (existingRecord == null || !existingRecord.hasCheckedIn) {
      throw Exception('Must check in first before checking out');
    }

    // Update open session with check-out
    final updatedRecord = existingRecord.copyWith(
      checkOutTime: now,
      visitorId: visitorId,
      userUid: userUid,
      employeeId: employeeId,
      userEmail: userEmail,
      userName: userName,
      identityKeys: normalizedIdentityKeys,
    );
    
    await _firestore.collection(_collection).doc(existingRecord.id).update({
      'visitorId': visitorId,
      'userUid': userUid,
      'employeeId': employeeId,
      'userEmail': userEmail,
      'userName': userName,
      'identityKeys': normalizedIdentityKeys,
      'checkOutTime': Timestamp.fromDate(now),
    });
    
    return updatedRecord;
  }

  /// Today's **open** session (checked in, not yet checked out), if any.
  /// When this is null, the next action should be check-in. When non-null,
  /// the next action should be check-out for that session.
  Future<AttendanceRecord?> getTodayRecord(
    String visitorId, {
    List<String> identityKeys = const [],
  }) async {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final keys = _normalizedIdentityKeys(visitorId, identityKeys);

    final byId = <String>{};
    final candidates = <AttendanceRecord>[];

    for (final key in keys) {
      final directDoc = await _firestore
          .collection(_collection)
          .doc(_buildDailyDocId(key, todayStart))
          .get();

      if (directDoc.exists && byId.add(directDoc.id)) {
        candidates.add(AttendanceRecord.fromFirestore(directDoc));
      }
    }

    for (final doc in await _fetchRecordsForIdentityKeys(keys)) {
      if (!byId.add(doc.id)) continue;
      final record = AttendanceRecord.fromFirestore(doc);
      if (_isSameDay(record.date, todayStart)) {
        candidates.add(record);
      }
    }

    final openSessions = candidates
        .where((r) => r.hasCheckedIn && !r.hasCheckedOut)
        .toList()
      ..sort((a, b) {
        final ta = a.checkInTime ?? a.date;
        final tb = b.checkInTime ?? b.date;
        return tb.compareTo(ta);
      });

    return openSessions.isEmpty ? null : openSessions.first;
  }

  /// Get attendance records for a visitor
  Future<List<AttendanceRecord>> getVisitorRecords(
    String visitorId, {
    int limit = 50,
    List<String> identityKeys = const [],
  }) async {
    final keys = _normalizedIdentityKeys(visitorId, identityKeys);
    final docs = await _fetchRecordsForIdentityKeys(keys);
    final records = <AttendanceRecord>[];
    for (final doc in docs) {
      final record = AttendanceRecord.fromFirestore(doc);
      final migratedRecord = await _migrateRecordToCanonicalVisitorId(
        record,
        canonicalVisitorId: visitorId,
        identityKeys: keys,
      );
      records.add(migratedRecord ?? record);
    }
    records
      ..sort((a, b) => b.date.compareTo(a.date));

    return records.take(limit).toList();
  }

  /// Re-fetches [getVisitorRecords] when either `visitorId` or `identityKeys`
  /// query family changes (debounced). Matches staff list / Recent Activity logic.
  Stream<List<AttendanceRecord>> streamVisitorRecordsMerged(
    String visitorId, {
    int limit = 20,
    List<String> identityKeys = const [],
  }) {
    final keys = _normalizedIdentityKeys(visitorId, identityKeys);
    if (keys.isEmpty) {
      return Stream.value(<AttendanceRecord>[]);
    }
    final keyChunk = keys.take(10).toList();

    Timer? debounce;
    final subscriptions =
        <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];

    StreamController<List<AttendanceRecord>>? controllerRef;

    controllerRef = StreamController<List<AttendanceRecord>>(
      onListen: () {
        Future<void> runFetch() async {
          try {
            final list = await getVisitorRecords(
              visitorId,
              limit: limit,
              identityKeys: identityKeys,
            );
            final c = controllerRef;
            if (c != null && !c.isClosed) {
              c.add(list);
            }
          } catch (e, st) {
            final c = controllerRef;
            if (c != null && !c.isClosed) {
              c.addError(e, st);
            }
          }
        }

        void scheduleFetch() {
          debounce?.cancel();
          debounce = Timer(const Duration(milliseconds: 200), runFetch);
        }

        subscriptions.add(
          _firestore
              .collection(_collection)
              .where('visitorId', whereIn: keyChunk)
              .snapshots()
              .listen((_) => scheduleFetch()),
        );
        subscriptions.add(
          _firestore
              .collection(_collection)
              .where('identityKeys', arrayContainsAny: keyChunk)
              .snapshots()
              .listen((_) => scheduleFetch()),
        );
        scheduleFetch();
      },
      onCancel: () {
        debounce?.cancel();
        for (final s in subscriptions) {
          s.cancel();
        }
        subscriptions.clear();
      },
    );

    return controllerRef.stream;
  }

  /// Live snapshots of [limit] attendance docs; newest activity first so
  /// check-out updates surface like “recent activity” without leaving the tab.
  Stream<List<AttendanceRecord>> streamAllRecords({int limit = 250}) {
    return _firestore
        .collection(_collection)
        .orderBy('date', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) {
          final records = snapshot.docs
              .map((doc) => AttendanceRecord.fromFirestore(doc))
              .toList();
          records.sort((a, b) {
            final ta = a.checkOutTime ?? a.checkInTime ?? a.date;
            final tb = b.checkOutTime ?? b.checkInTime ?? b.date;
            return tb.compareTo(ta);
          });
          return records;
        });
  }

  /// Get all attendance records
  Future<List<AttendanceRecord>> getAllRecords({int limit = 100}) async {
    final snapshot = await _firestore
        .collection(_collection)
        .orderBy('date', descending: true)
        .limit(limit)
        .get();
    
    return snapshot.docs
        .map((doc) => AttendanceRecord.fromFirestore(doc))
        .toList();
  }

  /// Get this week's records for a visitor
  Future<List<AttendanceRecord>> getThisWeekRecords(
    String visitorId, {
    List<String> identityKeys = const [],
  }) async {
    final now = DateTime.now();
    final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
    final weekStart = DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day);
    final keys = _normalizedIdentityKeys(visitorId, identityKeys);
    final docs = await _fetchRecordsForIdentityKeys(keys);

    final records = <AttendanceRecord>[];
    for (final doc in docs) {
      final record = AttendanceRecord.fromFirestore(doc);
      final migratedRecord = await _migrateRecordToCanonicalVisitorId(
        record,
        canonicalVisitorId: visitorId,
        identityKeys: keys,
      );
      final resolvedRecord = migratedRecord ?? record;
      if (!resolvedRecord.date.isBefore(weekStart)) {
        records.add(resolvedRecord);
      }
    }
    records
      ..sort((a, b) => b.date.compareTo(a.date));

    return records;
  }

  /// Stream of attendance records for real-time updates
  Stream<List<AttendanceRecord>> streamVisitorRecords(
    String visitorId, {
    int limit = 20,
  }) {
    return _firestore
        .collection(_collection)
        .where('visitorId', isEqualTo: visitorId)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => AttendanceRecord.fromFirestore(doc))
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date)))
        .map((records) => records.take(limit).toList());
  }

  /// Calculate statistics for a visitor
  Future<Map<String, dynamic>> getStatistics(
    String visitorId, {
    List<String> identityKeys = const [],
  }) async {
    final weekRecords = await getThisWeekRecords(
      visitorId,
      identityKeys: identityKeys,
    );
    
    final daysWithCheckIn = <DateTime>{};
    for (final r in weekRecords) {
      if (r.hasCheckedIn) {
        daysWithCheckIn.add(DateTime(r.date.year, r.date.month, r.date.day));
      }
    }
    int daysPresent = daysWithCheckIn.length;

    var onTimeCount = 0;
    for (final day in daysWithCheckIn) {
      final firstIn = weekRecords
          .where(
            (r) =>
                r.hasCheckedIn &&
                r.checkInTime != null &&
                _isSameDay(r.date, day),
          )
          .map((r) => r.checkInTime!)
          .fold<DateTime?>(
            null,
            (prev, t) => prev == null || t.isBefore(prev) ? t : prev,
          );
      if (firstIn != null) {
        final anchor = firstIn;
        if (anchor.hour < 9 || (anchor.hour == 9 && anchor.minute == 0)) {
          onTimeCount++;
        }
      }
    }
    
    double totalHours = 0;
    for (var record in weekRecords) {
      if (record.hasCheckedIn && record.hasCheckedOut) {
        totalHours += record.checkOutTime!.difference(record.checkInTime!).inMinutes / 60;
      }
    }
    
    final punctualityDays = daysWithCheckIn.length;
    int punctualityPercent =
        punctualityDays == 0 ? 0 : ((onTimeCount / punctualityDays) * 100).round();
    
    return {
      'daysPresent': daysPresent,
      'punctualityPercent': punctualityPercent,
      'totalHours': totalHours.round(),
    };
  }

  List<String> _normalizedIdentityKeys(
    String visitorId,
    List<String> identityKeys,
  ) {
    return <String>{visitorId, ...identityKeys}
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();
  }

  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> _fetchRecordsForIdentityKeys(
    List<String> identityKeys,
  ) async {
    final docsById = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
    final keys = identityKeys.take(10).toList();
    if (keys.isEmpty) return const [];

    final visitorSnapshot = await _firestore
        .collection(_collection)
        .where('visitorId', whereIn: keys)
        .get();
    for (final doc in visitorSnapshot.docs) {
      docsById[doc.id] = doc;
    }

    final identitySnapshot = await _firestore
        .collection(_collection)
        .where('identityKeys', arrayContainsAny: keys)
        .get();
    for (final doc in identitySnapshot.docs) {
      docsById[doc.id] = doc;
    }

    return docsById.values.toList();
  }

  Future<AttendanceRecord?> _migrateRecordToCanonicalVisitorId(
    AttendanceRecord record, {
    required String canonicalVisitorId,
    required List<String> identityKeys,
  }) async {
    final normalized = _normalizedIdentityKeys(canonicalVisitorId, identityKeys);
    if (record.visitorId == canonicalVisitorId &&
        normalized.every(record.identityKeys.contains)) {
      return null;
    }

    final patched = record.copyWith(
      visitorId: canonicalVisitorId,
      identityKeys: normalized,
    );

    await _firestore
        .collection(_collection)
        .doc(record.id)
        .set(patched.toFirestore(), SetOptions(merge: true));

    return patched.copyWith(id: record.id);
  }

}
