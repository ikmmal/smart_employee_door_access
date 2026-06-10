import 'package:flutter/material.dart';

import '../core/theme/vertex_palette.dart';

/// The canonical premium animated NFC "tap" button used on the home screen.
///
/// Features:
///   * Breathing scale pulse (2.2 s loop) — always feels "alive".
///   * Three continuous expanding neon wave rings (staggered phases).
///   * Tap-down scale feedback + tap-up expanding ripple.
///   * 3D glossy core with the Vertex brand gradient (blue -> violet -> magenta).
///   * Layered deep glow shadows for the "wow" feel.
///   * Built-in processing (spinner) state.
class AnimatedNfcButton extends StatefulWidget {
  final double size;
  final bool isProcessing;
  final VoidCallback? onTap;
  final String label;
  final IconData icon;

  const AnimatedNfcButton({
    super.key,
    this.size = 200,
    this.isProcessing = false,
    this.onTap,
    this.label = 'TAP',
    this.icon = Icons.nfc_rounded,
  });

  @override
  State<AnimatedNfcButton> createState() => _AnimatedNfcButtonState();
}

class _AnimatedNfcButtonState extends State<AnimatedNfcButton>
    with TickerProviderStateMixin {
  late final AnimationController _breath;
  late final AnimationController _waves;
  late final AnimationController _ripple;
  late final AnimationController _press;

  @override
  void initState() {
    super.initState();
    _breath = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    _waves = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
    _ripple = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _press = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 160),
      lowerBound: 0.0,
      upperBound: 1.0,
    );
  }

  @override
  void dispose() {
    _breath.dispose();
    _waves.dispose();
    _ripple.dispose();
    _press.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails _) {
    if (widget.isProcessing) return;
    _press.forward();
  }

  void _handleTapUp(TapUpDetails _) {
    _press.reverse();
    if (widget.isProcessing) return;
    _ripple.forward(from: 0);
  }

  void _handleTapCancel() => _press.reverse();

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final canvasSize = size + 160;

    return GestureDetector(
      onTap: widget.isProcessing ? null : widget.onTap,
      onTapDown: _handleTapDown,
      onTapUp: _handleTapUp,
      onTapCancel: _handleTapCancel,
      behavior: HitTestBehavior.opaque,
      child: AnimatedBuilder(
        animation: Listenable.merge([_breath, _waves, _ripple, _press]),
        builder: (context, _) {
          final breath = 0.96 + _breath.value * 0.08;
          final press = 1 - _press.value * 0.06;
          final mainScale = breath * press;

          return SizedBox(
            width: canvasSize,
            height: canvasSize,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (!widget.isProcessing) ...[
                  _wave(
                    size,
                    (_waves.value) % 1,
                    0.50,
                    VertexPalette.primaryBlue,
                  ),
                  _wave(
                    size,
                    (_waves.value + 0.33) % 1,
                    0.36,
                    VertexPalette.secondaryViolet,
                  ),
                  _wave(
                    size,
                    (_waves.value + 0.66) % 1,
                    0.24,
                    VertexPalette.accentMagenta,
                  ),
                ],
                if (_ripple.isAnimating) _tapRipple(size, _ripple.value),
                Transform.scale(scale: mainScale, child: _core(size)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _wave(double baseSize, double t, double opacity, Color color) {
    final s = baseSize + t * 140;
    final fade = (1 - t).clamp(0.0, 1.0);
    return Container(
      width: s,
      height: s,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: color.withValues(alpha: opacity * fade),
          width: 2,
        ),
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: opacity * 0.18 * fade),
            Colors.transparent,
          ],
        ),
      ),
    );
  }

  Widget _tapRipple(double baseSize, double t) {
    final s = baseSize + t * 200;
    final fade = (1 - t).clamp(0.0, 1.0);
    return Container(
      width: s,
      height: s,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.55 * fade),
          width: 3,
        ),
        gradient: RadialGradient(
          colors: [
            VertexPalette.primaryBlue.withValues(alpha: 0.32 * fade),
            Colors.transparent,
          ],
        ),
      ),
    );
  }

  Widget _core(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: widget.isProcessing
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF334155), Color(0xFF0F172A)],
              )
            : VertexPalette.brandGradient,
        boxShadow: [
          BoxShadow(
            color: VertexPalette.primaryBlue.withValues(alpha: 0.70),
            blurRadius: 70,
            spreadRadius: 6,
            offset: const Offset(0, 24),
          ),
          BoxShadow(
            color: VertexPalette.secondaryViolet.withValues(alpha: 0.55),
            blurRadius: 90,
            offset: const Offset(0, 36),
          ),
          BoxShadow(
            color: VertexPalette.accentMagenta.withValues(alpha: 0.40),
            blurRadius: 100,
            offset: const Offset(0, 46),
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.12),
            blurRadius: 6,
            offset: const Offset(-2, -6),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Top-left radial highlight (3D glossy feel)
          Positioned(
            top: size * 0.08,
            left: size * 0.08,
            child: Container(
              width: size * 0.62,
              height: size * 0.62,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Colors.white.withValues(alpha: 0.40),
                    Colors.white.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          // Inner neon ring
          Container(
            width: size * 0.82,
            height: size * 0.82,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.22),
                width: 1.2,
              ),
            ),
          ),
          Container(
            width: size * 0.66,
            height: size * 0.66,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.14),
                width: 1,
              ),
            ),
          ),
          if (widget.isProcessing)
            SizedBox(
              width: size * 0.28,
              height: size * 0.28,
              child: const CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                strokeWidth: 3.5,
              ),
            )
          else
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  widget.icon,
                  size: size *
                      (widget.label.toLowerCase().contains('clock') ? 0.30 : 0.34),
                  color: Colors.white,
                  shadows: const [
                    Shadow(
                      color: Color(0x80000000),
                      blurRadius: 14,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                SizedBox(height: size * 0.04),
                Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: size *
                        (widget.label.contains(' ') ? 0.072 : 0.085),
                    fontWeight: FontWeight.w900,
                    letterSpacing: widget.label.contains(' ') ? 1.0 : 4,
                    shadows: const [
                      Shadow(
                        color: Color(0x66000000),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
