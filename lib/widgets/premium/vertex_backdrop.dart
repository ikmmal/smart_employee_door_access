import 'package:flutter/material.dart';

import '../../core/theme/vertex_palette.dart';

/// Shared dark premium backdrop for every post-login screen.
///
/// Renders a soft radial vignette, three blurred neon light blobs and a
/// subtle technical grid. Keeps the whole app feeling like one product.
class VertexBackdrop extends StatelessWidget {
  const VertexBackdrop({super.key, this.includeGrid = true});

  final bool includeGrid;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(
          children: [
            Container(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.5),
                  radius: 1.3,
                  colors: [Color(0xFF101A3A), VertexPalette.deepNavy],
                ),
              ),
            ),
            Positioned(
              top: -160,
              right: -110,
              child: _blob(
                360,
                VertexPalette.accentMagenta.withValues(alpha: 0.24),
              ),
            ),
            Positioned(
              top: -90,
              left: -130,
              child: _blob(
                340,
                VertexPalette.primaryBlue.withValues(alpha: 0.22),
              ),
            ),
            Positioned(
              bottom: -200,
              left: -70,
              child: _blob(
                420,
                VertexPalette.secondaryViolet.withValues(alpha: 0.22),
              ),
            ),
            if (includeGrid)
              Positioned.fill(
                child: CustomPaint(
                  painter: _VertexGridPainter(
                    color: Colors.white.withValues(alpha: 0.022),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _blob(double size, Color color) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(colors: [color, Colors.transparent]),
    ),
  );
}

class _VertexGridPainter extends CustomPainter {
  _VertexGridPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 0.6;

    const step = 36.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _VertexGridPainter oldDelegate) =>
      oldDelegate.color != color;
}
