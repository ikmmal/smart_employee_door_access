import 'package:cloud_firestore/cloud_firestore.dart';

/// Attendance type enum
enum AttendanceType {
  checkIn,
  checkOut,
}

/// Attendance record model
class AttendanceRecord {
  final String id;
  final String visitorId;
  final String? userUid;
  final String? employeeId;
  final String? userEmail;
  final String? userName;
  final List<String> identityKeys;
  final DateTime date;
  final DateTime? checkInTime;
  final DateTime? checkOutTime;
  final String location;
  final String? nfcTagId;
  final bool isVerified;

  AttendanceRecord({
    required this.id,
    required this.visitorId,
    this.userUid,
    this.employeeId,
    this.userEmail,
    this.userName,
    this.identityKeys = const [],
    required this.date,
    this.checkInTime,
    this.checkOutTime,
    required this.location,
    this.nfcTagId,
    this.isVerified = false,
  });

  /// Create from Firestore document
  factory AttendanceRecord.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final parsedDate =
        _parseDateValue(data['date']) ??
        _parseDateValue(data['checkInTime']) ??
        _parseDateValue(data['checkOutTime']) ??
        DateTime.now();
    return AttendanceRecord(
      id: doc.id,
      visitorId: data['visitorId'] ?? data['employeeId'] ?? data['userUid'] ?? '',
      userUid: data['userUid'] as String?,
      employeeId: data['employeeId'] as String?,
      userEmail: data['userEmail'] as String? ?? data['email'] as String?,
      userName: data['userName'] as String? ?? data['name'] as String?,
      identityKeys:
          (data['identityKeys'] as List<dynamic>?)
              ?.map((value) => value.toString())
              .toList() ??
          const [],
      date: parsedDate,
      checkInTime: _parseDateValue(data['checkInTime']) ??
          _parseDateValue(data['checkIn']),
      checkOutTime: _parseDateValue(data['checkOutTime']) ??
          _parseDateValue(data['checkOut']),
      location: data['location'] ?? '',
      nfcTagId: data['nfcTagId'],
      isVerified: data['isVerified'] ?? false,
    );
  }

  static DateTime? _parseDateValue(dynamic raw) {
    if (raw == null) return null;
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    if (raw is num) return DateTime.fromMillisecondsSinceEpoch(raw.toInt());
    if (raw is String) return DateTime.tryParse(raw);
    return null;
  }

  /// Convert to Firestore document
  Map<String, dynamic> toFirestore() {
    return {
      'visitorId': visitorId,
      if (userUid != null) 'userUid': userUid,
      if (employeeId != null) 'employeeId': employeeId,
      if (userEmail != null) 'userEmail': userEmail,
      if (userName != null) 'userName': userName,
      'identityKeys': identityKeys,
      'date': Timestamp.fromDate(date),
      'checkInTime': checkInTime != null ? Timestamp.fromDate(checkInTime!) : null,
      'checkOutTime': checkOutTime != null ? Timestamp.fromDate(checkOutTime!) : null,
      'location': location,
      'nfcTagId': nfcTagId,
      'isVerified': isVerified,
    };
  }

  /// Create from JSON (for backward compatibility)
  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    return AttendanceRecord(
      id: json['id'] as String,
      visitorId: json['visitorId'] ?? json['employeeId'] ?? json['userUid'] ?? '',
      userUid: json['userUid'] as String?,
      employeeId: json['employeeId'] as String?,
      userEmail: json['userEmail'] as String? ?? json['email'] as String?,
      userName: json['userName'] as String? ?? json['name'] as String?,
      identityKeys:
          (json['identityKeys'] as List<dynamic>?)
              ?.map((value) => value.toString())
              .toList() ??
          const [],
      date: DateTime.parse(json['date'] as String),
      checkInTime: json['checkInTime'] != null 
          ? DateTime.parse(json['checkInTime'] as String) 
          : null,
      checkOutTime: json['checkOutTime'] != null 
          ? DateTime.parse(json['checkOutTime'] as String) 
          : null,
      location: json['location'] ?? '',
      nfcTagId: json['nfcTagId'] as String?,
      isVerified: json['isVerified'] as bool? ?? false,
    );
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'visitorId': visitorId,
      if (userUid != null) 'userUid': userUid,
      if (employeeId != null) 'employeeId': employeeId,
      if (userEmail != null) 'userEmail': userEmail,
      if (userName != null) 'userName': userName,
      'identityKeys': identityKeys,
      'date': date.toIso8601String(),
      'checkInTime': checkInTime?.toIso8601String(),
      'checkOutTime': checkOutTime?.toIso8601String(),
      'location': location,
      'nfcTagId': nfcTagId,
      'isVerified': isVerified,
    };
  }

  /// Copy with new values
  AttendanceRecord copyWith({
    String? id,
    String? visitorId,
    String? userUid,
    String? employeeId,
    String? userEmail,
    String? userName,
    List<String>? identityKeys,
    DateTime? date,
    DateTime? checkInTime,
    DateTime? checkOutTime,
    String? location,
    String? nfcTagId,
    bool? isVerified,
  }) {
    return AttendanceRecord(
      id: id ?? this.id,
      visitorId: visitorId ?? this.visitorId,
      userUid: userUid ?? this.userUid,
      employeeId: employeeId ?? this.employeeId,
      userEmail: userEmail ?? this.userEmail,
      userName: userName ?? this.userName,
      identityKeys: identityKeys ?? this.identityKeys,
      date: date ?? this.date,
      checkInTime: checkInTime ?? this.checkInTime,
      checkOutTime: checkOutTime ?? this.checkOutTime,
      location: location ?? this.location,
      nfcTagId: nfcTagId ?? this.nfcTagId,
      isVerified: isVerified ?? this.isVerified,
    );
  }

  /// Check if checked in today
  bool get hasCheckedIn => checkInTime != null;
  
  /// Check if checked out today
  bool get hasCheckedOut => checkOutTime != null;

  /// Get formatted date string
  String get formattedDate {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final recordDate = DateTime(date.year, date.month, date.day);

    if (recordDate == today) {
      return 'Today';
    } else if (recordDate == yesterday) {
      return 'Yesterday';
    } else {
      return '${date.day} ${_getMonthName(date.month)} ${date.year}';
    }
  }

  String _getMonthName(int month) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return months[month - 1];
  }

  /// Format time to string
  String formatTime(DateTime? time) {
    if (time == null) return '--:--';
    final hour = time.hour;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = hour >= 12 ? 'PM' : 'AM';
    final hour12 = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
    return '$hour12:$minute $period';
  }

  /// Get check-in time formatted
  String get formattedCheckIn => formatTime(checkInTime);
  
  /// Get check-out time formatted
  String get formattedCheckOut => formatTime(checkOutTime);

  /// Check if check-in is on time (before 9:00 AM)
  bool get isCheckInOnTime {
    if (checkInTime == null) return false;
    return checkInTime!.hour < 9 || (checkInTime!.hour == 9 && checkInTime!.minute == 0);
  }
}
