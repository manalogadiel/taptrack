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
        size: const Size.square(64),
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

  static const _approach = Interval(.10, .48, curve: Curves.easeInOutCubic);
  static const _withdraw = Interval(.68, .96, curve: Curves.easeInOutCubic);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final fill = Paint()..color = surface;
    canvas.drawCircle(center, size.shortestSide / 2, fill);
    final outline = Paint()
      ..color = detail.withValues(alpha: .65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    final phone = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: center + const Offset(6, -1),
        width: 19,
        height: 33,
      ),
      const Radius.circular(4),
    );
    canvas.drawRRect(phone, outline);

    final phase = progress.value;
    final position = _approach.transform(phase) - _withdraw.transform(phase);
    final card = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: center + Offset(lerpDouble(-15, 1, position)!, 5),
        width: 21,
        height: 14,
      ),
      const Radius.circular(3),
    );
    canvas.drawRRect(card, fill);
    canvas.drawRRect(card, outline..color = detail);
  }

  @override
  bool shouldRepaint(covariant _TapDiagram oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.surface != surface ||
      oldDelegate.detail != detail;
}
