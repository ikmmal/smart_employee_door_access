import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme/vertex_palette.dart';
import '../models/attendance_record.dart';
import '../services/attendance_service.dart';
import '../services/firebase_auth_service.dart';
import '../services/user_profile_service.dart';
import '../widgets/premium/vertex_backdrop.dart';

/// -----------------------------------------------------------------------------
/// VERTEX — History (Attendance Analytics)
///
/// Summary stats match “Recent Activity” sessions from Firestore visitor records.
/// -----------------------------------------------------------------------------
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen>
    with SingleTickerProviderStateMixin {
  final _attendanceService = AttendanceService();
  final _authService = FirebaseAuthService();
  final _userProfileService = UserProfileService();

  List<_HistoryEntry> _entries = [];
  bool _isLoading = true;
  StreamSubscription<List<AttendanceRecord>>? _recordsSub;

  late final AnimationController _intro;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    _startLiveAttendance();
  }

  @override
  void dispose() {
    _recordsSub?.cancel();
    _intro.dispose();
    super.dispose();
  }

  Future<void> _startLiveAttendance() async {
    if (mounted) setState(() => _isLoading = true);
    try {
      final currentUser = _authService.currentFirebaseUser;
      if (currentUser == null) {
        if (mounted) {
          setState(() {
            _entries = [];
            _isLoading = false;
          });
        }
        return;
      }
      final identity = await _userProfileService.resolveUserIdentity(
        currentUser,
      );
      await _recordsSub?.cancel();
      _recordsSub = _attendanceService
          .streamVisitorRecordsMerged(
            identity.userKey,
            limit: 20,
            identityKeys: identity.legacyKeys,
          )
          .listen(
            _applyVisitorRecords,
            onError: (e) {
              debugPrint('Attendance stream error: $e');
              if (mounted) setState(() => _isLoading = false);
            },
          );
    } catch (e) {
      debugPrint('Error starting attendance stream: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _applyVisitorRecords(List<AttendanceRecord> records) {
    if (!mounted) return;
    final attendanceEntries = records.map((record) {
      final eventTime =
          record.checkOutTime ?? record.checkInTime ?? record.date;
      return _HistoryEntry.attendance(record: record, time: eventTime);
    }).toList();
    attendanceEntries.sort((a, b) => b.time.compareTo(a.time));
    setState(() {
      _entries = attendanceEntries;
      _isLoading = false;
    });
  }

  Future<void> _refreshData() async {
    try {
      final currentUser = _authService.currentFirebaseUser;
      if (currentUser == null) return;
      final identity = await _userProfileService.resolveUserIdentity(
        currentUser,
      );
      final records = await _attendanceService.getVisitorRecords(
        identity.userKey,
        limit: 20,
        identityKeys: identity.legacyKeys,
      );
      _applyVisitorRecords(records);
    } catch (e) {
      debugPrint('Error refreshing attendance: $e');
    }
  }

  Widget _reveal({
    required double start,
    required double end,
    required Widget child,
    double translate = 20,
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
    return Scaffold(
      backgroundColor: VertexPalette.darkNavy,
      body: Stack(
        children: [
          const VertexBackdrop(),
          SafeArea(
            child: RefreshIndicator(
              onRefresh: _refreshData,
              color: VertexPalette.primaryBlue,
              backgroundColor: VertexPalette.cardBase,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  SliverToBoxAdapter(
                    child: _reveal(
                      start: 0.00,
                      end: 0.50,
                      child: _buildHeader(),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: _reveal(
                      start: 0.15,
                      end: 0.70,
                      child: _buildSummaryRail(),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: _reveal(
                      start: 0.30,
                      end: 0.85,
                      child: _buildSectionHeader(),
                    ),
                  ),
                  if (_entries.isEmpty && !_isLoading)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _buildEmptyState(),
                    )
                  else if (_isLoading)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: CircularProgressIndicator(
                          color: VertexPalette.primaryBlue,
                        ),
                      ),
                    )
                  else
                    SliverList.builder(
                      itemCount: _entries.length,
                      itemBuilder: (context, index) =>
                          _buildHistoryItem(_entries[index], index),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 120)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- Header ----------------
  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 10),
      child: Row(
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
                        color: VertexPalette.accentMagenta,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: VertexPalette.accentMagenta.withValues(
                              alpha: 0.7,
                            ),
                            blurRadius: 10,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'SECURITY LOG',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: VertexPalette.accentMagenta,
                        letterSpacing: 1.6,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text('Attendance', style: VertexPalette.h1),
                const SizedBox(height: 4),
                const Text(
                  'Your live access history',
                  style: VertexPalette.subtle,
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: VertexPalette.brandGradient,
              boxShadow: [
                BoxShadow(
                  color: VertexPalette.secondaryViolet.withValues(alpha: 0.45),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: const Icon(
              Icons.insights_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
        ],
      ),
    );
  }

  /// Matches the number of items under “Recent Activity”.
  int get _recentActivityCount => _entries.length;

  /// Sum of (check-out − check-in) for Recent Activity rows with both times.
  /// Uses whole seconds then rounds up to minutes so short sessions are not `0m`.
  String get _formattedTotalHoursFromRecords {
    var totalSeconds = 0;
    for (final e in _entries) {
      final r = e.record;
      final cin = r.checkInTime;
      final cout = r.checkOutTime;
      if (cin == null || cout == null) continue;
      final d = cout.difference(cin);
      if (d.isNegative) continue;
      totalSeconds += d.inSeconds;
    }
    final minutes =
        totalSeconds <= 0 ? 0 : (totalSeconds + 59) ~/ 60;
    if (minutes <= 0) return '0h 0m';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '${m}m';
    if (m == 0) return '${h}h';
    return '${h}h ${m}m';
  }

  // ---------------- Summary rail ----------------
  Widget _buildSummaryRail() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          _statCard(
            icon: Icons.calendar_month_rounded,
            title: 'Sessions',
            value: '$_recentActivityCount',
            subtitle: 'In recent activity below',
            color: VertexPalette.primaryBlue,
          ),
          const SizedBox(width: 12),
          _statCard(
            icon: Icons.hourglass_bottom_rounded,
            title: 'Total Hours',
            value: _formattedTotalHoursFromRecords,
            subtitle: 'Sum of sessions below',
            color: VertexPalette.accentMagenta,
          ),
        ],
      ),
    );
  }

  Widget _statCard({
    required IconData icon,
    required String title,
    required String value,
    required String subtitle,
    required Color color,
  }) {
    return Container(
      width: 158,
      padding: const EdgeInsets.all(16),
      decoration: VertexPalette.glassCard(radius: 22, glowColor: color),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                colors: [
                  color.withValues(alpha: 0.32),
                  color.withValues(alpha: 0.10),
                ],
              ),
              border: Border.all(color: color.withValues(alpha: 0.45)),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.35),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 14),
          Text(
            title.toUpperCase(),
            style: VertexPalette.eyebrow.copyWith(color: color),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: -0.5,
                  height: 1.1,
                  shadows: [
                    Shadow(
                      color: color.withValues(alpha: 0.6),
                      blurRadius: 14,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: VertexPalette.subtle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // ---------------- Section header ----------------
  Widget _buildSectionHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 12),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 24,
            decoration: BoxDecoration(
              gradient: VertexPalette.brandGradient,
              borderRadius: BorderRadius.circular(4),
              boxShadow: [
                BoxShadow(
                  color: VertexPalette.primaryBlue.withValues(alpha: 0.55),
                  blurRadius: 10,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Recent Activity', style: VertexPalette.title),
                SizedBox(height: 2),
                Text(
                  'Check-in and check-out records',
                  style: VertexPalette.subtle,
                ),
              ],
            ),
          ),
          if (_isLoading)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: VertexPalette.primaryBlue,
              ),
            ),
        ],
      ),
    );
  }

  // ---------------- Empty state ----------------
  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 40, 24, 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 108,
              height: 108,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    VertexPalette.primaryBlue.withValues(alpha: 0.24),
                    VertexPalette.secondaryViolet.withValues(alpha: 0.10),
                    Colors.transparent,
                  ],
                ),
                border: Border.all(
                  color: VertexPalette.primaryBlue.withValues(alpha: 0.40),
                ),
                boxShadow: [
                  BoxShadow(
                    color: VertexPalette.primaryBlue.withValues(alpha: 0.35),
                    blurRadius: 30,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Icon(
                Icons.history_rounded,
                size: 46,
                color: VertexPalette.primaryBlue,
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'No attendance records yet',
              style: VertexPalette.title,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'Your check-in and check-out history will appear here once you wave your card.',
                style: VertexPalette.subtle,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- History item ----------------
  Widget _buildHistoryItem(_HistoryEntry entry, int index) {
    final record = entry.record;
    final doorName = _extractDoorName(record.location);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
      child: TweenAnimationBuilder<double>(
        duration: Duration(milliseconds: 280 + index * 40),
        tween: Tween(begin: 0, end: 1),
        curve: Curves.easeOutCubic,
        builder: (context, t, child) => Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 16),
            child: child,
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: VertexPalette.glassCard(radius: 22, glowAlpha: 0.10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            gradient: LinearGradient(
                              colors: [
                                VertexPalette.primaryBlue.withValues(
                                  alpha: 0.28,
                                ),
                                VertexPalette.secondaryViolet.withValues(
                                  alpha: 0.18,
                                ),
                              ],
                            ),
                            border: Border.all(
                              color: VertexPalette.primaryBlue.withValues(
                                alpha: 0.35,
                              ),
                            ),
                          ),
                          child: const Icon(
                            Icons.event_rounded,
                            size: 16,
                            color: VertexPalette.primaryBlue,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            record.formattedDate,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: -0.2,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (record.hasCheckedIn)
                    _statusChip(
                      label: 'SUCCESS',
                      color: VertexPalette.success,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Door: $doorName',
                style: const TextStyle(
                  color: VertexPalette.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _timeCard(
                      icon: Icons.login_rounded,
                      label: 'Check In',
                      time: record.formattedCheckIn,
                      color: VertexPalette.success,
                      isActive: record.hasCheckedIn,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _timeCard(
                      icon: Icons.logout_rounded,
                      label: 'Check Out',
                      time: record.formattedCheckOut,
                      color: VertexPalette.primaryBlue,
                      isActive: record.hasCheckedOut,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusChip({required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: color.withValues(alpha: 0.16),
        border: Border.all(color: color.withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.30),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _timeCard({
    required IconData icon,
    required String label,
    required String time,
    required Color color,
    required bool isActive,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: isActive
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  color.withValues(alpha: 0.22),
                  color.withValues(alpha: 0.06),
                ],
              )
            : LinearGradient(
                colors: [
                  Colors.white.withValues(alpha: 0.04),
                  Colors.white.withValues(alpha: 0.02),
                ],
              ),
        border: Border.all(
          color: isActive
              ? color.withValues(alpha: 0.40)
              : Colors.white.withValues(alpha: 0.06),
        ),
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.28),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              color: isActive
                  ? color.withValues(alpha: 0.25)
                  : Colors.white.withValues(alpha: 0.06),
              border: Border.all(
                color: isActive
                    ? color.withValues(alpha: 0.45)
                    : Colors.white.withValues(alpha: 0.08),
              ),
            ),
            child: Icon(
              icon,
              color: isActive ? color : VertexPalette.textFaint,
              size: 16,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: isActive ? color : VertexPalette.textFaint,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  time,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: isActive ? Colors.white : VertexPalette.textFaint,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _extractDoorName(String location) {
    final doorIndex = location.lastIndexOf(' - ');
    if (doorIndex == -1) return location.isEmpty ? 'Unknown Door' : location;
    final value = location.substring(doorIndex + 3).trim();
    return value.isEmpty ? 'Unknown Door' : value;
  }
}

class _HistoryEntry {
  const _HistoryEntry({
    required this.id,
    required this.time,
    required this.record,
  });

  factory _HistoryEntry.attendance({
    required AttendanceRecord record,
    required DateTime time,
  }) {
    return _HistoryEntry(id: record.id, time: time, record: record);
  }

  final String id;
  final DateTime time;
  final AttendanceRecord record;
}
