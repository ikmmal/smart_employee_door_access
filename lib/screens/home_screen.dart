import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../core/constants/app_constants.dart';
import '../core/theme/vertex_palette.dart';
import '../services/attendance_service.dart';
import '../services/biometric_service.dart';
import '../services/firebase_auth_service.dart';
import '../services/hce_card_emulation_service.dart';
import '../services/nfc_service.dart';
import '../services/user_profile_service.dart';
import 'success_result_screen.dart';
import 'unsuccessful_result_screen.dart';
import '../access/door_pin_policy.dart';
import '../access/door_portal_policy.dart';
import '../models/door_access_option.dart';
import '../widgets/animated_nfc_button.dart';
import '../widgets/door_pin_dialog.dart';
import '../widgets/premium/vertex_backdrop.dart';

/// -----------------------------------------------------------------------------
/// VERTEX — Home (Secure Access Portal)
///
/// Business logic unchanged:
///   - NFC / biometric / token / attendance flow
///   - Firestore company lookup
///   - State machine around _isProcessing and _statusMessage
///
/// Only the UI/UX has been redesigned to match the premium LoginScreen.
/// -----------------------------------------------------------------------------
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.doorPortalSnapshot});

  /// Shared eligibility + highlighting for [DoorAccessScreen].
  final ValueNotifier<DoorPortalSnapshot?> doorPortalSnapshot;

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

enum _BridgeArmPurpose { clockAttendance, doorAccess }

class _BridgeUserProfile {
  const _BridgeUserProfile({
    required this.uid,
    required this.name,
    required this.role,
    required this.employeeId,
    required this.email,
  });

  final String uid;
  final String name;
  final String role;
  final String employeeId;
  final String email;
}

class HomeScreenState extends State<HomeScreen>
    with TickerProviderStateMixin {
  static const bool _laptopBridgeModeEnabled = true;
  /// Max age of scan (server/device clock diff tolerated) before ignoring.
  static const int _bridgeFreshnessWindowMs = 10000;
  /// How long to poll aggressively after user taps Wave (ms).
  static const int _bridgeArmedPollWindowMs = 60000;

  // ---------------- Services (logic unchanged) ----------------
  final _nfcService = NFCService();
  final _firebaseAuthService = FirebaseAuthService();
  final _biometricService = BiometricService();
  final _attendanceService = AttendanceService();
  final _hceService = HceCardEmulationService();
  final _userProfileService = UserProfileService();

  StreamSubscription<Map<String, dynamic>>? _hceSubscription;
  Completer<String>? _hceValidationCompleter;
  String? _pendingHceSessionId;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _bridgeScanSubscription;
  Timer? _bridgeFastPollTimer;
  Timer? _bridgeStreamProbeTimer;
  bool _hadStreamDeliverySinceListenStart = false;
  bool _isBridgePolling = false;
  int _bridgeListenerStartedAtMs = 0;
  int _lastPolledBridgeCreatedAtMs = 0;
  String? _lastPolledBridgeDocId;
  /// Set when user taps clock in/out; only scans with createdAtMs >= this are handled.
  int _armedAtMs = 0;
  Timer? _bridgeArmedPollTimer;
  /// Monotonic guard: ignore Firestore replay of the same createdAtMs burst.
  int _lastProcessedTime = 0;
  bool _bridgeArmed = false;

  bool _isProcessing = false;
  String _statusMessage = '';
  String _currentTime = '';

  // Dynamic company info loaded from Firestore
  String _companyName = 'Loading...';
  String _locationName = 'Main Entrance';
  String _userRole = 'Employee';
  String _employeeId = '-';
  String _selectedDoorKey = 'employee_door';
  Map<String, List<String>> _doorAccessRules = DoorPortalPolicy.kDefaultRules;
  /// Centre wave button: after check-in today, show "Clock Out"; else "Clock In".
  bool _clockOutLabel = false;

  /// What the armed ACR122U session is for (attendance clock vs door access).
  _BridgeArmPurpose _bridgeArmPurpose = _BridgeArmPurpose.clockAttendance;
  String _armedDoorAccessKey = 'employee_door';

  // ---------------- Animations (visual only) ----------------
  late final AnimationController _intro;
  late final AnimationController _ambient;

  @override
  void initState() {
    super.initState();

    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..forward();

    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat(reverse: true);

    _initializeServices();
    _bindHceEvents();
    _updateTime();
    _loadCompanyInfo();
  }

  @override
  void dispose() {
    _intro.dispose();
    _ambient.dispose();
    _hceSubscription?.cancel();
    _bridgeScanSubscription?.cancel();
    _bridgeFastPollTimer?.cancel();
    _bridgeStreamProbeTimer?.cancel();
    _bridgeArmedPollTimer?.cancel();
    _hceValidationCompleter = null;
    _pendingHceSessionId = null;
    _nfcService.dispose();
    super.dispose();
  }

  void _updateTime() {
    if (!mounted) return;
    final now = DateTime.now();
    setState(() {
      _currentTime =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    });
    Future.delayed(const Duration(seconds: 1), _updateTime);
  }

  Future<void> _initializeServices() async {
    await _nfcService.initialize();
    await _biometricService.initialize();
    if (_laptopBridgeModeEnabled) {
      await _startLaptopBridgeListener();
    }
  }

  void _bindHceEvents() {
    _hceSubscription?.cancel();
    _hceSubscription = _hceService.events.listen((event) {
      final type = event['type']?.toString() ?? 'unknown';
      final eventSessionId = event['sessionId']?.toString();
      debugPrint('HCE event received: $type');

      // Some reader stacks emit different event sequences/timing.
      // If we already have an active waiting session and any matching session
      // event arrives, accept it as proof that reader interaction happened.
      if (_hceValidationCompleter != null &&
          !_hceValidationCompleter!.isCompleted &&
          _pendingHceSessionId != null &&
          eventSessionId == _pendingHceSessionId) {
        _hceValidationCompleter!.complete('hce:$eventSessionId');
      }

      if (type == 'wave_detected' ||
          type == 'token_validated' ||
          type == 'link_deactivated_after_apdu') {
        if (mounted) {
          setState(() => _statusMessage = 'Reader detected. Recording...');
        }
        final sessionId = eventSessionId ?? 'session';
        if (_hceValidationCompleter != null &&
            !_hceValidationCompleter!.isCompleted) {
          _hceValidationCompleter!.complete('hce:$sessionId');
        }
      }
    });
  }

  bool _sourceIsLaptopBridge(String? raw) =>
      (raw ?? '').trim().toLowerCase() == 'laptop_bridge';

  bool _isLaptopBridgeScanRow(Map<String, dynamic> data) {
    if (!_sourceIsLaptopBridge(data['source']?.toString())) return false;
    return _isTruthy(data['aidMatched']) && _isTruthy(data['tokenValidated']);
  }

  /// createdAtMs on document, or [createdAt] Timestamp; Unix seconds scaled to ms.
  int? _nfcScanCreatedAtMs(Map<String, dynamic> data) {
    final parsed = _readMillis(data['createdAtMs']);
    if (parsed != null) {
      return parsed < 1000000000000 ? parsed * 1000 : parsed;
    }
    final ct = data['createdAt'];
    if (ct is Timestamp) return ct.millisecondsSinceEpoch;
    return null;
  }

  /// Newest-first [docs] from Firestore → first laptop_bridge-shaped row (flags via [_isTruthy]).
  DocumentSnapshot<Map<String, dynamic>>? _pickNewestLikelyBridgeDoc(
    List<DocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    for (final d in docs) {
      final m = d.data();
      if (m != null && _isLaptopBridgeScanRow(m)) return d;
    }
    return null;
  }

  /// True when [data] matches arm window + laptop_bridge row semantics.
  bool _isBridgeScanEligibleForArm(Map<String, dynamic> data, int? createdAtMs) {
    if (createdAtMs == null || !_bridgeArmed || _armedAtMs == 0) return false;
    if (createdAtMs < _armedAtMs) return false;
    return _isLaptopBridgeScanRow(data);
  }

  void _startArmedBridgePollWindow() {
    _bridgeArmedPollTimer?.cancel();
    final windowStart = DateTime.now().millisecondsSinceEpoch;
    _bridgeArmedPollTimer = Timer.periodic(const Duration(milliseconds: 200), (t) {
      if (!mounted || !_laptopBridgeModeEnabled || !_bridgeArmed) {
        t.cancel();
        return;
      }
      if (DateTime.now().millisecondsSinceEpoch - windowStart >
          _bridgeArmedPollWindowMs) {
        t.cancel();
        return;
      }
      unawaited(_pollLatestBridgeScan());
    });
  }

  void _resetBridgeSessionAfterResult() {
    _bridgeArmedPollTimer?.cancel();
    _bridgeArmedPollTimer = null;
    _armedAtMs = 0;
    _bridgeArmed = false;
    _lastProcessedTime = 0;
    _lastPolledBridgeDocId = null;
    _lastPolledBridgeCreatedAtMs = 0;
    _bridgeArmPurpose = _BridgeArmPurpose.clockAttendance;
    _armedDoorAccessKey = DoorPortalPolicy.defaultDoorForRole(
      _userRole,
      _doorAccessRules,
    );
  }

  Future<void> _startLaptopBridgeListener() async {
    if (!_laptopBridgeModeEnabled) return;
    final currentUser = _firebaseAuthService.currentFirebaseUser;
    if (currentUser == null) {
      Future.delayed(const Duration(seconds: 2), () {
        if (!mounted || !_laptopBridgeModeEnabled) return;
        _startLaptopBridgeListener();
      });
      return;
    }

    await _bridgeScanSubscription?.cancel();
    _bridgeFastPollTimer?.cancel();
    _bridgeStreamProbeTimer?.cancel();
    _hadStreamDeliverySinceListenStart = false;
    _bridgeListenerStartedAtMs = DateTime.now().millisecondsSinceEpoch;
    _lastPolledBridgeCreatedAtMs = _bridgeListenerStartedAtMs - _bridgeFreshnessWindowMs;
    _lastPolledBridgeDocId = null;
    debugPrint('NFC LISTENER ACTIVE');

    /// Avoid strict Firestore equality on booleans/strings — bridge may write `"true"` or `1`.
    final query = FirebaseFirestore.instance
        .collection('nfc_scans')
        .orderBy('createdAtMs', descending: true)
        .limit(25);

    _bridgeScanSubscription = query.snapshots().listen(
      (snapshot) {
        debugPrint('NFC SNAPSHOT RECEIVED count=${snapshot.docs.length}');
        if (snapshot.docs.isEmpty) return;
        _hadStreamDeliverySinceListenStart = true;
        final picked = _pickNewestLikelyBridgeDoc(snapshot.docs);
        if (picked == null) return;
        final snapData = picked.data();
        if (snapData == null) return;
        final cMs = _nfcScanCreatedAtMs(snapData);
        final snapValid = _isBridgeScanEligibleForArm(snapData, cMs);
        if (snapValid && mounted) {
          setState(() => _statusMessage = 'Reader detected. Processing...');
        }
        _handleLaptopBridgeScan(picked);
      },
      onError: (error) async {
        debugPrint('Laptop bridge listener error: $error');
        await _bridgeScanSubscription?.cancel();
        final fallbackQuery = FirebaseFirestore.instance
            .collection('nfc_scans')
            .orderBy('createdAtMs', descending: true)
            .limit(25);
        _bridgeScanSubscription = fallbackQuery.snapshots().listen((fallbackSnapshot) {
          debugPrint(
            'NFC FALLBACK SNAPSHOT RECEIVED count=${fallbackSnapshot.docs.length}',
          );
          if (fallbackSnapshot.docs.isEmpty) return;
          _hadStreamDeliverySinceListenStart = true;
          final picked = _pickNewestLikelyBridgeDoc(fallbackSnapshot.docs);
          if (picked == null) return;
          final snapData = picked.data();
          if (snapData == null) return;
          final cMs = _nfcScanCreatedAtMs(snapData);
          final snapValid = _isBridgeScanEligibleForArm(snapData, cMs);
          if (snapValid && mounted) {
            setState(() => _statusMessage = 'Reader detected. Processing...');
          }
          _handleLaptopBridgeScan(picked);
        }, onError: (fallbackError) {
          debugPrint('Laptop bridge fallback listener error: $fallbackError');
        });
      },
    );
    _startBridgePollingFallback();
  }

  void _startBridgePollingFallback() {
    _bridgeFastPollTimer?.cancel();
    _bridgeStreamProbeTimer?.cancel();

    _pollLatestBridgeScan();

    _bridgeStreamProbeTimer = Timer(const Duration(seconds: 1), () {
      if (!mounted || !_laptopBridgeModeEnabled) return;
      if (!_hadStreamDeliverySinceListenStart) {
        _startBridgeFastPollWindow();
      }
    });
  }

  void _startBridgeFastPollWindow() {
    _bridgeFastPollTimer?.cancel();
    final windowStart = DateTime.now().millisecondsSinceEpoch;
    _bridgeFastPollTimer = Timer.periodic(const Duration(milliseconds: 300), (t) {
      if (!mounted || !_laptopBridgeModeEnabled) {
        t.cancel();
        return;
      }
      if (DateTime.now().millisecondsSinceEpoch - windowStart > 15000) {
        t.cancel();
        return;
      }
      unawaited(_pollLatestBridgeScan());
    });
  }

  Future<void> _pollLatestBridgeScan() async {
    if (_isBridgePolling || !_laptopBridgeModeEnabled) return;
    if (!_bridgeArmed || _armedAtMs == 0 || _isProcessing) return;
    _isBridgePolling = true;
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('nfc_scans')
          .orderBy('createdAtMs', descending: true)
          .limit(25)
          .get();
      if (snapshot.docs.isEmpty) return;
      debugPrint('NFC POLL latest batch=${snapshot.docs.length}');
      final latestDoc = _pickNewestLikelyBridgeDoc(snapshot.docs);
      if (latestDoc == null) return;
      final row = latestDoc.data();
      if (row == null) return;
      final createdAtMs = _nfcScanCreatedAtMs(row);
      if (createdAtMs == null || createdAtMs < _armedAtMs) return;
      if (_lastPolledBridgeDocId == latestDoc.id &&
          _lastPolledBridgeCreatedAtMs == createdAtMs) {
        return;
      }

      _lastPolledBridgeDocId = latestDoc.id;
      _lastPolledBridgeCreatedAtMs = createdAtMs;
      if (mounted) {
        setState(() => _statusMessage = 'Reader detected. Processing...');
      }
      _handleLaptopBridgeScan(latestDoc);
    } catch (e) {
      debugPrint('Bridge polling fallback error: $e');
    } finally {
      _isBridgePolling = false;
    }
  }

  Future<_BridgeUserProfile> _loadBridgeUserProfile(String currentUid) async {
    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(currentUid)
        .get();
    debugPrint('userDocExists: ${userDoc.exists}');
    if (!userDoc.exists) {
      throw Exception('USER PROFILE NOT FOUND: $currentUid');
    }

    final data = userDoc.data() ?? <String, dynamic>{};
    final loadedName = _userProfileService.readString(data['name']);
    final loadedRole = DoorPortalPolicy.normalizeRoleLabel(
          _userProfileService.readString(data['role']));
    final loadedEmployeeId = _userProfileService.readString(data['employeeId']);
    final loadedEmail = _userProfileService.readString(data['email']);

    if (loadedName == null || loadedName.isEmpty) {
      throw Exception('USER PROFILE NAME MISSING: $currentUid');
    }
    if (loadedRole.isEmpty) {
      throw Exception('USER PROFILE ROLE MISSING: $currentUid');
    }

    debugPrint('loadedName: $loadedName');
    debugPrint('loadedRole: $loadedRole');
    return _BridgeUserProfile(
      uid: currentUid,
      name: loadedName,
      role: loadedRole,
      employeeId: loadedEmployeeId ?? '',
      email: loadedEmail ?? '',
    );
  }

  Future<void> _writeAccessLog({
    required String scanId,
    required String userId,
    required String userName,
    required String employeeId,
    required String role,
    required String selectedDoorId,
    required String selectedDoorName,
    required String status,
    String? reason,
    String source = 'laptop_bridge',
  }) async {
    debugPrint('ACCESS LOG WRITE START');
    try {
      await FirebaseFirestore.instance.collection('access_logs').add({
        'scanId': scanId,
        'scanDocId': scanId,
        'userId': userId,
        'userName': userName,
        'employeeId': employeeId,
        'role': role,
        'selectedDoorId': selectedDoorId,
        'selectedDoorName': selectedDoorName,
        'status': status,
        if (reason != null) 'reason': reason,
        'source': source,
        'timestamp': FieldValue.serverTimestamp(),
      });
      debugPrint('ACCESS LOG WRITE SUCCESS');
    } catch (e) {
      debugPrint('ACCESS LOG WRITE ERROR: $e');
      rethrow;
    }
  }

  String _doorNameFromKey(String doorKey) {
    final normalized = DoorPortalPolicy.normalizeDoorKey(doorKey);
    return DoorAccessOption.all
        .firstWhere(
          (door) => door.key == normalized,
          orElse: () => DoorAccessOption.all.last,
        )
        .title;
  }

  bool _isTruthy(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    final normalized = value?.toString().trim().toLowerCase();
    return normalized == 'true' || normalized == '1' || normalized == 'yes';
  }

  int? _readMillis(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.millisecondsSinceEpoch;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  Future<bool> _writeAttendanceBridgeMetadata({
    required String userId,
    required String userName,
    required String employeeId,
    required String email,
    required String role,
    String? selectedDoorId,
    String? selectedDoorName,
    bool attendanceOnly = false,
    bool notifyUser = true,
  }) async {
    final location = attendanceOnly
        ? '$_companyName - $_locationName - Attendance'
        : '$_companyName - $_locationName - ${selectedDoorName ?? 'Door'} Door';
    final bridgeKeys = <String>{userId};
    final emp = employeeId.trim();
    if (emp.isNotEmpty) bridgeKeys.add(emp);
    final em = email.trim();
    if (em.isNotEmpty) {
      bridgeKeys.add(em);
      final prefix = em.split('@').first.trim();
      if (prefix.isNotEmpty) bridgeKeys.add(prefix);
    }
    final legacyKeys = bridgeKeys.where((k) => k != userId).toList();

    final open = await _attendanceService.getTodayRecord(
      userId,
      identityKeys: legacyKeys,
    );
    debugPrint(
      'Bridge attendance (${attendanceOnly ? "attendance" : (selectedDoorId ?? "-")} / $role): ${open == null ? "check_in" : "check_out"}',
    );

    if (open == null) {
      await _attendanceService.recordCheckIn(
        visitorId: userId,
        location: location,
        nfcTagId: 'laptop_bridge',
        userUid: userId,
        employeeId: emp.isNotEmpty ? emp : null,
        userEmail: em.isNotEmpty ? em : null,
        userName: userName,
        identityKeys: legacyKeys,
      );
      debugPrint('ATTENDANCE WRITE SUCCESS');
      if (notifyUser) {
        _showMessage('Successfully Checked In!', isError: false);
      }
      return true;
    } else {
      await _attendanceService.recordCheckOut(
        visitorId: userId,
        nfcTagId: 'laptop_bridge',
        userUid: userId,
        employeeId: emp.isNotEmpty ? emp : null,
        userEmail: em.isNotEmpty ? em : null,
        userName: userName,
        identityKeys: legacyKeys,
      );
      debugPrint('ATTENDANCE WRITE SUCCESS');
      if (notifyUser) {
        _showMessage('Successfully Checked Out!', isError: false);
      }
      return false;
    }
  }

  Future<void> _openResultScreen({
    required bool success,
    required String doorName,
    required String userName,
    required DateTime time,
    bool showDoorDetail = true,
    String timeDetailLabel = 'Time',
  }) async {
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => success
            ? SuccessResultScreen(
                doorName: doorName,
                userName: userName,
                time: time,
                showDoorDetail: showDoorDetail,
                timeDetailLabel: timeDetailLabel,
              )
            : UnsuccessfulResultScreen(
                doorName: doorName,
                userName: userName,
                time: time,
                showDoorDetail: showDoorDetail,
                timeDetailLabel: timeDetailLabel,
              ),
      ),
    );
  }

  Future<void> _handleLaptopBridgeScan(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    final data = doc.data();
    if (data == null) return;
    final createdAtMs = _nfcScanCreatedAtMs(data);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final armPurpose = _bridgeArmPurpose;
    final selectedDoorId = armPurpose == _BridgeArmPurpose.doorAccess
        ? DoorPortalPolicy.normalizeDoorKey(_armedDoorAccessKey)
        : 'attendance';
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      return;
    }
    if (!_bridgeArmed || _armedAtMs == 0) {
      debugPrint('SCAN IGNORED (not armed)');
      return;
    }
    if (createdAtMs == null || createdAtMs < _armedAtMs) {
      return;
    }

    final freshnessDiffMs = nowMs - createdAtMs;
    final isValidBridgeScan = _isLaptopBridgeScanRow(data);

    debugPrint('SCAN RECEIVED scanId=${doc.id}');
    debugPrint('createdAtMs: $createdAtMs');
    debugPrint('current time: $nowMs');
    debugPrint('freshness difference: $freshnessDiffMs');
    debugPrint('SELECTED DOOR: $selectedDoorId');
    debugPrint('CURRENT UID: ${currentUser.uid}');

    if (_isProcessing) {
      return;
    }
    if (!isValidBridgeScan) {
      debugPrint('SCAN ROW INVALID AFTER ARM FILTERS');
      if (mounted) {
        setState(() => _statusMessage = 'Invalid or expired bridge scan');
      }
      debugPrint('allowed/denied: denied (invalid or stale scan event)');
      return;
    }

    // Replay dedupe by createdAtMs only (not document id or scan userId).
    if (createdAtMs <= _lastProcessedTime) {
      // ignore: avoid_print
      print('IGNORED OLD SCAN: $createdAtMs');
      return;
    }
    _lastProcessedTime = createdAtMs;
    // ignore: avoid_print
    print('NEW SCAN DETECTED: ${doc.id}');
    // ignore: avoid_print
    print('createdAtMs: $createdAtMs');
    debugPrint('SCAN FRESH');

    if (mounted) {
      setState(() {
        _isProcessing = true;
        _statusMessage = 'Reader detected. Processing...';
      });
    }

    unawaited(
      _completeBridgeScanWorkflow(
        doc,
        currentUser,
        armPurpose,
        selectedDoorId,
      ),
    );
  }

  Future<void> _completeBridgeScanWorkflow(
    DocumentSnapshot<Map<String, dynamic>> doc,
    User currentUser,
    _BridgeArmPurpose purpose,
    String doorContextId,
  ) async {
    try {
      final currentUid = currentUser.uid;
      debugPrint('currentUid: $currentUid');
      final profile = await _loadBridgeUserProfile(currentUid);

      if (purpose == _BridgeArmPurpose.clockAttendance) {
        final wasClockIn = await _writeAttendanceBridgeMetadata(
          userId: currentUid,
          userName: profile.name,
          employeeId: profile.employeeId,
          email: profile.email,
          role: profile.role,
          attendanceOnly: true,
          notifyUser: false,
        );
        if (mounted) {
          setState(() => _statusMessage = 'Attendance saved');
        }
        debugPrint('bridge: attendance clock only');
        await _openResultScreen(
          success: true,
          doorName: 'Attendance',
          userName: profile.name,
          time: DateTime.now(),
          showDoorDetail: false,
          timeDetailLabel: wasClockIn ? 'Clock In' : 'Clock Out',
        );
        await _refreshWaveClockLabel();
        return;
      }

      final normalizedDoor = DoorPortalPolicy.normalizeDoorKey(doorContextId);
      final allowedDoorsForRole =
          DoorPortalPolicy.strictAllowedDoorsForRole(profile.role);
      final isAllowed = allowedDoorsForRole.contains(normalizedDoor);
      final selectedDoorName = _doorNameFromKey(normalizedDoor);
      debugPrint('selectedDoorId: $normalizedDoor');
      debugPrint('selectedDoorName: $selectedDoorName');
      debugPrint('accessDecision: ${isAllowed ? 'granted' : 'denied'}');
      if (!isAllowed) {
        debugPrint('allowed/denied: denied');
        unawaited(
          _writeAccessLog(
            scanId: doc.id,
            userId: currentUid,
            userName: profile.name,
            employeeId: profile.employeeId,
            role: profile.role,
            selectedDoorId: normalizedDoor,
            selectedDoorName: selectedDoorName,
            status: 'denied',
            reason: 'role_not_allowed',
          ).catchError((Object e, StackTrace st) {
            debugPrint('ACCESS LOG WRITE ERROR: $e');
          }),
        );
        if (mounted) {
          setState(() => _statusMessage = 'Access denied');
        }
        await _openResultScreen(
          success: false,
          doorName: selectedDoorName,
          userName: profile.name,
          time: DateTime.now(),
          showDoorDetail: purpose != _BridgeArmPurpose.clockAttendance,
        );
        return;
      }

      await _writeAccessLog(
        scanId: doc.id,
        userId: currentUid,
        userName: profile.name,
        employeeId: profile.employeeId,
        role: profile.role,
        selectedDoorId: normalizedDoor,
        selectedDoorName: selectedDoorName,
        status: 'granted',
        reason: 'role_allowed',
      );

      if (mounted) {
        setState(() => _statusMessage = 'Access granted');
      }
      debugPrint('allowed/denied: allowed (door access only)');
      await _openResultScreen(
        success: true,
        doorName: selectedDoorName,
        userName: profile.name,
        time: DateTime.now(),
      );
    } catch (e) {
      debugPrint('Laptop bridge processing failed: $e');
      debugPrint('BRIDGE WORKFLOW ERROR: $e');
      final selectedDoorName = purpose == _BridgeArmPurpose.clockAttendance
          ? 'Attendance'
          : _doorNameFromKey(DoorPortalPolicy.normalizeDoorKey(doorContextId));
      final fallbackUserName = currentUser.uid;
      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
      await _openResultScreen(
        success: false,
        doorName: selectedDoorName,
        userName: fallbackUserName,
        time: DateTime.now(),
        showDoorDetail: purpose != _BridgeArmPurpose.clockAttendance,
      );
      await _refreshWaveClockLabel();
    } finally {
      _resetBridgeSessionAfterResult();
      if (mounted) {
        setState(() {
          _isProcessing = false;
          if (_statusMessage == 'Reader detected. Processing...') {
            _statusMessage = '';
          }
        });
      } else {
        _isProcessing = false;
      }
    }
    if (!_laptopBridgeModeEnabled) return;
    unawaited(_startLaptopBridgeListener());
  }

  Future<void> _loadCompanyInfo() async {
    try {
      final currentUser = _firebaseAuthService.currentFirebaseUser;
      if (currentUser == null) return;
      final fetchedRules = await DoorPortalPolicy.fetchRulesFromFirestore();

      final profileData = await _userProfileService.resolveUserProfileData(
        currentUser,
      );
      if (!mounted) return;

      if (profileData != null && profileData.isNotEmpty) {
        final normalizedProfile = _userProfileService.buildProfileData(
          profileData,
          authUser: currentUser,
          fallbackEmail: currentUser.email,
        );
        final resolvedRole = DoorPortalPolicy.normalizeRoleLabel(
          _userProfileService.readString(normalizedProfile['role']),
        );
        final resolvedEmployeeId =
            _userProfileService.readString(normalizedProfile['employeeId']) ??
            currentUser.uid;

        setState(() {
          _companyName =
              _userProfileService.readString(normalizedProfile['company']) ??
              'Vertex Industrial';
          _doorAccessRules = fetchedRules;
          _userRole = resolvedRole;
          _employeeId = resolvedEmployeeId;
          final loc = _userProfileService.readString(
            normalizedProfile['location'],
          );
          if (loc != null && loc.isNotEmpty) {
            _locationName = loc;
          }
          final defaultDoor = DoorPortalPolicy.defaultDoorForRole(
            resolvedRole,
            fetchedRules,
          );
          _selectedDoorKey = defaultDoor;
          _armedDoorAccessKey =
              DoorPortalPolicy.normalizeDoorKey(defaultDoor);
        });
      } else {
        setState(() {
          _companyName = 'Vertex Industrial';
          _doorAccessRules = fetchedRules;
          _userRole = 'Employee';
          _employeeId = currentUser.uid;
          _selectedDoorKey = DoorPortalPolicy.defaultDoorForRole(
            _userRole,
            fetchedRules,
          );
          _armedDoorAccessKey =
              DoorPortalPolicy.normalizeDoorKey(_selectedDoorKey);
        });
      }
    } catch (_) {
      if (!mounted) return;
      final currentUser = _firebaseAuthService.currentFirebaseUser;
      setState(() {
        _companyName = 'Vertex Industrial';
        _doorAccessRules = DoorPortalPolicy.kDefaultRules;
        _userRole = 'Employee';
        _employeeId = currentUser?.uid ?? '-';
        _selectedDoorKey = DoorPortalPolicy.defaultDoorForRole(
          _userRole,
          DoorPortalPolicy.kDefaultRules,
        );
        _armedDoorAccessKey =
            DoorPortalPolicy.normalizeDoorKey(_selectedDoorKey);
      });
    } finally {
      await _refreshWaveClockLabel();
      _syncDoorPortalSnapshot();
    }
  }

  /// Updates only the centre wave label (Clock In / Clock Out) from attendance.
  Future<void> _refreshWaveClockLabel() async {
    try {
      final user = _firebaseAuthService.currentFirebaseUser;
      if (user == null) {
        if (mounted) setState(() => _clockOutLabel = false);
        return;
      }
      final identity = await _userProfileService.resolveUserIdentity(user);
      final record = await _attendanceService.getTodayRecord(
        identity.userKey,
        identityKeys: identity.legacyKeys,
      );
      if (!mounted) return;
      final showOut = record != null;
      setState(() => _clockOutLabel = showOut);
    } catch (_) {
      if (mounted) setState(() => _clockOutLabel = false);
    }
  }

  // ---------------- Attendance clock vs door access ----------------

  /// Role-based 4-digit PIN before any door access attempt.
  Future<bool> _requireDoorAccessPin({
    required String role,
    required String doorTitle,
  }) async {
    const maxAttempts = 5;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      if (!mounted) return false;
      final entered = await DoorPinDialog.show(
        context,
        doorTitle: doorTitle,
      );
      if (entered == null) return false;
      if (await DoorPinPolicy.verify(role, entered)) return true;
      _showMessage('Incorrect door access PIN. Try again.', isError: true);
    }
    _showMessage('Too many failed PIN attempts.', isError: true);
    return false;
  }

  /// Mandatory fingerprint before every clock-in (all users, all flows).
  Future<void> _requireFingerprintForCheckIn() async {
    final available = await _biometricService.isBiometricAvailable();
    if (!available) {
      throw Exception(
        'Fingerprint is required to clock in. Please enroll biometrics on this device.',
      );
    }
    if (mounted) {
      setState(() => _statusMessage = 'Verify fingerprint to clock in...');
    }
    final verified = await _biometricService.authenticate(
      reason: 'Verify your fingerprint to clock in',
      requireFreshAuth: true,
    );
    if (!verified) {
      throw Exception('Fingerprint verification failed. Clock in cancelled.');
    }
  }

  Future<void> _armLaptopBridgeForNextScan(
    _BridgeArmPurpose purpose, {
    String? doorKey,
  }) async {
    if (!_laptopBridgeModeEnabled) return;
    if (purpose == _BridgeArmPurpose.clockAttendance) {
      try {
        final currentUser = _firebaseAuthService.currentFirebaseUser;
        if (currentUser == null) {
          throw Exception('User not authenticated. Please login again.');
        }
        final identity =
            await _userProfileService.resolveUserIdentity(currentUser);
        final open = await _attendanceService.getTodayRecord(
          identity.userKey,
          identityKeys: identity.legacyKeys,
        );
        if (open == null) {
          await _requireFingerprintForCheckIn();
        }
      } catch (e) {
        if (mounted) {
          setState(() => _statusMessage = 'Clock in cancelled');
        }
        _showMessage(
          e.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
        return;
      }
    }
    // Door access is secured by role PIN in [_handleDoorAccessTap].

    _bridgeArmPurpose = purpose;
    if (purpose == _BridgeArmPurpose.doorAccess && doorKey != null) {
      _armedDoorAccessKey = DoorPortalPolicy.normalizeDoorKey(doorKey);
    }

    _bridgeArmedPollTimer?.cancel();
    final armedAtClock = DateTime.now().millisecondsSinceEpoch;
    _armedAtMs = armedAtClock;
    _lastProcessedTime = 0;
    _lastPolledBridgeDocId = null;
    _lastPolledBridgeCreatedAtMs = 0;
    _bridgeArmed = true;
    if (!mounted) return;
    setState(() {
      _statusMessage = purpose == _BridgeArmPurpose.clockAttendance
          ? 'Waiting for ACR122U scan (Attendance)...'
          : 'Waiting for ACR122U scan (${_doorNameFromKey(_armedDoorAccessKey)})...';
    });

    await _startLaptopBridgeListener();
    if (!mounted) return;
    _startArmedBridgePollWindow();
    _showMessage(
      purpose == _BridgeArmPurpose.clockAttendance
          ? 'Wave for attendance at the reader.'
          : 'Wave for door access at the reader.',
      isError: false,
    );
  }

  Future<void> _handleClockAttendanceTap() async {
    if (_isProcessing) return;

    if (_laptopBridgeModeEnabled) {
      await _armLaptopBridgeForNextScan(_BridgeArmPurpose.clockAttendance);
      return;
    }

    setState(() {
      _isProcessing = true;
      _statusMessage = 'Processing attendance...';
    });

    try {
      final currentUser = _firebaseAuthService.currentFirebaseUser;
      if (currentUser == null) {
        throw Exception('User not authenticated. Please login again.');
      }
      final identity = await _userProfileService.resolveUserIdentity(currentUser);
      final userId = identity.userKey;

      final openToday = await _attendanceService.getTodayRecord(
        userId,
        identityKeys: identity.legacyKeys,
      );
      if (openToday == null) {
        await _requireFingerprintForCheckIn();
      }

      final baseTokenSeed = _hceBaseTokenSeed(userId);
      final nfcTagId = await _getAccessIdForAttendance(
        userId: userId,
        baseTokenSeed: baseTokenSeed,
        identity: identity,
        attendanceOnlyWave: true,
      );
      await _recordAttendance(
        userId: userId,
        accessId: nfcTagId,
        identity: identity,
        doorKeyForLocation: null,
        requireBiometricForCheckIn: false,
      );
    } catch (e) {
      setState(() => _statusMessage = 'Error occurred');
      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      try {
        await _hceService.deactivateToken(reason: 'flow_complete');
      } catch (_) {
        // Ignore bridge cleanup failures.
      }
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() {
            _isProcessing = false;
            _statusMessage = '';
          });
        }
      });
    }
  }

  String _roleFromIdentity(ResolvedUserIdentity identity) {
    final raw = _userProfileService.readString(identity.profileData['role']);
    if (raw == null || raw.trim().isEmpty) {
      return _userRole;
    }
    return DoorPortalPolicy.normalizeRoleLabel(raw);
  }

  void _syncDoorPortalSnapshot() {
    if (!mounted) return;
    final notifier = widget.doorPortalSnapshot;
    notifier.value = DoorPortalSnapshot(
      userRole: _userRole,
      employeeId: _employeeId,
      ruleMap: Map<String, List<String>>.from(_doorAccessRules),
      selectedDoorKey: _selectedDoorKey,
    );
  }

  /// Invoked by [DoorAccessScreen] so bridge / HCE logic stays centralized here.
  Future<void> triggerDoorAccess(DoorAccessOption door) =>
      _handleDoorAccessTap(door);

  Future<void> _handleDoorAccessTap(DoorAccessOption door) async {
    if (_isProcessing) return;
    setState(() => _selectedDoorKey = door.key);
    _syncDoorPortalSnapshot();

    final currentUser = _firebaseAuthService.currentFirebaseUser;
    if (currentUser == null) {
      _showMessage('User not authenticated. Please login again.', isError: true);
      return;
    }
    final identity = await _userProfileService.resolveUserIdentity(currentUser);
    final role = _roleFromIdentity(identity);
    final pinOk = await _requireDoorAccessPin(
      role: role,
      doorTitle: door.title,
    );
    if (!pinOk) return;

    if (_laptopBridgeModeEnabled) {
      await _armLaptopBridgeForNextScan(
        _BridgeArmPurpose.doorAccess,
        doorKey: door.key,
      );
      return;
    }

    setState(() {
      _isProcessing = true;
      _statusMessage = 'Wave for ${door.title}...';
    });

    try {
      final userId = identity.userKey;
      final doorId = DoorPortalPolicy.normalizeDoorKey(door.key);

      final baseTokenSeed = _hceBaseTokenSeed(userId);
      final accessId = await _getAccessIdForAttendance(
        userId: userId,
        baseTokenSeed: baseTokenSeed,
        identity: identity,
        readerPayloadDoorKey: door.key,
        readerRoleOverride: role,
      );

      final allowed = DoorPortalPolicy.canAccessDoorForRole(
        role,
        doorId,
        _doorAccessRules,
      );

      await _writeAccessLog(
        scanId: accessId,
        userId: userId,
        userName: identity.name ?? userId,
        employeeId: identity.employeeId ?? '',
        role: role,
        selectedDoorId: doorId,
        selectedDoorName: door.title,
        status: allowed ? 'granted' : 'denied',
        reason: allowed ? null : 'role_not_allowed',
        source: 'phone_hce',
      );

      if (mounted) {
        setState(() {
          _statusMessage = allowed ? 'Access granted' : 'Access denied';
        });
      }

      await _openResultScreen(
        success: allowed,
        doorName: door.title,
        userName: identity.name ?? userId,
        time: DateTime.now(),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _statusMessage = 'Error occurred');
      }
      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
      final uid = _firebaseAuthService.currentFirebaseUser?.uid ?? 'User';
      await _openResultScreen(
        success: false,
        doorName: door.title,
        userName: uid,
        time: DateTime.now(),
      );
    } finally {
      try {
        await _hceService.deactivateToken(reason: 'flow_complete');
      } catch (_) {}
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() {
            _isProcessing = false;
            _statusMessage = '';
          });
        }
      });
    }
  }

  static String _hceBaseTokenSeed(String userId) {
    final n = DateTime.now();
    final y = n.year.toString().padLeft(4, '0');
    final m = n.month.toString().padLeft(2, '0');
    final d = n.day.toString().padLeft(2, '0');
    return '$userId:$y$m$d';
  }

  Future<String> _getAccessIdForAttendance({
    required String userId,
    required String baseTokenSeed,
    required ResolvedUserIdentity identity,
    String? readerPayloadDoorKey,
    bool attendanceOnlyWave = false,
    String? readerRoleOverride,
  }) async {
    final hceSupported = await _hceService.isSupported();
    if (hceSupported) {
      try {
        setState(() => _statusMessage = 'Activating phone access token...');
        final now = DateTime.now();
        final expiresAt = now.add(const Duration(seconds: 45));
        final shortToken = _buildShortLivedToken(
          userId: userId,
          baseToken: baseTokenSeed,
          now: now,
        );
        final sessionId = '${userId.hashCode}_${now.millisecondsSinceEpoch}';
        final readerPayload = await _buildReaderPayload(
          userId: userId,
          shortToken: shortToken,
          identity: identity,
          sessionId: sessionId,
          selectedDoorOverride: readerPayloadDoorKey,
          attendanceOnlyWave: attendanceOnlyWave,
          readerRoleOverride: readerRoleOverride,
        );
        _pendingHceSessionId = sessionId;
        _hceValidationCompleter = Completer<String>();

        await _hceService.activateToken(
          userId: userId,
          token: shortToken,
          expiresAt: expiresAt,
          sessionId: sessionId,
          payload: readerPayload,
        );
        debugPrint('HCE token activated for $userId, expires at $expiresAt');

        setState(() => _statusMessage = 'Wave phone to ACR122U reader...');
        final accessId = await _waitForHceValidation(sessionId);
        return accessId;
      } catch (e) {
        debugPrint('HCE flow failed: $e');
        rethrow;
      } finally {
        _hceValidationCompleter = null;
        _pendingHceSessionId = null;
      }
    }

    setState(() => _statusMessage = 'Scanning NFC card...');
    final fallbackTag = await _nfcService.startScanning();
    if (fallbackTag == null || fallbackTag.isEmpty) {
      throw Exception(AppConstants.nfcScanError);
    }
    return fallbackTag;
  }

  Future<String> _waitForHceValidation(String sessionId) async {
    final eventFuture = _hceValidationCompleter!.future;
    final startedAt = DateTime.now();
    while (DateTime.now().difference(startedAt) < const Duration(seconds: 8)) {
      if (_hceValidationCompleter != null &&
          _hceValidationCompleter!.isCompleted) {
        return await eventFuture;
      }

      final state = await _hceService.getTokenState();
      final stateSession = state['sessionId']?.toString();
      final hadApdu = state['hadApdu'] == true;
      final isActive = state['active'] == true;
      if (stateSession == sessionId && hadApdu) {
        return 'hce:$sessionId';
      }
      // Fallback for readers that drop link quickly after APDU exchange and
      // skip/lose Flutter event delivery.
      if (!isActive &&
          DateTime.now().difference(startedAt) > const Duration(seconds: 2)) {
        return 'hce:$sessionId';
      }

      await Future.delayed(const Duration(milliseconds: 300));
    }

    if (mounted) {
      setState(() {
        _statusMessage = 'No APDU confirmation. Proceeding...';
      });
    }
    // Detect-first fallback:
    // If the reader path does not relay APDU validation events back to Flutter
    // in time, continue with the active HCE session id so attendance can still
    // be recorded.
    return 'hce:$sessionId';
  }

  String _buildShortLivedToken({
    required String userId,
    required String baseToken,
    required DateTime now,
  }) {
    final random = math.Random.secure().nextInt(0xFFFFFF).toRadixString(16);
    final tokenHead = baseToken.length > 12 ? baseToken.substring(0, 12) : baseToken;
    return '$userId:${now.millisecondsSinceEpoch}:$tokenHead:$random';
  }

  Future<void> _recordAttendance({
    required String userId,
    required String accessId,
    required ResolvedUserIdentity identity,
    String? doorKeyForLocation,
    bool requireBiometricForCheckIn = true,
  }) async {
    setState(() => _statusMessage = 'Recording attendance...');
    final resolvedDoorLabel = doorKeyForLocation == null
        ? 'Attendance'
        : DoorAccessOption.all
            .firstWhere(
              (door) =>
                  door.key ==
                  DoorPortalPolicy.normalizeDoorKey(doorKeyForLocation),
              orElse: () => DoorAccessOption.all.last,
            )
            .title;
    final location = doorKeyForLocation == null
        ? '$_companyName - $_locationName - Attendance'
        : '$_companyName - $_locationName - $resolvedDoorLabel Door';
    final todayRecord = await _attendanceService.getTodayRecord(
      userId,
      identityKeys: identity.legacyKeys,
    );

    final isCheckIn = todayRecord == null;

    if (isCheckIn) {
      if (requireBiometricForCheckIn) {
        await _requireFingerprintForCheckIn();
      }

      await _attendanceService.recordCheckIn(
        visitorId: userId,
        location: location,
        nfcTagId: accessId,
        userUid: identity.uid,
        employeeId: identity.employeeId,
        userEmail: identity.email,
        userName: identity.name,
        identityKeys: identity.identityKeys,
      );
      setState(() => _statusMessage = 'Checked In!');
      _showMessage('Successfully Checked In!', isError: false);
    } else {
      await _attendanceService.recordCheckOut(
        visitorId: userId,
        nfcTagId: accessId,
        userUid: identity.uid,
        employeeId: identity.employeeId,
        userEmail: identity.email,
        userName: identity.name,
        identityKeys: identity.identityKeys,
      );
      setState(() => _statusMessage = 'Checked Out!');
      _showMessage('Successfully Checked Out!', isError: false);
    }
    await _refreshWaveClockLabel();
  }

  Future<String> _buildReaderPayload({
    required String userId,
    required String shortToken,
    required ResolvedUserIdentity identity,
    required String sessionId,
    String? selectedDoorOverride,
    bool attendanceOnlyWave = false,
    String? readerRoleOverride,
  }) async {
    final policyRole = readerRoleOverride ?? _userRole;
    final allowedDoors =
        DoorPortalPolicy.allowedDoorsForRole(policyRole, _doorAccessRules);
    late final String selectedDoor;
    late final bool canAccessSelectedDoor;
    if (attendanceOnlyWave) {
      selectedDoor = 'attendance';
      canAccessSelectedDoor = true;
    } else {
      final normalized = selectedDoorOverride != null
          ? DoorPortalPolicy.normalizeDoorKey(selectedDoorOverride)
          : DoorPortalPolicy.normalizeDoorKey(_selectedDoorKey);
      selectedDoor = normalized;
      canAccessSelectedDoor = allowedDoors.contains(normalized);
    }
    final payload = <String, dynamic>{
      'schema': 'vertex_acr122u_v1',
      'reader': 'ACR122U',
      'sessionId': sessionId,
      'timestampMs': DateTime.now().millisecondsSinceEpoch,
      'company': _companyName,
      'location': _locationName,
      'user': {
        'userId': userId,
        'uid': identity.uid,
        'employeeId': identity.employeeId ?? _employeeId,
        'name': identity.name,
        'email': identity.email,
        'role': DoorPortalPolicy.normalizeRoleLabel(policyRole),
      },
      'doorAccess': {
        'selectedDoor': selectedDoor,
        'allowedDoors': allowedDoors,
        'canAccessSelectedDoor': canAccessSelectedDoor,
      },
      'token': shortToken,
      'source': {
        'policy': 'firestore:access_control/door_policy.roleAccess',
        'roleKey': DoorPortalPolicy.rolePolicyKey(policyRole),
      },
    };
    return jsonEncode(payload);
  }

  void _showMessage(String message, {required bool isError}) {
    final color = isError ? VertexPalette.danger : VertexPalette.success;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.22),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: color.withValues(alpha: 0.55),
                  ),
                ),
                child: Icon(
                  isError
                      ? Icons.error_outline_rounded
                      : Icons.check_circle_outline_rounded,
                  color: color,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: VertexPalette.cardBase,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: color.withValues(alpha: 0.4)),
          ),
          duration: const Duration(seconds: 3),
        ),
      );
  }

  // ---------------- Staggered reveal helper ----------------
  Widget _reveal({
    required double start,
    required double end,
    required Widget child,
    double translate = 24,
  }) {
    final anim = CurvedAnimation(
      parent: _intro,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: anim,
      builder: (_, c) => Opacity(
        opacity: anim.value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - anim.value) * translate),
          child: c,
        ),
      ),
      child: child,
    );
  }

  // ---------------- UI ----------------
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: VertexPalette.darkNavy,
      body: Stack(
        children: [
          const VertexBackdrop(),
          SafeArea(
            child: Column(
              children: [
                _reveal(start: 0.00, end: 0.50, child: _buildHeader()),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 120),
                    child: Column(
                      children: [
                        _reveal(
                          start: 0.15,
                          end: 0.70,
                          child: _buildCompanyCard(),
                        ),
                        SizedBox(height: size.height * 0.028),
                        _reveal(
                          start: 0.30,
                          end: 0.90,
                          translate: 32,
                          child: _buildNfcSection(size),
                        ),
                        const SizedBox(height: 22),
                        _buildStatusMessage(),
                        const SizedBox(height: 18),
                        _reveal(
                          start: 0.55,
                          end: 1.00,
                          child: _buildInstructions(),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- Header ----------------
  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: VertexPalette.primaryBlue,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: VertexPalette.primaryBlue.withValues(
                              alpha: 0.7,
                            ),
                            blurRadius: 10,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _getGreeting().toUpperCase(),
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: VertexPalette.primaryBlue,
                        letterSpacing: 1.6,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text('Welcome Back', style: VertexPalette.h1),
                const SizedBox(height: 4),
                Text(
                  'Secure access portal ready',
                  style: VertexPalette.subtle.copyWith(
                    color: VertexPalette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          _buildTimePill(),
        ],
      ),
    );
  }

  Widget _buildTimePill() {
    return AnimatedBuilder(
      animation: _ambient,
      builder: (_, child) {
        final t = Curves.easeInOut.transform(_ambient.value);
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: VertexPalette.glassGradient,
            border: Border.all(
              color: VertexPalette.primaryBlue.withValues(alpha: 0.45),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: VertexPalette.primaryBlue.withValues(
                  alpha: 0.22 + t * 0.14,
                ),
                blurRadius: 22,
                spreadRadius: 1,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: child,
        );
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              shape: BoxShape.circle,
              border: Border.all(
                color: VertexPalette.primaryBlue.withValues(alpha: 0.45),
              ),
            ),
            child: const Icon(
              Icons.access_time_rounded,
              size: 14,
              color: VertexPalette.primaryBlue,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _currentTime.isEmpty ? '--:--' : _currentTime,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  // ---------------- Company / Status Card ----------------
  Widget _buildCompanyCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: VertexPalette.glassCard(radius: 26, glowAlpha: 0.18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  height: 3,
                  width: 40,
                  decoration: BoxDecoration(
                    gradient: VertexPalette.brandGradient,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const SizedBox(width: 10),
                const Text(
                  'COMPANY PORTAL',
                  style: TextStyle(
                    color: VertexPalette.textFaint,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                  ),
                ),
                const Spacer(),
                _neonPill(
                  icon: Icons.shield_rounded,
                  label: 'SECURED',
                  color: VertexPalette.primaryBlue,
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                SizedBox(
                  width: 58,
                  height: 58,
                  child: Image.asset(
                    'assets/images/vertex_symbol_mark.png',
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.apartment_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'COMPANY',
                        style: VertexPalette.eyebrow,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _companyName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.3,
                          height: 1.1,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.white.withValues(alpha: 0.0),
                    Colors.white.withValues(alpha: 0.18),
                    Colors.white.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(
                  Icons.location_on_rounded,
                  size: 14,
                  color: VertexPalette.primaryBlue.withValues(alpha: 0.9),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    _locationName,
                    style: const TextStyle(
                      color: VertexPalette.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Spacer(),
                _neonPill(
                  icon: Icons.verified_user_rounded,
                  label: 'ACTIVE',
                  color: VertexPalette.success,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _neonPill({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: color.withValues(alpha: 0.14),
        border: Border.all(color: color.withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.28),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.1,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- NFC Section ----------------
  Widget _buildNfcSection(Size size) {
    final buttonSize = (size.width * 0.58).clamp(190.0, 230.0);

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: VertexPalette.glassGradient,
            border: Border.all(
              color: VertexPalette.primaryBlue.withValues(alpha: 0.45),
            ),
          ),
          child: const Text(
            'VERTEX SECURE WAVE',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: 2,
            ),
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: buttonSize + 180,
          height: buttonSize + 180,
          child: Stack(
            alignment: Alignment.center,
            children: [
              _buildAmbientRings(buttonSize),
              AnimatedNfcButton(
                size: buttonSize,
                isProcessing: _isProcessing,
                onTap: _handleClockAttendanceTap,
                label: _clockOutLabel ? 'Clock Out' : 'Clock In',
                icon: _clockOutLabel
                    ? Icons.logout_rounded
                    : Icons.login_rounded,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAmbientRings(double buttonSize) {
    return AnimatedBuilder(
      animation: _ambient,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_ambient.value);
        return Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: buttonSize + 140,
              height: buttonSize + 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    VertexPalette.primaryBlue.withValues(
                      alpha: 0.16 + t * 0.10,
                    ),
                    VertexPalette.accentMagenta.withValues(alpha: 0.05),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.55, 1.0],
                ),
              ),
            ),
            Transform.rotate(
              angle: t * math.pi * 0.6,
              child: Container(
                width: buttonSize + 80 + t * 18,
                height: buttonSize + 80 + t * 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: VertexPalette.primaryBlue.withValues(
                      alpha: 0.25 + t * 0.18,
                    ),
                    width: 1.2,
                  ),
                ),
              ),
            ),
            Transform.rotate(
              angle: -t * math.pi * 0.4,
              child: Container(
                width: buttonSize + 40,
                height: buttonSize + 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: VertexPalette.accentMagenta.withValues(
                      alpha: 0.18 + t * 0.18,
                    ),
                    width: 1,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ---------------- Status Message ----------------
  Widget _buildStatusMessage() {
    final hasMessage = _statusMessage.isNotEmpty;
    final color = _statusMessage.contains('Error')
        ? VertexPalette.danger
        : _statusMessage.contains('Checked')
        ? VertexPalette.success
        : VertexPalette.primaryBlue;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: a, child: child),
      ),
      child: hasMessage
          ? Container(
              key: ValueKey(_statusMessage),
              padding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 11,
              ),
              decoration: BoxDecoration(
                color: VertexPalette.cardBase,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: color.withValues(alpha: 0.55)),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.35),
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(alpha: 0.8),
                          blurRadius: 10,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    _statusMessage,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: color,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
            )
          : const SizedBox(height: 32),
    );
  }
 
  // ---------------- Instructions ----------------
  Widget _buildInstructions() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: VertexPalette.glassCard(radius: 22, glowAlpha: 0.12),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: VertexPalette.brandGradient,
                boxShadow: [
                  BoxShadow(
                    color: VertexPalette.primaryBlue.withValues(alpha: 0.50),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: const Icon(
                Icons.touch_app_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tap to Start', style: VertexPalette.title),
                  SizedBox(height: 3),
                  Text(
                    'Then wave your card near the reader',
                    style: VertexPalette.subtle,
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: VertexPalette.primaryBlue.withValues(alpha: 0.14),
                border: Border.all(
                  color: VertexPalette.primaryBlue.withValues(alpha: 0.45),
                ),
              ),
              child: const Icon(
                Icons.arrow_forward_rounded,
                color: VertexPalette.primaryBlue,
                size: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
