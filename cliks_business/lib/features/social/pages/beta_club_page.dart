import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BetaClubPage extends StatelessWidget {
  const BetaClubPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 480;
          final horizontalPadding = isCompact ? 16.0 : 32.0;
          final cardPaddingH = isCompact ? 20.0 : 40.0;
          final cardPaddingV = isCompact ? 32.0 : 44.0;

          return SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: 24,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 48).clamp(
                  0.0,
                  double.infinity,
                ),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 540),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0xFFF1F5F9)),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0F172A).withValues(alpha: 0.06),
                          blurRadius: 32,
                          offset: const Offset(0, 12),
                        ),
                        BoxShadow(
                          color: const Color(0xFF0F172A).withValues(alpha: 0.03),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Stack(
                        children: [
                          // Top-left & bottom-right soft mint corner accents
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _CornerWavePainter(),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: cardPaddingH,
                              vertical: cardPaddingV,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: isCompact ? 180 : 220,
                                  height: isCompact ? 130 : 150,
                                  child: CustomPaint(
                                    painter: _RocketLaunchPainter(),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Text(
                                  'Partner Launch Desk (PLD)',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: isCompact ? 22 : 25,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                    color: const Color(0xFF1E293B),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    CustomPaint(
                                      size: const Size(16, 20),
                                      painter: _SunburstPainter(isLeft: true),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEF3C7),
                                        borderRadius: BorderRadius.circular(999),
                                        border: Border.all(
                                          color: const Color(0xFFFDE68A),
                                        ),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            LucideIcons.calendar,
                                            size: 14,
                                            color: Color(0xFFB45309),
                                          ),
                                          SizedBox(width: 6),
                                          Text(
                                            'Coming Soon',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFFB45309),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    CustomPaint(
                                      size: const Size(16, 20),
                                      painter: _SunburstPainter(isLeft: false),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 22),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFECFDF5),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: const Color(0xFFD1FAE5),
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        LucideIcons.sparkles,
                                        size: 16,
                                        color: Color(0xFF15803D),
                                      ),
                                      SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          'Stay tuned! Something exciting is on the way.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF166534),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CornerWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final topLeftPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFD1FAE5),
          Color(0xFFECFDF5),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width * 0.45, size.height * 0.45));

    final topLeftPath = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.36, 0)
      ..quadraticBezierTo(
        size.width * 0.28,
        size.height * 0.24,
        0,
        size.height * 0.34,
      )
      ..close();
    canvas.drawPath(topLeftPath, topLeftPaint);

    final bottomRightPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.bottomRight,
        end: Alignment.topLeft,
        colors: [
          Color(0xFFD1FAE5),
          Color(0xFFECFDF5),
        ],
      ).createShader(
        Rect.fromLTWH(
          size.width * 0.55,
          size.height * 0.55,
          size.width * 0.45,
          size.height * 0.45,
        ),
      );

    final bottomRightPath = Path()
      ..moveTo(size.width, size.height)
      ..lineTo(size.width * 0.62, size.height)
      ..quadraticBezierTo(
        size.width * 0.72,
        size.height * 0.74,
        size.width,
        size.height * 0.64,
      )
      ..close();
    canvas.drawPath(bottomRightPath, bottomRightPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SunburstPainter extends CustomPainter {
  final bool isLeft;

  const _SunburstPainter({required this.isLeft});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFD97706)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    final h = size.height;
    final w = size.width;
    if (isLeft) {
      canvas.drawLine(Offset(2, h * 0.25), Offset(w - 3, h * 0.38), paint);
      canvas.drawLine(Offset(0, h * 0.52), Offset(w - 2, h * 0.52), paint);
      canvas.drawLine(Offset(2, h * 0.78), Offset(w - 3, h * 0.65), paint);
    } else {
      canvas.drawLine(Offset(3, h * 0.38), Offset(w - 2, h * 0.25), paint);
      canvas.drawLine(Offset(2, h * 0.52), Offset(w, h * 0.52), paint);
      canvas.drawLine(Offset(3, h * 0.65), Offset(w - 2, h * 0.78), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SunburstPainter oldDelegate) =>
      oldDelegate.isLeft != isLeft;
}

class _RocketLaunchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final baseY = size.height * 0.84;

    // Subtle mint halo behind rocket
    final haloPaint = Paint()
      ..color = const Color(0xFFECFDF5)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(cx, size.height * 0.44), size.height * 0.34, haloPaint);

    // Exhaust flames
    final outerFlamePaint = Paint()..color = const Color(0xFFF59E0B);
    final innerFlamePaint = Paint()..color = const Color(0xFFFDE047);

    final flameLeft = Path()
      ..moveTo(cx - 10, baseY - 18)
      ..quadraticBezierTo(cx - 12, baseY - 2, cx - 5, baseY + 6)
      ..quadraticBezierTo(cx - 1, baseY - 4, cx - 2, baseY - 18)
      ..close();
    final flameRight = Path()
      ..moveTo(cx + 2, baseY - 18)
      ..quadraticBezierTo(cx + 1, baseY - 4, cx + 5, baseY + 6)
      ..quadraticBezierTo(cx + 12, baseY - 2, cx + 10, baseY - 18)
      ..close();
    final flameCenter = Path()
      ..moveTo(cx - 5, baseY - 18)
      ..quadraticBezierTo(cx, baseY + 12, cx + 5, baseY - 18)
      ..close();

    canvas.drawPath(flameLeft, outerFlamePaint);
    canvas.drawPath(flameRight, outerFlamePaint);
    canvas.drawPath(flameCenter, innerFlamePaint);

    // Rocket fins
    final finPaint = Paint()..color = const Color(0xFF15803D);
    final leftFin = Path()
      ..moveTo(cx - 18, baseY - 44)
      ..quadraticBezierTo(cx - 34, baseY - 30, cx - 30, baseY - 12)
      ..quadraticBezierTo(cx - 21, baseY - 18, cx - 15, baseY - 22)
      ..close();
    final rightFin = Path()
      ..moveTo(cx + 18, baseY - 44)
      ..quadraticBezierTo(cx + 34, baseY - 30, cx + 30, baseY - 12)
      ..quadraticBezierTo(cx + 21, baseY - 18, cx + 15, baseY - 22)
      ..close();
    canvas.drawPath(leftFin, finPaint);
    canvas.drawPath(rightFin, finPaint);

    // Rocket nozzle
    final nozzlePaint = Paint()..color = const Color(0xFF0F172A);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, baseY - 19), width: 22, height: 7),
        const Radius.circular(3),
      ),
      nozzlePaint,
    );

    // Rocket body
    final bodyPath = Path()
      ..moveTo(cx, size.height * 0.08)
      ..quadraticBezierTo(cx + 24, size.height * 0.30, cx + 17, baseY - 20)
      ..lineTo(cx - 17, baseY - 20)
      ..quadraticBezierTo(cx - 24, size.height * 0.30, cx, size.height * 0.08)
      ..close();

    final bodyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFD1FAE5),
          Color(0xFFA7F3D0),
        ],
      ).createShader(Rect.fromLTWH(cx - 24, size.height * 0.08, 48, baseY - 20));
    canvas.drawPath(bodyPath, bodyPaint);

    // Rocket nose cone (clipped to body)
    canvas.save();
    canvas.clipPath(bodyPath);
    final nosePaint = Paint()..color = const Color(0xFF16A34A);
    canvas.drawRect(
      Rect.fromLTWH(cx - 30, size.height * 0.06, 60, size.height * 0.19),
      nosePaint,
    );
    canvas.restore();

    // Window frame & glass
    final windowOuterPaint = Paint()..color = const Color(0xFF15803D);
    final windowInnerPaint = Paint()..color = const Color(0xFF064E3B);
    final windowHighlightPaint = Paint()
      ..color = const Color(0xFF6EE7B7).withValues(alpha: 0.7);
    final windowCenter = Offset(cx, size.height * 0.43);
    canvas.drawCircle(windowCenter, 12.5, windowOuterPaint);
    canvas.drawCircle(windowCenter, 9.0, windowInnerPaint);
    canvas.drawCircle(
      Offset(cx - 3, size.height * 0.43 - 3),
      2.6,
      windowHighlightPaint,
    );

    // Soft clouds at base
    final cloudBackPaint = Paint()..color = const Color(0xFFD1FAE5);
    final cloudFrontPaint = Paint()..color = const Color(0xFFECFDF5);

    canvas.drawCircle(Offset(cx - 56, baseY + 6), 16, cloudBackPaint);
    canvas.drawCircle(Offset(cx - 36, baseY + 1), 21, cloudBackPaint);
    canvas.drawCircle(Offset(cx + 36, baseY + 1), 21, cloudBackPaint);
    canvas.drawCircle(Offset(cx + 56, baseY + 6), 16, cloudBackPaint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(cx - 78, baseY + 4, cx + 78, baseY + 20),
        const Radius.circular(10),
      ),
      cloudBackPaint,
    );

    canvas.drawCircle(Offset(cx - 44, baseY + 8), 14, cloudFrontPaint);
    canvas.drawCircle(Offset(cx - 18, baseY + 5), 18, cloudFrontPaint);
    canvas.drawCircle(Offset(cx + 18, baseY + 5), 18, cloudFrontPaint);
    canvas.drawCircle(Offset(cx + 44, baseY + 8), 14, cloudFrontPaint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(cx - 64, baseY + 8, cx + 64, baseY + 20),
        const Radius.circular(8),
      ),
      cloudFrontPaint,
    );

    // 4-point sparkles & dots
    _drawSparkle(canvas, Offset(cx - 46, size.height * 0.34), 6.5, const Color(0xFF16A34A));
    _drawSparkle(canvas, Offset(cx + 34, size.height * 0.25), 6.0, const Color(0xFFF59E0B));
    _drawSparkle(canvas, Offset(cx + 50, size.height * 0.50), 7.0, const Color(0xFF15803D));
    _drawSparkle(canvas, Offset(cx - 36, size.height * 0.54), 4.5, const Color(0xFFF59E0B));
    canvas.drawCircle(
      Offset(cx - 52, size.height * 0.45),
      2.2,
      Paint()..color = const Color(0xFF16A34A).withValues(alpha: 0.45),
    );
    canvas.drawCircle(
      Offset(cx + 44, size.height * 0.36),
      2.0,
      Paint()..color = const Color(0xFFF59E0B).withValues(alpha: 0.55),
    );
  }

  void _drawSparkle(Canvas canvas, Offset center, double r, Color color) {
    final path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - r)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
