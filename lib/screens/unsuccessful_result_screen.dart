import 'package:flutter/material.dart';

import '../core/theme/vertex_palette.dart';
import '../widgets/premium/vertex_backdrop.dart';

class UnsuccessfulResultScreen extends StatelessWidget {
  const UnsuccessfulResultScreen({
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
  final bool showDoorDetail;
  final String timeDetailLabel;

  @override
  Widget build(BuildContext context) {
    final subtitle = showDoorDetail
        ? 'You are not authorized to access this door'
        : 'We could not complete attendance. Try again.';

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
                            glowColor: VertexPalette.danger,
                          ),
                          child: Column(
                            children: [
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
                                          VertexPalette.danger.withValues(
                                            alpha: 0.28,
                                          ),
                                          VertexPalette.danger.withValues(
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
                                      color: VertexPalette.danger
                                          .withValues(alpha: 0.14),
                                      border: Border.all(
                                        width: 1.5,
                                        color: VertexPalette.danger
                                            .withValues(alpha: 0.6),
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: VertexPalette.danger
                                              .withValues(alpha: 0.42),
                                          blurRadius: 28,
                                          offset: const Offset(0, 10),
                                        ),
                                      ],
                                    ),
                                    child: const Icon(
                                      Icons.cancel_outlined,
                                      size: 46,
                                      color: VertexPalette.danger,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 22),
                              const Text(
                                'Access Denied',
                                textAlign: TextAlign.center,
                                style: TextStyle(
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
                                subtitle,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: VertexPalette.danger
                                      .withValues(alpha: 0.92),
                                  fontSize: 13,
                                  height: 1.35,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 36),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            color: VertexPalette.primaryBlue.withValues(alpha: 0.18),
                            border: Border.all(
                              color:
                                  VertexPalette.primaryBlue.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => Navigator.of(context).pop(),
                              child: const SizedBox(
                                width: double.infinity,
                                height: 54,
                                child: Center(
                                  child: Text(
                                    'Back to Home',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.35,
                                      color: Colors.white,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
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
