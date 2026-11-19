import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';

class TapTrackBrandMark extends StatelessWidget {
  const TapTrackBrandMark({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _BrandMarkPainter(context.tt.accentLight),
  );
}

class _BrandMarkPainter extends CustomPainter {
  const _BrandMarkPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 36);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(3, 11, 23, 16),
        const Radius.circular(4),
      ),
      stroke,
    );
    canvas.drawLine(const Offset(8, 21), const Offset(13, 21), stroke);
    final wave = Path()
      ..moveTo(25, 5)
      ..quadraticBezierTo(29, 6, 30, 10)
      ..moveTo(27, 1.5)
      ..quadraticBezierTo(33, 3, 34, 9);
    canvas.drawPath(wave, stroke);
  }

  @override
  bool shouldRepaint(_BrandMarkPainter oldDelegate) =>
      color != oldDelegate.color;
}
