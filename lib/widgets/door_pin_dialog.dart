import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/vertex_palette.dart';

/// Modal 4-digit PIN entry for door access.
class DoorPinDialog extends StatefulWidget {
  const DoorPinDialog({
    super.key,
    required this.doorTitle,
  });

  final String doorTitle;

  /// Returns entered PIN or `null` if cancelled.
  static Future<String?> show(
    BuildContext context, {
    required String doorTitle,
  }) {
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DoorPinDialog(doorTitle: doorTitle),
    );
  }

  @override
  State<DoorPinDialog> createState() => _DoorPinDialogState();
}

class _DoorPinDialogState extends State<DoorPinDialog> {
  final _digits = <String>[];

  void _onDigit(String d) {
    if (_digits.length >= 4) return;
    HapticFeedback.lightImpact();
    setState(() => _digits.add(d));
    if (_digits.length == 4) {
      Future.delayed(const Duration(milliseconds: 120), () {
        if (mounted) {
          Navigator.of(context).pop(_digits.join());
        }
      });
    }
  }

  void _onBackspace() {
    if (_digits.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() => _digits.removeLast());
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              VertexPalette.cardBase.withValues(alpha: 0.98),
              VertexPalette.deepNavy.withValues(alpha: 0.98),
            ],
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.12),
          ),
          boxShadow: [
            BoxShadow(
              color: VertexPalette.primaryBlue.withValues(alpha: 0.25),
              blurRadius: 32,
              offset: const Offset(0, 16),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'DOOR ACCESS PIN'.toUpperCase(),
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: VertexPalette.primaryBlue,
                letterSpacing: 1.6,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              widget.doorTitle,
              textAlign: TextAlign.center,
              style: VertexPalette.h2,
            ),
            const SizedBox(height: 6),
            Text(
              'Enter your 4-digit security PIN',
              textAlign: TextAlign.center,
              style: VertexPalette.subtle.copyWith(
                color: VertexPalette.textSecondary,
              ),
            ),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(4, (i) {
                final filled = i < _digits.length;
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled
                        ? VertexPalette.primaryBlue
                        : Colors.white.withValues(alpha: 0.12),
                    boxShadow: filled
                        ? [
                            BoxShadow(
                              color: VertexPalette.primaryBlue
                                  .withValues(alpha: 0.55),
                              blurRadius: 12,
                            ),
                          ]
                        : null,
                  ),
                );
              }),
            ),
            const SizedBox(height: 22),
            _Keypad(
              onDigit: _onDigit,
              onBackspace: _onBackspace,
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'Cancel',
                style: VertexPalette.subtle.copyWith(
                  color: VertexPalette.textFaint,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({
    required this.onDigit,
    required this.onBackspace,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    const keys = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['', '0', '⌫'],
    ];

    return Column(
      children: keys.map((row) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: row.map((key) {
              if (key.isEmpty) {
                return const Expanded(child: SizedBox());
              }
              final isBack = key == '⌫';
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () =>
                          isBack ? onBackspace() : onDigit(key),
                      borderRadius: BorderRadius.circular(16),
                      child: Ink(
                        height: 52,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: Colors.white.withValues(alpha: 0.06),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Center(
                          child: Text(
                            key,
                            style: TextStyle(
                              fontSize: isBack ? 20 : 22,
                              fontWeight: FontWeight.w700,
                              color: VertexPalette.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }
}
