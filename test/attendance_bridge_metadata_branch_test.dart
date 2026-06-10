import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

/// Historical helper used to document how a **single** Firestore attendance
/// doc decided check-in vs check-out. The laptop bridge now uses
/// [AttendanceService] (multi-session per day), so this predicate is **not**
/// wired from [HomeScreen]. Tests keep the old truth table for reference.
enum _BridgeBranch { checkIn, checkOut, alreadyCompleted }

_BridgeBranch bridgeBranchForAttendanceData(Map<String, dynamic> data) {
  final hasCheckIn = data['checkIn'] != null || data['checkInTime'] != null;
  final hasCheckOut = data['checkOut'] != null || data['checkOutTime'] != null;
  if (!hasCheckIn) return _BridgeBranch.checkIn;
  if (!hasCheckOut) return _BridgeBranch.checkOut;
  return _BridgeBranch.alreadyCompleted;
}

void main() {
  group('HomeScreen bridge attendance branching (mirrored)', () {
    test('empty map → checkIn', () {
      expect(bridgeBranchForAttendanceData({}), _BridgeBranch.checkIn);
    });

    test('checkInTime only → checkOut', () {
      expect(
        bridgeBranchForAttendanceData({
          'checkInTime': Timestamp.fromDate(DateTime(2026, 5, 2, 8)),
        }),
        _BridgeBranch.checkOut,
      );
    });

    test('checkIn + checkOut timestamps → alreadyCompleted', () {
      expect(
        bridgeBranchForAttendanceData({
          'checkInTime': Timestamp.fromDate(DateTime(2026, 5, 2, 8)),
          'checkOutTime': Timestamp.fromDate(DateTime(2026, 5, 2, 17)),
        }),
        _BridgeBranch.alreadyCompleted,
      );
    });

    test('boolean false for checkIn/checkOut → alreadyCompleted (same as screen)', () {
      expect(
        bridgeBranchForAttendanceData({
          'checkIn': false,
          'checkOut': false,
        }),
        _BridgeBranch.alreadyCompleted,
      );
    });
  });
}
