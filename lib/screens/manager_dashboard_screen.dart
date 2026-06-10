import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../core/theme/vertex_palette.dart';
import '../services/attendance_service.dart';
import '../widgets/premium/vertex_backdrop.dart';

class ManagerDashboardScreen extends StatefulWidget {
  const ManagerDashboardScreen({super.key});

  @override
  State<ManagerDashboardScreen> createState() => _ManagerDashboardScreenState();
}

class _ManagerDashboardScreenState extends State<ManagerDashboardScreen> {
  final _attendanceService = AttendanceService();
  bool _isLoading = true;
  int _totalEmployees = 0;
  int _attendanceToday = 0;
  int _doorLogsToday = 0;

  @override
  void initState() {
    super.initState();
    _loadSummary();
  }

  Future<void> _loadSummary() async {
    setState(() => _isLoading = true);
    try {
      final usersSnapshot = await FirebaseFirestore.instance.collection('users').get();
      final attendance = await _attendanceService.getAllRecords(limit: 300);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      final todayRecords = attendance
          .where((record) => DateTime(record.date.year, record.date.month, record.date.day) == today)
          .toList();

      if (!mounted) return;
      setState(() {
        _totalEmployees = usersSnapshot.docs.length;
        _attendanceToday = todayRecords.where((record) => record.hasCheckedIn).length;
        _doorLogsToday = todayRecords.where((record) => (record.nfcTagId ?? '').isNotEmpty).length;
      });
    } catch (_) {
      if (!mounted) return;
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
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
              onRefresh: _loadSummary,
              color: VertexPalette.primaryBlue,
              backgroundColor: VertexPalette.cardBase,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
                children: [
                  const Text('Dashboard', style: VertexPalette.h1),
                  const SizedBox(height: 6),
                  const Text('Production Manager overview', style: VertexPalette.subtle),
                  const SizedBox(height: 18),
                  if (_isLoading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.only(top: 30),
                        child: CircularProgressIndicator(color: VertexPalette.primaryBlue),
                      ),
                    )
                  else ...[
                    _summaryCard('Total Employees', _totalEmployees.toString(), Icons.groups_rounded),
                    const SizedBox(height: 12),
                    _summaryCard('Attendance Today', _attendanceToday.toString(), Icons.fact_check_rounded),
                    const SizedBox(height: 12),
                    _summaryCard('Door Access Logs Today', _doorLogsToday.toString(), Icons.door_front_door_rounded),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCard(String title, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: VertexPalette.glassCard(radius: 18, glowAlpha: 0.12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: VertexPalette.brandGradient,
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: VertexPalette.subtle),
                const SizedBox(height: 2),
                Text(value, style: VertexPalette.h2),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

