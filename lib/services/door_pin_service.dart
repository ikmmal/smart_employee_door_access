import 'package:cloud_firestore/cloud_firestore.dart';

import '../access/door_portal_policy.dart';

/// Door access PINs by role (HR can update PM & Employee PINs).
class DoorPinService {
  DoorPinService._();
  static final DoorPinService instance = DoorPinService._();

  static const String _collection = 'access_control';
  static const String _documentId = 'door_pins';

  static const Map<String, String> defaultPinsByRoleKey = {
    'production_manager': '9001',
    'hr': '5204',
    'employee': '1108',
  };

  /// PINs HR can reset from the employee list (PM + Employee).
  static const Set<String> hrEditableRoleKeys = {
    'production_manager',
    'employee',
  };

  /// Roles that may change their own door PIN on Profile.
  static const Set<String> selfEditableRoleKeys = {'hr'};

  Map<String, String>? _cache;

  Future<Map<String, String>> loadPins({bool forceRefresh = false}) async {
    if (!forceRefresh && _cache != null) {
      return Map<String, String>.from(_cache!);
    }

    try {
      final ref =
          FirebaseFirestore.instance.collection(_collection).doc(_documentId);
      final doc = await ref.get();
      final data = doc.data();

      if (data == null) {
        await ref.set({
          ...defaultPinsByRoleKey,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        _cache = Map<String, String>.from(defaultPinsByRoleKey);
        return Map<String, String>.from(_cache!);
      }

      final merged = Map<String, String>.from(defaultPinsByRoleKey);
      for (final key in defaultPinsByRoleKey.keys) {
        final value = data[key];
        if (value != null && value.toString().trim().length == 4) {
          merged[key] = value.toString().trim();
        }
      }
      _cache = merged;
      return Map<String, String>.from(merged);
    } catch (_) {
      _cache = Map<String, String>.from(defaultPinsByRoleKey);
      return Map<String, String>.from(_cache!);
    }
  }

  String roleKeyForRoleLabel(String? role) =>
      DoorPortalPolicy.rolePolicyKey(role ?? '');

  Future<String> pinForRole(String? role) async {
    final pins = await loadPins();
    final key = roleKeyForRoleLabel(role);
    return pins[key] ?? defaultPinsByRoleKey[key] ?? defaultPinsByRoleKey['employee']!;
  }

  Future<bool> verify(String? role, String pin) async {
    final expected = await pinForRole(role);
    return pin.trim() == expected;
  }

  Future<void> updatePinForRoleKey(String roleKey, String pin) async {
    final normalized = pin.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(normalized)) {
      throw Exception('PIN must be exactly 4 digits.');
    }
    if (!hrEditableRoleKeys.contains(roleKey)) {
      throw Exception('Only Production Manager or Employee PIN can be changed here.');
    }

    await _persistPin(roleKey, normalized);
  }

  /// HR (and other self-service roles) updating their own door PIN on Profile.
  Future<void> updateSelfServicePin(String? role, String pin) async {
    final roleKey = roleKeyForRoleLabel(role);
    final normalized = pin.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(normalized)) {
      throw Exception('PIN must be exactly 4 digits.');
    }
    if (!selfEditableRoleKeys.contains(roleKey)) {
      throw Exception('Your role cannot change door PIN from profile.');
    }

    await _persistPin(roleKey, normalized);
  }

  Future<void> _persistPin(String roleKey, String normalized) async {
    await FirebaseFirestore.instance.collection(_collection).doc(_documentId).set({
      roleKey: normalized,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    _cache ??= Map<String, String>.from(defaultPinsByRoleKey);
    _cache![roleKey] = normalized;
  }

  bool showsPinForRole(String? role) {
    return hrEditableRoleKeys.contains(roleKeyForRoleLabel(role));
  }

  bool showsSelfServicePinForRole(String? role) {
    return selfEditableRoleKeys.contains(roleKeyForRoleLabel(role));
  }
}
