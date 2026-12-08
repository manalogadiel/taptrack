import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';

/// Smooth S-curve notched folder silhouette inspired by modern sculpted
/// folder-tab cards: rounded top-left tab transitioning smoothly into a
/// lower top-right shoulder and generous rounded corners.
class SculptedFolderClipper extends CustomClipper<Path> {
  const SculptedFolderClipper({
    this.tabWidthRatio = 0.48,
    this.tabDrop = 16.0,
    this.cornerRadius = 24.0,
  });

  final double tabWidthRatio;
  final double tabDrop;
  final double cornerRadius;

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    final r = cornerRadius.clamp(12.0, math.min(w, h) / 3);
    final drop = tabDrop.clamp(8.0, h * 0.25);
    final tabEnd = (w * tabWidthRatio).clamp(r + 24, w - r - 28);
    final slopeWidth = (drop * 1.45).clamp(18.0, w - tabEnd - r);

    final path = Path()
      ..moveTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(tabEnd - 8, 0)
      ..cubicTo(
        tabEnd + slopeWidth * 0.25,
        0,
        tabEnd + slopeWidth * 0.35,
        drop,
        tabEnd + slopeWidth,
        drop,
      )
      ..lineTo(w - r, drop)
      ..quadraticBezierTo(w, drop, w, drop + r)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(SculptedFolderClipper oldClipper) =>
      oldClipper.tabWidthRatio != tabWidthRatio ||
      oldClipper.tabDrop != tabDrop ||
      oldClipper.cornerRadius != cornerRadius;
}

/// Clean, borderless solid-tonal stationery surface with a gentle vertical
/// depth shift—zero blurry radial fog and zero harsh 1px outlines.
class TonalCardSurface extends StatelessWidget {
  const TonalCardSurface({
    super.key,
    required this.topColor,
    required this.bottomColor,
    required this.child,
    this.borderRadius,
  });

  final Color topColor;
  final Color bottomColor;
  final Widget child;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [topColor, bottomColor],
        ),
      ),
      child: child,
    );
  }
}

/// Backwards-compatible wrapper that now renders a calm tonal gradient.
class CornerBloomSurface extends StatelessWidget {
  const CornerBloomSurface({
    super.key,
    required this.glow,
    required this.mutedBase,
    required this.child,
    this.bloomCenter = const Alignment(-0.88, -0.88),
    this.bloomRadius = 1.25,
    this.intensity = 1.0,
    this.borderRadius,
  });

  final Color glow;
  final Color mutedBase;
  final Widget child;
  final Alignment bloomCenter;
  final double bloomRadius;
  final double intensity;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    return TonalCardSurface(
      topColor: glow,
      bottomColor: mutedBase,
      borderRadius: borderRadius,
      child: child,
    );
  }
}

/// Soft layered translucent circles/arcs echoing organic highlights.
class OrganicCardBackdrop extends StatelessWidget {
  const OrganicCardBackdrop({
    super.key,
    required this.highlight,
    this.alignment = Alignment.bottomRight,
    this.scale = 1.0,
  });

  final Color highlight;
  final Alignment alignment;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          Align(
            alignment: alignment,
            child: Transform.translate(
              offset: Offset(26 * scale, 22 * scale),
              child: Container(
                width: 112 * scale,
                height: 112 * scale,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: highlight.withValues(alpha: 0.16),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Crisp dark circular icon medallion tucked into sculpted folder tabs
/// and deck rows.
class DarkIconMedallion extends StatelessWidget {
  const DarkIconMedallion({
    super.key,
    required this.icon,
    this.size = 34,
    this.iconSize = 17,
    this.backgroundColor,
    this.iconColor,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final Color? backgroundColor;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor ?? TapTrackColors.inkOnVibrant,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Icon(
        icon,
        size: iconSize,
        color: iconColor ?? const Color(0xFFF8F8F4),
      ),
    );
  }
}

/// High-contrast circular arrow bubble (`↗`) for vibrant cards and hero CTAs.
class CircularActionBubble extends StatelessWidget {
  const CircularActionBubble({
    super.key,
    this.icon = Icons.north_east_rounded,
    this.size = 34,
    this.iconSize = 17,
    this.backgroundColor = const Color(0xFFFDFDFB),
    this.iconColor = TapTrackColors.inkOnVibrant,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final Color backgroundColor;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: backgroundColor, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Icon(icon, size: iconSize, color: iconColor),
    );
  }
}

/// Subtle dashed circular ring painter for calendar days that have classes.
class DashedCirclePainter extends CustomPainter {
  const DashedCirclePainter({
    required this.color,
    this.strokeWidth = 1.2,
    this.dashCount = 12,
  });

  final Color color;
  final double strokeWidth;
  final int dashCount;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: math.min(size.width, size.height) / 2 - strokeWidth,
    );
    final sweep = (2 * math.pi) / dashCount;
    for (int i = 0; i < dashCount; i++) {
      canvas.drawArc(rect, i * sweep, sweep * 0.52, false, paint);
    }
  }

  @override
  bool shouldRepaint(DashedCirclePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.dashCount != dashCount;
}
