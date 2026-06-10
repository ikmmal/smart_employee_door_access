import 'package:cloud_firestore/cloud_firestore.dart';

/// Shared door-access rules normalization and Firestore policy loading,
/// extracted from Home so DoorAccessScreen stays in sync without duplicating logic.
final class DoorPortalPolicy {
  DoorPortalPolicy._();

  static const Map<String, List<String>> kDefaultRules = {
    'production_manager': [
      'production_manager_door',
      'hr_door',
      'employee_door',
    ],
    'hr': ['hr_door', 'employee_door'],
    'employee': ['employee_door'],
  };

  static Future<Map<String, List<String>>> fetchRulesFromFirestore() async {
    try {
      final ref = FirebaseFirestore.instance
          .collection('access_control')
          .doc('door_policy');
      final doc = await ref.get();
      final data = doc.data();
      if (data == null) {
        await ref.set({
          'roleAccess': kDefaultRules,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        return kDefaultRules;
      }

      final rawRules = data['roleAccess'];
      if (rawRules is! Map) {
        await ref.set({
          'roleAccess': kDefaultRules,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        return kDefaultRules;
      }

      final normalized = <String, List<String>>{};
      for (final entry in rawRules.entries) {
        final key = entry.key.toString();
        final roleKey = rolePolicyKey(key);
        final value = entry.value;
        if (value is List) {
          normalized[roleKey] = value
              .map((item) => normalizeDoorKey(item.toString()))
              .where((item) => item.isNotEmpty)
              .toSet()
              .toList();
        }
      }

      if (normalized.isEmpty) return kDefaultRules;
      return {
        'production_manager':
            normalized['production_manager'] ??
                kDefaultRules['production_manager']!,
        'hr': normalized['hr'] ?? kDefaultRules['hr']!,
        'employee':
            normalized['employee'] ?? kDefaultRules['employee']!,
      };
    } catch (_) {
      return kDefaultRules;
    }
  }

  static bool isProductionManagerRole(String? role) {
    final normalized = (role ?? '').trim().toLowerCase();
    final compact = normalized.replaceAll(RegExp(r'[^a-z]'), '');
    return compact == 'productionmanager' ||
        compact == 'manager' ||
        compact == 'admin' ||
        compact == 'administrator' ||
        compact == 'productionlead';
  }

  static bool isHrRole(String? role) {
    final normalized = (role ?? '').trim().toLowerCase();
    final compact = normalized.replaceAll(RegExp(r'[^a-z]'), '');
    return compact == 'hr' ||
        compact == 'hcm' ||
        compact == 'humanresources' ||
        compact == 'humanresource' ||
        compact == 'humancapitalmanagement' ||
        compact.contains('humanresource') ||
        compact.contains('humancapital') ||
        compact == 'peopleops';
  }

  static String normalizeRoleLabel(String? role) {
    if (isProductionManagerRole(role)) return 'Production Manager';
    if (isHrRole(role)) return 'HR';
    return 'Employee';
  }

  static String rolePolicyKey(String role) {
    if (isProductionManagerRole(role)) return 'production_manager';
    if (isHrRole(role)) return 'hr';
    return 'employee';
  }

  static String normalizeDoorKey(String doorKey) {
    final value = doorKey.trim().toLowerCase();
    if (value == 'production_manager' ||
        value == 'production_manager_door') {
      return 'production_manager_door';
    }
    if (value == 'hr' || value == 'hr_door') {
      return 'hr_door';
    }
    if (value == 'employee' || value == 'employee_door') {
      return 'employee_door';
    }
    return value;
  }

  static List<String> allowedDoorsForRole(
    String role,
    Map<String, List<String>> doorRules,
  ) {
    final key = rolePolicyKey(role);
    final raw =
        doorRules[key] ?? kDefaultRules[key] ?? const ['employee_door'];
    return raw.map(normalizeDoorKey).toSet().toList();
  }

  static List<String> strictAllowedDoorsForRole(String role) {
    final normalized = normalizeRoleLabel(role);
    if (normalized == 'Production Manager') {
      return const [
        'production_manager_door',
        'hr_door',
        'employee_door',
      ];
    }
    if (normalized == 'HR') {
      return const ['hr_door', 'employee_door'];
    }
    return const ['employee_door'];
  }

  static String defaultDoorForRole(
    String role,
    Map<String, List<String>> doorRules,
  ) {
    final allowed = allowedDoorsForRole(role, doorRules);
    if (allowed.isNotEmpty) return allowed.first;
    final normalized = normalizeRoleLabel(role);
    if (normalized == 'Production Manager') {
      return 'production_manager_door';
    }
    if (normalized == 'HR') return 'hr_door';
    return 'employee_door';
  }

  static bool canAccessDoorForRole(
    String role,
    String doorKey,
    Map<String, List<String>> doorRules,
  ) {
    final normalizedDoor = normalizeDoorKey(doorKey);
    return allowedDoorsForRole(role, doorRules).contains(normalizedDoor);
  }
}

/// Aggregate UI snapshot for Home + Door tab (avoid duplicate profile fetches on the Door tab).
class DoorPortalSnapshot {
  const DoorPortalSnapshot({
    required this.userRole,
    required this.employeeId,
    required this.ruleMap,
    required this.selectedDoorKey,
  });

  final String userRole;
  final String employeeId;
  final Map<String, List<String>> ruleMap;
  final String selectedDoorKey;

  bool canAccessDoor(String doorKey) =>
      DoorPortalPolicy.canAccessDoorForRole(
        userRole,
        doorKey,
        ruleMap,
      );

  DoorPortalSnapshot copyWith({
    String? userRole,
    String? employeeId,
    Map<String, List<String>>? ruleMap,
    String? selectedDoorKey,
  }) {
    return DoorPortalSnapshot(
      userRole: userRole ?? this.userRole,
      employeeId: employeeId ?? this.employeeId,
      ruleMap: ruleMap ?? this.ruleMap,
      selectedDoorKey: selectedDoorKey ?? this.selectedDoorKey,
    );
  }
}
