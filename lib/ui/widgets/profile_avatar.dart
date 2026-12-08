import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.name,
    this.photo,
    this.size = 44,
  });

  final String name;
  final Uint8List? photo;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final words = name.trim().split(RegExp(r'\s+'));
    final initials = words
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word.characters.first.toUpperCase())
        .join();
    final fallback = Center(
      child: Text(
        initials,
        style: TextStyle(
          fontFamily: AppTheme.displayFamily,
          color: tt.textPrimary,
          fontSize: size * 0.36,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    return ExcludeSemantics(
      child: ClipOval(
        child: ColoredBox(
          color: tt.surfaceElevated,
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
        ),
      ),
    );
  }
}
