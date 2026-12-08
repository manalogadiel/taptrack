import 'package:flutter/material.dart';

/// Clean flat TapTrack brand emblem matching the borderless app design system.
class TapTrackBrandMark extends StatelessWidget {
  const TapTrackBrandMark({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.28;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFF864A), Color(0xFFFF490F)],
        ),
      ),
      child: CustomPaint(painter: _TapTrackEmblemPainter()),
    );
  }
}

class _TapTrackEmblemPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Centered ID card outline
    final cardRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.5),
        width: w * 0.58,
        height: h * 0.50,
      ),
      Radius.circular(w * 0.12),
    );
    canvas.drawRRect(
      cardRect,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.062,
    );

    // Contactless origin dot + waves inside card
    final origin = Offset(w * 0.38, h * 0.50);
    canvas.drawCircle(origin, w * 0.048, Paint()..color = Colors.white);

    final wavePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.062
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCenter(center: origin, width: w * 0.24, height: h * 0.24),
      -0.75,
      1.50,
      false,
      wavePaint,
    );
    canvas.drawArc(
      Rect.fromCenter(center: origin, width: w * 0.42, height: h * 0.42),
      -0.70,
      1.40,
      false,
      wavePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
