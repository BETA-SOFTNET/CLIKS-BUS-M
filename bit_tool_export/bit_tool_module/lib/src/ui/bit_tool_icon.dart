import 'package:flutter/material.dart';

/// Custom Bit Tool vector icon widget (3-column dot/bar glyph).
class BitToolIconWidget extends StatelessWidget {
  final double size;
  final Color color;

  const BitToolIconWidget({
    super.key,
    this.size = 20,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: BitToolIconPainter(color: color),
      ),
    );
  }
}

/// CustomPainter for the Bit Tool icon.
class BitToolIconPainter extends CustomPainter {
  final Color color;
  const BitToolIconPainter({this.color = Colors.white});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final w = size.width;
    final h = size.height;

    final radius = w * 0.095;
    final col1X = w * 0.22;
    final col2X = w * 0.50;
    final col3X = w * 0.78;

    // Col 1 (left): Dot top, Bar bottom
    canvas.drawCircle(Offset(col1X, h * 0.18), radius, paint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(col1X - radius, h * 0.38, col1X + radius, h * 0.82),
        Radius.circular(radius),
      ),
      paint,
    );

    // Col 2 (center): Center vertical bar
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(col2X - radius, h * 0.18, col2X + radius, h * 0.82),
        Radius.circular(radius),
      ),
      paint,
    );

    // Col 3 (right): Bar top, Dot bottom
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(col3X - radius, h * 0.18, col3X + radius, h * 0.62),
        Radius.circular(radius),
      ),
      paint,
    );
    canvas.drawCircle(Offset(col3X, h * 0.82), radius, paint);
  }

  @override
  bool shouldRepaint(covariant BitToolIconPainter oldDelegate) =>
      oldDelegate.color != color;
}
