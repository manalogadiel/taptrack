import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';

/// Displays a user's circular profile photo, or a vibrant colored circle with
/// their first letter when no profile picture is set.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.name,
    this.photo,
    this.size = 44,
    this.ringColor,
    this.seedKey,
  });

  final String name;
  final Uint8List? photo;
  final double size;
  final Color? ringColor;
  final String? seedKey;

  static const _palettes = <(Color, Color)>[
    (Color(0xFFFF7A45), Color(0xFFFF490F)), // Ember
    (Color(0xFFA78BFA), Color(0xFF6366F1)), // Violet
    (Color(0xFF34D399), Color(0xFF059669)), // Emerald
    (Color(0xFF60A5FA), Color(0xFF2563EB)), // Cobalt
    (Color(0xFFFBBF24), Color(0xFFEA580C)), // Amber
    (Color(0xFFFB7185), Color(0xFFE11D48)), // Rose
  ];

  static const _titles = {
    'prof',
    'prof.',
    'dr',
    'dr.',
    'mr',
    'mr.',
    'ms',
    'ms.',
    'mrs',
    'mrs.',
    'engr',
    'engr.',
    'sir',
    'maam',
    "ma'am",
  };

  /// Returns the primary display initial letter, skipping common honorifics
  /// (e.g. "Prof. Elena Santos" -> "E", "Juan Dela Cruz" -> "J").
  static String firstLetterFor(String rawName) {
    final words = rawName
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '?';
    final meaningful = words.firstWhere(
      (w) => !_titles.contains(w.toLowerCase()),
      orElse: () => words.first,
    );
    return meaningful.characters.first.toUpperCase();
  }

  static (Color, Color) paletteFor(String seed) {
    var hash = 0;
    for (final unit in seed.codeUnits) {
      hash = ((hash * 31) + unit) & 0x7fffffff;
    }
    return _palettes[hash % _palettes.length];
  }

  @override
  Widget build(BuildContext context) {
    final letter = firstLetterFor(name);
    final (start, end) = paletteFor((seedKey ?? name).trim().toLowerCase());

    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [start, end],
        ),
      ),
      child: Center(
        child: Text(
          letter,
          style: TextStyle(
            fontFamily: AppTheme.displayFamily,
            color: Colors.white,
            fontSize: size * 0.42,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
      ),
    );

    final circle = ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: photo == null
            ? fallback
            : Image.memory(
                photo!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );

    return ExcludeSemantics(
      child: ringColor == null
          ? circle
          : Container(
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: ringColor!, width: 2),
              ),
              child: circle,
            ),
    );
  }
}
