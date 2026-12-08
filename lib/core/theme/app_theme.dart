import 'package:flutter/material.dart';
import 'package:taptrack/data/models/models.dart';

export 'package:taptrack/data/models/models.dart' show FolderColorToken;

/// Visual design tokens for TapTrack's Tactile Academic Slate system
/// (Warm Obsidian dark hero + Classroom Light mode).
class TapTrackColors extends ThemeExtension<TapTrackColors> {
  static const nfcBlue = Color(0xFF3B82F6);
  static const nfcBlueLight = Color(0xFF2563EB);

  const TapTrackColors({
    required this.canvas,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceHighest,
    required this.dockSurface,
    required this.borderSubtle,
    required this.accent,
    required this.accentLight,
    required this.accentDeep,
    required this.nfc,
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
  final Color borderSubtle;
  final Color accent;
  final Color accentLight;
  final Color accentDeep;
  final Color nfc;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color present;
  final Color late;
  final Color absent;
  final Color primaryActionBg;
  final Color primaryActionFg;

  static const dark = TapTrackColors(
    canvas: Color(0xFF0C0D10),
    surface: Color(0xFF14161B),
    surfaceElevated: Color(0xFF1C1F26),
    surfaceHighest: Color(0xFF272B35),
    dockSurface: Color(0xEB16181E),
    borderSubtle: Color(0x14FFFFFF),
    accent: Color(0xFFE53945),
    accentLight: Color(0xFFFF6B74),
    accentDeep: Color(0xFFB71C24),
    nfc: nfcBlue,
    textPrimary: Color(0xFFF5F6F8),
    textSecondary: Color(0xFFA1A6B3),
    textMuted: Color(0xFF6B7280),
    present: Color(0xFF22C55E),
    late: Color(0xFFF59E0B),
    absent: Color(0xFFEF4444),
    primaryActionBg: Color(0xFFF4F5F7),
    primaryActionFg: Color(0xFF0C0D10),
  );

  static const light = TapTrackColors(
    canvas: Color(0xFFF6F6F8),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFEFEFF4),
    surfaceHighest: Color(0xFFE3E5EC),
    dockSurface: Color(0xF0FFFFFF),
    borderSubtle: Color(0x140F172A),
    accent: Color(0xFFC81D25),
    accentLight: Color(0xFFE53945),
    accentDeep: Color(0xFF9B161C),
    nfc: nfcBlueLight,
    textPrimary: Color(0xFF111318),
    textSecondary: Color(0xFF525866),
    textMuted: Color(0xFF8A909E),
    present: Color(0xFF16A34A),
    late: Color(0xFFD97706),
    absent: Color(0xFFDC2626),
    primaryActionBg: Color(0xFF111318),
    primaryActionFg: Color(0xFFFFFFFF),
  );

  @override
  TapTrackColors copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceHighest,
    Color? dockSurface,
    Color? borderSubtle,
    Color? accent,
    Color? accentLight,
    Color? accentDeep,
    Color? nfc,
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
      borderSubtle: borderSubtle ?? this.borderSubtle,
      accent: accent ?? this.accent,
      accentLight: accentLight ?? this.accentLight,
      accentDeep: accentDeep ?? this.accentDeep,
      nfc: nfc ?? this.nfc,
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
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentLight: Color.lerp(accentLight, other.accentLight, t)!,
      accentDeep: Color.lerp(accentDeep, other.accentDeep, t)!,
      nfc: Color.lerp(nfc, other.nfc, t)!,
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
  static const crimsonDark = Color(0xFFF87171);
  static const crimsonLight = Color(0xFFC81D25);
  static const cobaltDark = Color(0xFF60A5FA);
  static const cobaltLight = Color(0xFF2563EB);
  static const indigoDark = Color(0xFFA5B4FC);
  static const indigoLight = Color(0xFF4F46E5);
  static const mintDark = Color(0xFF34D399);
  static const mintLight = Color(0xFF059669);

  Color get tintColor => switch (this) {
    FolderColorToken.cobalt => cobaltDark,
    FolderColorToken.coral => crimsonDark,
    FolderColorToken.indigo => indigoDark,
    FolderColorToken.mint => mintDark,
  };

  Color resolvedTint({required bool isDark}) => switch (this) {
    FolderColorToken.cobalt => isDark ? cobaltDark : cobaltLight,
    FolderColorToken.coral => isDark ? crimsonDark : crimsonLight,
    FolderColorToken.indigo => isDark ? indigoDark : indigoLight,
    FolderColorToken.mint => isDark ? mintDark : mintLight,
  };

  BoxDecoration folderDecoration({required bool isDark}) {
    final tint = resolvedTint(isDark: isDark);
    final (start, end) = switch (this) {
      FolderColorToken.cobalt when isDark => (
        const Color(0xFF152238),
        const Color(0xFF141822),
      ),
      FolderColorToken.cobalt => (
        const Color(0xFFEFF5FF),
        const Color(0xFFFFFFFF),
      ),
      FolderColorToken.coral when isDark => (
        const Color(0xFF2B161B),
        const Color(0xFF181418),
      ),
      FolderColorToken.coral => (
        const Color(0xFFFEF2F2),
        const Color(0xFFFFFFFF),
      ),
      FolderColorToken.indigo when isDark => (
        const Color(0xFF1D1A33),
        const Color(0xFF151621),
      ),
      FolderColorToken.indigo => (
        const Color(0xFFEEF2FF),
        const Color(0xFFFFFFFF),
      ),
      FolderColorToken.mint when isDark => (
        const Color(0xFF122620),
        const Color(0xFF13191A),
      ),
      FolderColorToken.mint => (
        const Color(0xFFECFDF5),
        const Color(0xFFFFFFFF),
      ),
    };
    return BoxDecoration(
      borderRadius: const BorderRadius.all(Radius.circular(22)),
      border: Border.all(
        color: tint.withValues(alpha: isDark ? 0.22 : 0.24),
        width: 1,
      ),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [start, end],
      ),
    );
  }
}

/// Application themes implementing TapTrack's Tactile Academic Slate system.
class AppTheme {
  static const String fontFamily = 'SFProDisplay';

  static ThemeData dark() => _build(TapTrackColors.dark, Brightness.dark);

  static ThemeData light() => _build(TapTrackColors.light, Brightness.light);

  static ThemeData _build(TapTrackColors tokens, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = isDark
        ? ColorScheme.dark(
            primary: tokens.accent,
            onPrimary: Colors.white,
            secondary: tokens.nfc,
            onSecondary: Colors.white,
            surface: tokens.surface,
            onSurface: tokens.textPrimary,
            onSurfaceVariant: tokens.textSecondary,
            outline: tokens.borderSubtle,
            error: tokens.absent,
            onError: Colors.white,
          )
        : ColorScheme.light(
            primary: tokens.accent,
            onPrimary: Colors.white,
            secondary: tokens.nfc,
            onSecondary: Colors.white,
            surface: tokens.surface,
            onSurface: tokens.textPrimary,
            onSurfaceVariant: tokens.textSecondary,
            outline: tokens.borderSubtle,
            error: tokens.absent,
            onError: Colors.white,
          );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: tokens.canvas,
      colorScheme: colorScheme,
      dividerColor: tokens.borderSubtle,
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.canvas,
        foregroundColor: tokens.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
          color: tokens.textPrimary,
        ),
      ),
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) =>
            const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
      ),
      cardTheme: CardThemeData(
        color: isDark ? tokens.surfaceElevated : tokens.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: tokens.borderSubtle),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: tokens.primaryActionBg,
          foregroundColor: tokens.primaryActionFg,
          minimumSize: const Size(0, 48),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.textPrimary,
          side: BorderSide(color: tokens.borderSubtle),
          minimumSize: const Size(0, 46),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: tokens.textSecondary,
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? tokens.surfaceElevated : tokens.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: tokens.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: tokens.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: tokens.accent, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: tokens.absent),
        ),
        hintStyle: TextStyle(color: tokens.textMuted),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.surface,
        elevation: 0,
        showDragHandle: true,
        dragHandleColor: tokens.textMuted.withValues(alpha: 0.45),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: tokens.borderSubtle),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? tokens.surfaceHighest : tokens.textPrimary,
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: isDark ? tokens.textPrimary : Colors.white,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: tokens.textSecondary,
        textColor: tokens.textPrimary,
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? tokens.accent
              : Colors.transparent,
        ),
      ),
      textTheme: _buildTextTheme(tokens),
      extensions: <ThemeExtension<dynamic>>[tokens],
    );
  }

  static TextTheme _buildTextTheme(TapTrackColors tokens) {
    return TextTheme(
      headlineSmall: TextStyle(
        fontSize: 26,
        height: 1.14,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.72,
        color: tokens.textPrimary,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.45,
        color: tokens.textPrimary,
      ),
      titleMedium: TextStyle(
        fontSize: 17,
        height: 1.22,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.28,
        color: tokens.textPrimary,
      ),
      titleSmall: TextStyle(
        fontSize: 13,
        height: 1.25,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: tokens.textSecondary,
      ),
      labelLarge: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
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
