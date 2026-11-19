import 'package:flutter/material.dart';
import 'package:taptrack/data/models/models.dart';

export 'package:taptrack/data/models/models.dart' show FolderColorToken;

/// Visual design tokens for TapTrack dark (hero) and light themes.
class TapTrackColors extends ThemeExtension<TapTrackColors> {
  const TapTrackColors({
    required this.canvas,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceHighest,
    required this.dockSurface,
    required this.accent,
    required this.accentLight,
    required this.accentDeep,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.present,
    required this.late,
    required this.absent,
    required this.primaryActionBg,
    required this.primaryActionFg,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceHighest;
  final Color dockSurface;
  final Color accent;
  final Color accentLight;
  final Color accentDeep;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color present;
  final Color late;
  final Color absent;
  final Color primaryActionBg;
  final Color primaryActionFg;

  LinearGradient get cardSheen => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color.lerp(surfaceElevated, textPrimary, .045)!, surfaceElevated],
  );

  static const dark = TapTrackColors(
    canvas: Color(0xFF06070B),
    surface: Color(0xFF0D1017),
    surfaceElevated: Color(0xFF131824),
    surfaceHighest: Color(0xFF1A2030),
    dockSurface: Color(0xE0141720),
    accent: Color(0xFF3B82F6),
    accentLight: Color(0xFF60A5FA),
    accentDeep: Color(0xFF1D4ED8),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFF94A3B8),
    textMuted: Color(0xFF8A9BB3),
    present: Color(0xFF22C55E),
    late: Color(0xFFF59E0B),
    absent: Color(0xFFEF4444),
    primaryActionBg: Color(0xFFFFFFFF),
    primaryActionFg: Color(0xFF06070B),
  );

  static const light = TapTrackColors(
    canvas: Color(0xFFF6F7FA),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFF1F5F9),
    surfaceHighest: Color(0xFFE2E8F0),
    dockSurface: Color(0xEBFFFFFF),
    accent: Color(0xFF2563EB),
    accentLight: Color(0xFF3B82F6),
    accentDeep: Color(0xFF1D4ED8),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF475569),
    textMuted: Color(0xFF64748B),
    present: Color(0xFF16A34A),
    late: Color(0xFFD97706),
    absent: Color(0xFFDC2626),
    primaryActionBg: Color(0xFF0F172A),
    primaryActionFg: Color(0xFFFFFFFF),
  );

  @override
  TapTrackColors copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceHighest,
    Color? dockSurface,
    Color? accent,
    Color? accentLight,
    Color? accentDeep,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? present,
    Color? late,
    Color? absent,
    Color? primaryActionBg,
    Color? primaryActionFg,
  }) {
    return TapTrackColors(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceHighest: surfaceHighest ?? this.surfaceHighest,
      dockSurface: dockSurface ?? this.dockSurface,
      accent: accent ?? this.accent,
      accentLight: accentLight ?? this.accentLight,
      accentDeep: accentDeep ?? this.accentDeep,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      present: present ?? this.present,
      late: late ?? this.late,
      absent: absent ?? this.absent,
      primaryActionBg: primaryActionBg ?? this.primaryActionBg,
      primaryActionFg: primaryActionFg ?? this.primaryActionFg,
    );
  }

  @override
  TapTrackColors lerp(
    covariant ThemeExtension<TapTrackColors>? other,
    double t,
  ) {
    if (other is! TapTrackColors) return this;
    return TapTrackColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceHighest: Color.lerp(surfaceHighest, other.surfaceHighest, t)!,
      dockSurface: Color.lerp(dockSurface, other.dockSurface, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentLight: Color.lerp(accentLight, other.accentLight, t)!,
      accentDeep: Color.lerp(accentDeep, other.accentDeep, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      present: Color.lerp(present, other.present, t)!,
      late: Color.lerp(late, other.late, t)!,
      absent: Color.lerp(absent, other.absent, t)!,
      primaryActionBg: Color.lerp(primaryActionBg, other.primaryActionBg, t)!,
      primaryActionFg: Color.lerp(primaryActionFg, other.primaryActionFg, t)!,
    );
  }
}

extension TapTrackThemeLookup on BuildContext {
  TapTrackColors get tt =>
      Theme.of(this).extension<TapTrackColors>() ?? TapTrackColors.dark;
}

extension FolderColorStyle on FolderColorToken {
  Color get tintColor {
    switch (this) {
      case FolderColorToken.cobalt:
        return const Color(0xFF3B82F6);
      case FolderColorToken.coral:
        return const Color(0xFFFB7185);
      case FolderColorToken.indigo:
        return const Color(0xFFA5B4FC);
      case FolderColorToken.mint:
        return const Color(0xFF6EE7B7);
    }
  }

  BoxDecoration folderDecoration({
    required bool isDark,
    bool featured = false,
  }) {
    if (this == FolderColorToken.cobalt || featured) {
      return const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(24)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF60A5FA), Color(0xFF3B82F6), Color(0xFF1D4ED8)],
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x333B82F6),
            blurRadius: 28,
            offset: Offset(0, 12),
          ),
        ],
      );
    }

    if (!isDark) {
      return BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(24)),
        color: Color.alphaBlend(
          tintColor.withValues(alpha: 0.12),
          Colors.white,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D0F172A),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      );
    }

    return BoxDecoration(
      borderRadius: const BorderRadius.all(Radius.circular(24)),
      gradient: RadialGradient(
        center: const Alignment(-0.7, -0.75),
        radius: 1.35,
        colors: [
          tintColor.withValues(alpha: 0.22),
          const Color(0xFF12151E),
          const Color(0xFF0E1017),
        ],
      ),
    );
  }
}

/// Application themes matching the borderless dark-hero visual system.
class AppTheme {
  static const String fontFamily = 'SFProDisplay';

  static ThemeData dark() {
    const tokens = TapTrackColors.dark;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: tokens.canvas,
      colorScheme: ColorScheme.dark(
        primary: tokens.accent,
        surface: tokens.surface,
        onSurface: tokens.textPrimary,
        error: tokens.absent,
      ),
      cardTheme: CardThemeData(
        color: tokens.surfaceElevated,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.surfaceElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: tokens.accent, width: 1.25),
        ),
        hintStyle: TextStyle(color: tokens.textMuted, fontSize: 16),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.surface,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      textTheme: _buildTextTheme(tokens),
      extensions: const <ThemeExtension<dynamic>>[tokens],
    );
  }

  static ThemeData light() {
    const tokens = TapTrackColors.light;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: tokens.canvas,
      colorScheme: ColorScheme.light(
        primary: tokens.accent,
        surface: tokens.surface,
        onSurface: tokens.textPrimary,
        error: tokens.absent,
      ),
      cardTheme: CardThemeData(
        color: tokens.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.surfaceElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: tokens.accent, width: 1.25),
        ),
        hintStyle: TextStyle(color: tokens.textMuted, fontSize: 16),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.surface,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      textTheme: _buildTextTheme(tokens),
      extensions: const <ThemeExtension<dynamic>>[tokens],
    );
  }

  static TextTheme _buildTextTheme(TapTrackColors tokens) {
    return TextTheme(
      headlineSmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        color: tokens.textPrimary,
      ),
      titleMedium: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
        color: tokens.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: tokens.textPrimary,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: tokens.textSecondary,
      ),
    );
  }
}
