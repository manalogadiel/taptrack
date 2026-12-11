import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Crisp vector TapTrack brand mark: two stacked rounded ID cards with twin
/// NFC wave cutouts inside the front card. Uses true transparent cutouts so it
/// stays razor-sharp on any surface or theme.
class TapTrackLogo extends StatelessWidget {
  const TapTrackLogo({super.key, this.size = 24, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? Theme.of(context).colorScheme.primary;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _TapTrackLogoPainter(resolved)),
    );
  }
}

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
      alignment: Alignment.center,
      child: TapTrackLogo(size: size * 0.88, color: Colors.white),
    );
  }
}

class _TapTrackLogoPainter extends CustomPainter {
  const _TapTrackLogoPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final dx = (size.width - s) / 2;
    final dy = (size.height - s) / 2;
    final bounds = Offset.zero & size;

    canvas.saveLayer(bounds, Paint());
    canvas.translate(dx, dy);

    final fillPaint = Paint()
      ..color = color
      ..isAntiAlias = true;

    // Front card (upper-right)
    final frontRect = RRect.fromLTRBR(
      s * 0.34,
      s * 0.14,
      s * 0.85,
      s * 0.72,
      Radius.circular(s * 0.115),
    );

    // Back card (lower-left) with a clean uniform cutout gap around front card
    final backRect = RRect.fromLTRBR(
      s * 0.15,
      s * 0.30,
      s * 0.66,
      s * 0.88,
      Radius.circular(s * 0.115),
    );
    final gap = s * 0.044;
    final frontCutout = RRect.fromLTRBR(
      frontRect.left - gap,
      frontRect.top - gap,
      frontRect.right + gap,
      frontRect.bottom + gap,
      Radius.circular(s * 0.115 + gap),
    );

    final backPath = Path.combine(
      PathOperation.difference,
      Path()..addRRect(backRect),
      Path()..addRRect(frontCutout),
    );

    canvas.drawPath(backPath, fillPaint);
    canvas.drawRRect(frontRect, fillPaint);

    // Twin rounded-cap NFC wave cutouts inside the front card
    final wavePaint = Paint()
      ..blendMode = BlendMode.clear
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.056
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    final waveOrigin = Offset(s * 0.415, s * 0.43);

    final innerRadius = s * 0.132;
    canvas.drawArc(
      Rect.fromCircle(center: waveOrigin, radius: innerRadius),
      -42 * math.pi / 180,
      84 * math.pi / 180,
      false,
      wavePaint,
    );

    final outerRadius = s * 0.272;
    canvas.drawArc(
      Rect.fromCircle(center: waveOrigin, radius: outerRadius),
      -44 * math.pi / 180,
      88 * math.pi / 180,
      false,
      wavePaint,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(_TapTrackLogoPainter oldDelegate) =>
      oldDelegate.color != color;
}
