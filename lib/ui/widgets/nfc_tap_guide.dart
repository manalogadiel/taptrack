import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';

class NfcTapGuide extends StatefulWidget {
  const NfcTapGuide({super.key});

  @override
  State<NfcTapGuide> createState() => _NfcTapGuideState();
}

class _NfcTapGuideState extends State<NfcTapGuide>
    with SingleTickerProviderStateMixin {
  late final _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2500),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _loop
        ..stop()
        ..value = .56;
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
        size: const Size.square(96),
        painter: _TapDiagram(
          progress: _loop,
          surface: context.tt.surfaceElevated,
          detail: context.tt.textSecondary,
        ),
      ),
    ),
  );
}

class _TapDiagram extends CustomPainter {
  _TapDiagram({
    required this.progress,
    required this.surface,
    required this.detail,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final Color surface;
  final Color detail;

  static const _blue = TapTrackColors.nfcBlue;
  static const _approach = Interval(.10, .48, curve: Curves.easeInOutCubic);
  static const _withdraw = Interval(.68, .96, curve: Curves.easeInOutCubic);
  static const _signal = Interval(.46, .72);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 1;
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = Color.alphaBlend(_blue.withValues(alpha: .09), surface),
    );
    final outline = Paint()
      ..color = _blue.withValues(alpha: .75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(center, radius, outline);

    final phone = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: center + const Offset(11, 0),
        width: 32,
        height: 55,
      ),
      const Radius.circular(7),
    );
    canvas.drawRRect(phone, Paint()..color = surface);
    canvas.drawRRect(phone, outline..color = detail);
    canvas.drawCircle(
      center + const Offset(19, -19),
      2.5,
      Paint()..color = detail,
    );

    final phase = progress.value;
    if (phase > .46 && phase < .72) {
      final wave = _signal.transform(phase);
      canvas.drawCircle(
        center + const Offset(8, -7),
        lerpDouble(4, 21, wave)!,
        outline..color = _blue.withValues(alpha: .9 * (1 - wave)),
      );
    }

    final position = _approach.transform(phase) - _withdraw.transform(phase);
    canvas.save();
    canvas.translate(
      center.dx + lerpDouble(-22, 3, position)!,
      center.dy + lerpDouble(15, 5, position)!,
    );
    canvas.rotate(lerpDouble(-.35, -.08, position)!);
    final card = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-17, -11, 34, 22),
      const Radius.circular(4),
    );
    canvas.drawRRect(card, Paint()..color = _blue);
    final cardInk = Paint()
      ..color = const Color(0xFF102349)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(const Offset(-8, -1), 3, cardInk);
    canvas.drawLine(const Offset(-1, -3), const Offset(9, -3), cardInk);
    canvas.drawLine(const Offset(-1, 3), const Offset(6, 3), cardInk);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TapDiagram oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.surface != surface ||
      oldDelegate.detail != detail;
}
