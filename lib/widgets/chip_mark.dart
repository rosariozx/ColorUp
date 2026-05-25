import 'dart:math' as math;
import 'package:flutter/material.dart';

/// The ColorUp brand mark: an edge-spotted poker chip with an open-ring "C".
/// Colors are passed in so it works on light, dark, and the app-icon bg.
class ChipMark extends StatelessWidget {
  final double size;
  final Color rimColor;
  final Color rimAltColor;
  final Color faceColor;
  final Color cutColor;

  const ChipMark({
    super.key,
    this.size = 56,
    required this.rimColor,
    required this.rimAltColor,
    required this.faceColor,
    required this.cutColor,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ChipMarkPainter(
          rimColor: rimColor,
          rimAltColor: rimAltColor,
          faceColor: faceColor,
          cutColor: cutColor,
        ),
      ),
    );
  }
}

class _ChipMarkPainter extends CustomPainter {
  final Color rimColor;
  final Color rimAltColor;
  final Color faceColor;
  final Color cutColor;

  _ChipMarkPainter({
    required this.rimColor,
    required this.rimAltColor,
    required this.faceColor,
    required this.cutColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double r = size.width / 2;
    final Rect outer = Rect.fromCircle(center: center, radius: r);

    // Rim: 16 alternating wedges drawn as full pie slices.
    const int wedges = 16;
    final double sweep = (2 * math.pi) / wedges;
    for (int i = 0; i < wedges; i++) {
      final double start = -math.pi / 2 + i * sweep;
      final Paint p = Paint()..color = i.isEven ? rimColor : rimAltColor;
      canvas.drawArc(outer, start, sweep, true, p);
    }

    // Face circle covers the inner part of the wedges, leaving a spotted ring.
    final double faceR = r * 0.62;
    canvas.drawCircle(center, faceR, Paint()..color = faceColor);

    // Open-ring "C": a thick stroked arc in the cut/background color with a
    // 60-degree gap on the right, sitting on the face.
    final double cR = faceR * 0.74;
    final double gap = math.pi / 3; // 60 degrees
    final Paint cPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = faceR * 0.32
      ..color = cutColor;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: cR),
      -math.pi / 2 + gap / 2,
      2 * math.pi - gap,
      false,
      cPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ChipMarkPainter old) {
    return old.rimColor != rimColor ||
        old.rimAltColor != rimAltColor ||
        old.faceColor != faceColor ||
        old.cutColor != cutColor;
  }
}
