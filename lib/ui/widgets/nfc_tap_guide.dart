import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';

/// Calm "hold your ID to the phone" loop: the card glides in, one soft
/// contactless wave answers on contact, then it glides away and rests.
/// Reduced motion shows the contact frame, still.
class NfcTapGuide extends StatefulWidget {
  const NfcTapGuide({super.key, this.size = 112});

  final double size;

  @override
  State<NfcTapGuide> createState() => _NfcTapGuideState();
}

class _NfcTapGuideState extends State<NfcTapGuide>
    with SingleTickerProviderStateMixin {
  late final _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _loop
        ..stop()
        ..value = .46;
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _TapPainter(
          progress: _loop,
          line: context.tt.textSecondary,
          surface: context.tt.canvas,
          accent: TapTrackColors.nfcBlue,
        ),
      ),
    ),
  );
}

class _TapPainter extends CustomPainter {
  _TapPainter({
    required this.progress,
    required this.line,
    required this.surface,
    required this.accent,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final Color line;
  final Color surface;
  final Color accent;

  // Expo-out arrival, symmetric departure: settles softly, leaves cleanly.
  static const _arrive = Interval(0, .32, curve: Cubic(.16, 1, .3, 1));
  static const _leave = Interval(.62, .84, curve: Cubic(.65, 0, .35, 1));
  static const _wave = Interval(.30, .66, curve: Cubic(.22, 1, .36, 1));

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.shortestSide / 100;
    final t = progress.value;
    final reach = _arrive.transform(t) - _leave.transform(t);
    final contact = t > .28 && t < .66;

    // Phone, upright, slightly right of centre.
    final phone = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(58 * u, 50 * u), width: 38 * u, height: 70 * u),
      Radius.circular(9 * u),
    );
    final antenna = Offset(58 * u, 36 * u);

    // Contactless wave from the antenna: two arcs, opening and fading once.
    final w = t < .30 || t > .66 ? 0.0 : _wave.transform(t);
    if (w > 0) {
      for (final (i, delay) in [(0, 0.0), (1, .18)]) {
        final p = ((w - delay) / (1 - delay)).clamp(0.0, 1.0);
        if (p == 0) continue;
        final r = (14 + 22 * p + i * 6) * u;
        canvas.drawArc(
          Rect.fromCircle(center: antenna, radius: r),
          -math.pi / 2 - .62,
          1.24,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 2.2 * u
            ..color = accent.withValues(alpha: .55 * (1 - p)),
        );
      }
    }

    canvas.drawRRect(phone, Paint()..color = surface);
    canvas.drawRRect(
      phone,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * u
        ..color = Color.lerp(line, accent, contact ? .7 : 0)!,
    );
    // Speaker slot reads as "top of the phone" at a glance.
    canvas.drawLine(
      Offset(53 * u, 20 * u),
      Offset(63 * u, 20 * u),
      Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2 * u
        ..color = line.withValues(alpha: .6),
    );

    // ID card: travels from the lower left onto the antenna, turning flat.
    final center = Offset(
      lerpDouble(26, 50, reach)! * u,
      lerpDouble(72, 40, reach)! * u,
    );
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(lerpDouble(-.42, -.12, reach)!);
    final card = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: 40 * u, height: 26 * u),
      Radius.circular(4.5 * u),
    );
    canvas.drawRRect(
      card.shift(Offset(0, 2 * u)),
      Paint()
        ..color = Colors.black.withValues(alpha: .12 * reach)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3 * u),
    );
    canvas.drawRRect(card, Paint()..color = accent);
    // Chip and two text lines keep it unmistakably an ID card.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-15 * u, -6 * u, 8 * u, 7 * u),
        Radius.circular(1.6 * u),
      ),
      Paint()..color = Colors.white.withValues(alpha: .85),
    );
    final text = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2 * u
      ..color = Colors.white.withValues(alpha: .7);
    canvas.drawLine(Offset(-15 * u, 6 * u), Offset(8 * u, 6 * u), text);
    canvas.drawLine(Offset(-15 * u, 10.5 * u), Offset(1 * u, 10.5 * u), text);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TapPainter old) =>
      old.progress != progress ||
      old.line != line ||
      old.surface != surface ||
      old.accent != accent;
}
