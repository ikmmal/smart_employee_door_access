import 'package:flutter/material.dart';

import '../core/theme/vertex_palette.dart';
import '../widgets/premium/vertex_backdrop.dart';

class SuccessResultScreen extends StatelessWidget {
  const SuccessResultScreen({
    super.key,
    required this.doorName,
    required this.userName,
    required this.time,
    this.showDoorDetail = true,
    this.timeDetailLabel = 'Time',
  });

  final String doorName;
  final String userName;
  final DateTime time;

  /// When `false`, the door row is hidden (attendance / clock flows).
  final bool showDoorDetail;

  /// e.g. `Time`, `Clock In`, `Clock Out`.
  final String timeDetailLabel;

  @override
  Widget build(BuildContext context) {
    final isAttendanceUi = !showDoorDetail;

    return Scaffold(
      backgroundColor: VertexPalette.darkNavy,
      body: Stack(
        children: [
          const VertexBackdrop(),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(22, 26, 22, 24),
                          decoration: VertexPalette.glassCard(
                            radius: 28,
                            glowColor: VertexPalette.success,
                          ),
                          child: Column(
                            children: [
                              if (isAttendanceUi)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 14),
                                  child: Align(
                                    alignment: Alignment.center,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: VertexPalette.success.withValues(
                                            alpha: 0.45,
                                          ),
                                        ),
                                        color: VertexPalette.success
                                            .withValues(alpha: 0.10),
                                      ),
                                      child: Text(
                                        'ATTENDANCE',
                                        style: VertexPalette.eyebrow.copyWith(
                                          color: VertexPalette.success,
                                          letterSpacing: 1.55,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              Stack(
                                alignment: Alignment.center,
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    width: 124,
                                    height: 124,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: RadialGradient(
                                        colors: [
                                          VertexPalette.success.withValues(
                                            alpha: 0.28,
                                          ),
                                          VertexPalette.success.withValues(
                                            alpha: 0.0,
                                          ),
                                        ],
                                        stops: const [0.35, 1.0],
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 88,
                                    height: 88,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: VertexPalette.success
                                          .withValues(alpha: 0.14),
                                      border: Border.all(
                                        width: 1.5,
                                        color: VertexPalette.success
                                            .withValues(alpha: 0.6),
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: VertexPalette.success
                                              .withValues(alpha: 0.45),
                                          blurRadius: 28,
                                          spreadRadius: 0,
                                          offset: const Offset(0, 10),
                                        ),
                                      ],
                                    ),
                                    child: const Icon(
                                      Icons.verified_rounded,
                                      size: 46,
                                      color: VertexPalette.success,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 22),
                              Text(
                                isAttendanceUi ? 'Attendance saved' : 'Access Granted',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                  height: 1.12,
                                  color: Colors.white,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const SizedBox(height: 20),
                              if (showDoorDetail) _detailRow('Door', doorName),
                              _detailRow('User', userName),
                              _detailRow(timeDetailLabel, _formatTime(time)),
                              const SizedBox(height: 18),
                              Text(
                                isAttendanceUi
                                    ? 'Attendance recorded successfully'
                                    : 'Authorized entry logged',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: VertexPalette.success
                                      .withValues(alpha: 0.95),
                                  fontSize: 13,
                                  height: 1.35,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 36),
                        _GradientPopButton(onPressed: () => Navigator.of(context).pop()),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: Colors.white.withValues(alpha: 0.05),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 100,
                child: Text(
                  label,
                  style: TextStyle(
                    color:
                        VertexPalette.textSecondary.withValues(alpha: 0.95),
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    letterSpacing: 0.15,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime dateTime) {
    final hour = dateTime.hour > 12
        ? dateTime.hour - 12
        : (dateTime.hour == 0 ? 12 : dateTime.hour);
    final minute = dateTime.minute.toString().padLeft(2, '0');
    final period = dateTime.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }
}

class _GradientPopButton extends StatelessWidget {
  const _GradientPopButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      elevation: 0,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            colors: [
              VertexPalette.primaryBlue,
              VertexPalette.secondaryViolet.withValues(alpha: 0.88),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: VertexPalette.primaryBlue.withValues(alpha: 0.42),
              blurRadius: 22,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: double.infinity,
            height: 54,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(Icons.arrow_back_ios_new_rounded, size: 16, color: Colors.white),
                  SizedBox(width: 8),
                  Text(
                    'Back to Home',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.35,
                      color: Colors.white,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
