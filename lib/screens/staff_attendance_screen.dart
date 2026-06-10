import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/theme/vertex_palette.dart';
import '../models/attendance_record.dart';
import '../services/attendance_service.dart';
import '../services/user_profile_service.dart';
import '../widgets/premium/vertex_backdrop.dart';

class StaffAttendanceScreen extends StatefulWidget {
  const StaffAttendanceScreen({super.key});

  @override
  State<StaffAttendanceScreen> createState() => _StaffAttendanceScreenState();
}

class _StaffAttendanceScreenState extends State<StaffAttendanceScreen> {
  final _attendanceService = AttendanceService();
  final _userProfileService = UserProfileService();

  Map<String, _StaffIdentity> _identityByKey = {};
  bool _identityReady = false;

  @override
  void initState() {
    super.initState();
    _primeIdentities();
  }

  Future<void> _primeIdentities() async {
    try {
      _identityByKey = await _buildIdentityLookup();
    } catch (_) {
      /* keep empty lookup */
    }
    if (mounted) setState(() => _identityReady = true);
  }

  Future<void> _refreshIdentityLookupQuietly() async {
    try {
      final identities = await _buildIdentityLookup();
      if (!mounted) return;
      setState(() => _identityByKey = identities);
    } catch (_) {
      /* stream still pushes attendance */
    }
  }

  List<AttendanceRecord> _filterStaffRecords(List<AttendanceRecord> raw) {
    return raw.where((record) {
      final identity = _resolveIdentity(record);
      return !_isProductionManagerRole(identity.role);
    }).toList();
  }

  Future<Map<String, _StaffIdentity>> _buildIdentityLookup() async {
    final lookup = <String, _StaffIdentity>{};
    final usersSnapshot = await FirebaseFirestore.instance.collection('users').get();

    for (final doc in usersSnapshot.docs) {
      final profile = _userProfileService.buildProfileData(
        doc.data(),
        sourceDocumentId: doc.id,
      );
      final name =
          _userProfileService.readString(profile['name']) ?? 'Unknown Staff';
      final role = _userProfileService.readString(profile['role']) ?? 'Employee';
      final employeeId = _userProfileService.readString(profile['employeeId']);
      final identity = _StaffIdentity(
        name: name,
        role: role,
        employeeId: employeeId ?? doc.id,
      );

      lookup[doc.id] = identity;
      if (employeeId != null && employeeId.isNotEmpty) {
        lookup[employeeId] = identity;
      }
    }

    return lookup;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: VertexPalette.darkNavy,
      body: Stack(
        children: [
          const VertexBackdrop(),
          SafeArea(
            child: RefreshIndicator(
              onRefresh: _refreshIdentityLookupQuietly,
              color: VertexPalette.primaryBlue,
              backgroundColor: VertexPalette.cardBase,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
                children: [
                  const Text('Staff Attendance', style: VertexPalette.h1),
                  const SizedBox(height: 6),
                  const Text('All staff attendance records', style: VertexPalette.subtle),
                  const SizedBox(height: 16),
                  if (!_identityReady)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.only(top: 30),
                        child: CircularProgressIndicator(color: VertexPalette.primaryBlue),
                      ),
                    )
                  else
                    StreamBuilder<List<AttendanceRecord>>(
                      stream: _attendanceService.streamAllRecords(limit: 250),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting &&
                            !snapshot.hasData) {
                          return const Center(
                            child: Padding(
                              padding: EdgeInsets.only(top: 30),
                              child: CircularProgressIndicator(
                                  color: VertexPalette.primaryBlue),
                            ),
                          );
                        }
                        if (snapshot.hasError) {
                          return _emptyCard(
                            'Unable to load attendance (connection or rules). Pull to retry.',
                          );
                        }
                        final filtered =
                            _filterStaffRecords(snapshot.data ?? const []);
                        if (filtered.isEmpty) {
                          return _emptyCard('No attendance records found.');
                        }
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children:
                              filtered.map(_attendanceCard).toList(),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _attendanceCard(AttendanceRecord record) {
    final resolved = _resolveIdentity(record);
    final displayId =
        resolved.employeeId.trim().isNotEmpty
            ? resolved.employeeId
            : ((record.employeeId ?? record.visitorId).trim());

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: VertexPalette.glassCard(radius: 16, glowAlpha: 0.1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(resolved.name, style: VertexPalette.title),
          const SizedBox(height: 4),
          Text(
            '${record.formattedDate} • ${resolved.role}',
            style: VertexPalette.subtle,
          ),
          const SizedBox(height: 2),
          Text('ID: $displayId', style: VertexPalette.subtle),
          const SizedBox(height: 8),
          Row(
            children: [
              _pill('In: ${record.formattedCheckIn}', VertexPalette.success),
              const SizedBox(width: 8),
              _pill('Out: ${record.formattedCheckOut}', VertexPalette.warning),
            ],
          ),
        ],
      ),
    );
  }

  _StaffIdentity _resolveIdentity(
    AttendanceRecord record, [
    Map<String, _StaffIdentity>? lookup,
  ]) {
    final resolvedLookup = lookup ?? _identityByKey;
    final nameFromRecord = (record.userName ?? '').trim();
    if (nameFromRecord.isNotEmpty) {
      return _StaffIdentity(
        name: nameFromRecord,
        role: resolvedLookup[record.userUid]?.role ??
            resolvedLookup[record.employeeId]?.role ??
            resolvedLookup[record.visitorId]?.role ??
            'Employee',
        employeeId: resolvedLookup[record.userUid]?.employeeId ??
            resolvedLookup[record.employeeId]?.employeeId ??
            resolvedLookup[record.visitorId]?.employeeId ??
            (record.employeeId ?? record.visitorId),
      );
    }

    return resolvedLookup[record.userUid] ??
        resolvedLookup[record.employeeId] ??
        resolvedLookup[record.visitorId] ??
        _StaffIdentity(
          name: record.visitorId,
          role: 'Employee',
          employeeId: record.employeeId ?? record.visitorId,
        );
  }

  bool _isProductionManagerRole(String role) {
    final normalized = role.trim().toLowerCase();
    final compact = normalized.replaceAll(RegExp(r'[^a-z]'), '');
    return compact == 'productionmanager' ||
        compact == 'manager' ||
        compact == 'admin' ||
        compact == 'administrator' ||
        compact == 'productionlead';
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _emptyCard(String message) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: VertexPalette.glassCard(radius: 16),
      child: Text(message, style: VertexPalette.subtle),
    );
  }
}

class _StaffIdentity {
  const _StaffIdentity({
    required this.name,
    required this.role,
    required this.employeeId,
  });

  final String name;
  final String role;
  final String employeeId;
}

