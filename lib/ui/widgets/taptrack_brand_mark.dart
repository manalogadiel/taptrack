import 'package:flutter/material.dart';
import 'package:taptrack/ui/widgets/taptrack_logo.dart';

/// Clean flat TapTrack brand emblem matching the Cobalt Blue design system
/// and custom stacked-card vector logo.
class TapTrackBrandMark extends StatelessWidget {
  const TapTrackBrandMark({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.28;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
        ),
      ),
      child: TapTrackLogo(
        size: size * 0.64,
        color: Colors.white,
      ),
    );
  }
}
