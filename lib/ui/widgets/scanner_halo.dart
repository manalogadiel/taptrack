import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';

enum ScannerGlowState {
  waiting(TapTrackColors.nfcBlue),
  scanned(Color(0xFF22C55E)),
  late(Color(0xFFF59E0B)),
  error(Color(0xFFEF4444));

  const ScannerGlowState(this.color);
  final Color color;

  Color resolve(TapTrackColors tt) => switch (this) {
    ScannerGlowState.waiting => tt.nfc,
    ScannerGlowState.scanned => tt.present,
    ScannerGlowState.late => tt.late,
    ScannerGlowState.error => tt.absent,
  };
}

class ScannerHalo extends StatefulWidget {
  const ScannerHalo({
    super.key,
    required this.state,
    required this.cornerRadius,
    required this.child,
  });

  final ScannerGlowState state;
  final double cornerRadius;
  final Widget child;

  @override
  State<ScannerHalo> createState() => _ScannerHaloState();
}

class _ScannerHaloState extends State<ScannerHalo>
    with SingleTickerProviderStateMixin {
  static const _margin = 48.0;
  late final _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _wave.stop();
    } else if (!_wave.isAnimating) {
      _wave.repeat();
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = widget.state.resolve(context.tt);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (!reduced)
          Positioned(
            left: -_margin,
            top: -_margin,
            right: -_margin,
            bottom: -_margin,
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _ExpandingGlow(color, widget.cornerRadius, _wave),
                ),
              ),
            ),
          ),
        AnimatedContainer(
          duration: reduced ? Duration.zero : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.cornerRadius),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: isDark ? .42 : .28),
                blurRadius: 46,
                spreadRadius: 6,
              ),
            ],
          ),
          child: widget.child,
        ),
      ],
    );
  }
}

/// Two soft wave fronts leave the center in succession. The card's own
/// shadow supplies the steady halo between waves and in reduced motion.
class _ExpandingGlow extends CustomPainter {
  _ExpandingGlow(this.color, this.cornerRadius, this.wave)
    : super(repaint: wave);

  final Color color;
  final double cornerRadius;
  final Animation<double> wave;

  @override
  void paint(Canvas canvas, Size size) {
    const margin = _ScannerHaloState._margin;
    final card = Rect.fromLTWH(
      margin,
      margin,
      size.width - 2 * margin,
      size.height - 2 * margin,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);

    for (final delay in [0.0, .46]) {
      final phase = (wave.value + delay) % 1;
      final extent = -25 + phase * 57;
      final strength = math.sin(math.pi * phase);
      paint.color = color.withValues(alpha: .53 * strength * strength);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          card.inflate(extent),
          Radius.circular(math.max(5, cornerRadius + extent)),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ExpandingGlow oldDelegate) =>
      oldDelegate.color != color || oldDelegate.cornerRadius != cornerRadius;
}
