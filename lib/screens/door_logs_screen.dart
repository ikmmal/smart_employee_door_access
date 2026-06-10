import 'package:flutter/material.dart';

import '../core/theme/vertex_palette.dart';
import '../services/attendance_service.dart';
import '../widgets/premium/vertex_backdrop.dart';

class DoorLogsScreen extends StatefulWidget {
  const DoorLogsScreen({super.key});

  @override
  State<DoorLogsScreen> createState() => _DoorLogsScreenState();
}

class _DoorLogsScreenState extends State<DoorLogsScreen> {
  final _attendanceService = AttendanceService();
  bool _isLoading = true;
  List<_DoorLogItem> _logs = [];

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  Future<void> _loadLogs() async {
    setState(() => _isLoading = true);
    try {
      final records = await _attendanceService.getAllRecords(limit: 300);
      final logs = records
          .where((record) => (record.nfcTagId ?? '').isNotEmpty)
          .map(
            (record) => _DoorLogItem(
              title: (record.userName ?? '').trim().isNotEmpty
                  ? record.userName!
                  : record.visitorId,
              idValue: record.employeeId ?? record.visitorId,
              time: record.formattedCheckIn,
              location: record.location,
              tag: record.nfcTagId ?? '-',
              date: record.formattedDate,
            ),
          )
          .toList();
      if (!mounted) return;
      setState(() => _logs = logs);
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
              onRefresh: _loadLogs,
              color: VertexPalette.primaryBlue,
              backgroundColor: VertexPalette.cardBase,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
                children: [
                  const Text('Door Access Logs', style: VertexPalette.h1),
                  const SizedBox(height: 6),
                  const Text('NFC access timeline for all employees', style: VertexPalette.subtle),
                  const SizedBox(height: 16),
                  if (_isLoading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.only(top: 30),
                        child: CircularProgressIndicator(color: VertexPalette.primaryBlue),
                      ),
                    )
                  else if (_logs.isEmpty)
                    _emptyCard('No door logs found.')
                  else
                    ..._logs.map(_logCard),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _logCard(_DoorLogItem item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: VertexPalette.glassCard(radius: 16, glowAlpha: 0.1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.title, style: VertexPalette.title),
          const SizedBox(height: 4),
          Text(
            '${item.date} • ${item.time} • ID: ${item.idValue}',
            style: VertexPalette.subtle,
          ),
          const SizedBox(height: 8),
          Text(item.location, style: VertexPalette.body),
          const SizedBox(height: 6),
          Text('NFC: ${item.tag}', style: VertexPalette.subtle),
        ],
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

class _DoorLogItem {
  const _DoorLogItem({
    required this.title,
    required this.idValue,
    required this.time,
    required this.location,
    required this.tag,
    required this.date,
  });

  final String title;
  final String idValue;
  final String time;
  final String location;
  final String tag;
  final String date;
}

