import 'package:flutter/material.dart';
import 'package:taptrack/data/models/models.dart';

export 'package:taptrack/data/models/models.dart' show FolderColorToken;

/// Visual design tokens built for calm, straightforward academic utility:
/// Trustworthy Cobalt Blue (`#3B82F6` dark / `#2563EB` light) as the single
/// Main App Color, clean matte surfaces, and four tonal course hues scoped
/// exclusively to course folders and course schedule cards.
class TapTrackColors extends ThemeExtension<TapTrackColors> {
  static const brandBlue = Color(0xFF3B82F6);
  static const brandBlueLight = Color(0xFF2563EB);
  static const nfcBlue = brandBlue;
  static const nfcBlueLight = brandBlueLight;
  static const butterYellow = Color(0xFFF5B82E);
  static const blushPink = Color(0xFFFF6B99);
  static const sageMint = Color(0xFF2DD4A8);
  static const skyBlue = Color(0xFF4DA3FF);
  static const inkOnVibrant = Color(0xFF111114);
  static const inkMutedOnVibrant = Color(0xBF111114);

  const TapTrackColors({
    required this.canvas,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceHighest,
    required this.dockSurface,
    required this.hairline,
    required this.accent,
    required this.accentLight,
    required this.accentDeep,
    required this.periwinkle,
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
  final Color hairline;
  final Color accent;
  final Color accentLight;
  final Color accentDeep;
  final Color periwinkle;
  final Color nfc;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color present;
  final Color late;
  final Color absent;
  final Color primaryActionBg;
  final Color primaryActionFg;

  Color get borderSubtle => hairline;

  /// Clean Cobalt tonal surface pair for brand cards (Digital ID, Onboarding).
  Color neutralBloom({required bool isDark}) =>
      isDark ? const Color(0xFF1E2A42) : const Color(0xFFEAF2FF);

  Color neutralMutedBase({required bool isDark}) =>
      isDark ? const Color(0xFF172033) : const Color(0xFFDFECFF);

  List<BoxShadow> cardShadow({required bool isDark}) => isDark
      ? const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x0C111114),
            blurRadius: 16,
            offset: Offset(0, 5),
          ),
          BoxShadow(
            color: Color(0x05111114),
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ];

  static const dark = TapTrackColors(
    canvas: Color(0xFF0F1115),
    surface: Color(0xFF1A1D24),
    surfaceElevated: Color(0xFF232732),
    surfaceHighest: Color(0xFF2F3442),
    dockSurface: Color(0xEE1A1D24),
    hairline: Color(0x18F7F3EF),
    accent: brandBlue,
    accentLight: Color(0xFF60A5FA),
    accentDeep: brandBlueLight,
    periwinkle: brandBlue,
    nfc: nfcBlue,
    textPrimary: Color(0xFFF7F3EF),
    textSecondary: Color(0xFFAEB2BC),
    textMuted: Color(0xFF7B808C),
    present: Color(0xFF2DD4A8),
    late: Color(0xFFF5B82E),
    absent: Color(0xFFFF6B99),
    primaryActionBg: Color(0xFFF7F3EF),
    primaryActionFg: Color(0xFF111114),
  );

  static const light = TapTrackColors(
    canvas: Color(0xFFF6F5F2),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFECEAE4),
    surfaceHighest: Color(0xFFDFDCD4),
    dockSurface: Color(0xF4FFFFFF),
    hairline: Color(0x14111114),
    accent: brandBlueLight,
    accentLight: brandBlue,
    accentDeep: Color(0xFF1D4ED8),
    periwinkle: brandBlueLight,
    nfc: nfcBlueLight,
    textPrimary: Color(0xFF111114),
    textSecondary: Color(0xFF565963),
    textMuted: Color(0xFF888C96),
    present: Color(0xFF0F9D76),
    late: Color(0xFFD97706),
    absent: Color(0xFFDB2777),
    primaryActionBg: Color(0xFF111114),
    primaryActionFg: Color(0xFFF7F3EF),
  );

  @override
  TapTrackColors copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceHighest,
    Color? dockSurface,
    Color? hairline,
    Color? accent,
    Color? accentLight,
    Color? accentDeep,
    Color? periwinkle,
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
      hairline: hairline ?? this.hairline,
      accent: accent ?? this.accent,
      accentLight: accentLight ?? this.accentLight,
      accentDeep: accentDeep ?? this.accentDeep,
      periwinkle: periwinkle ?? this.periwinkle,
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
      hairline: Color.lerp(hairline, other.hairline, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentLight: Color.lerp(accentLight, other.accentLight, t)!,
      accentDeep: Color.lerp(accentDeep, other.accentDeep, t)!,
      periwinkle: Color.lerp(periwinkle, other.periwinkle, t)!,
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
  static const skyDark = Color(0xFF4DA3FF);
  static const skyLight = Color(0xFF2563EB);
  static const roseDark = Color(0xFFFF6B99);
  static const roseLight = Color(0xFFDB2777);
  static const goldDark = Color(0xFFF5B82E);
  static const goldLight = Color(0xFFD97706);
  static const mintDark = Color(0xFF2DD4A8);
  static const mintLight = Color(0xFF0F9D76);

  Color get tintColor => switch (this) {
    FolderColorToken.cobalt => skyDark,
    FolderColorToken.coral => roseDark,
    FolderColorToken.indigo => goldDark,
    FolderColorToken.mint => mintDark,
  };

  Color resolvedTint({required bool isDark}) => switch (this) {
    FolderColorToken.cobalt => isDark ? skyDark : skyLight,
    FolderColorToken.coral => isDark ? roseDark : roseLight,
    FolderColorToken.indigo => isDark ? goldDark : goldLight,
    FolderColorToken.mint => isDark ? mintDark : mintLight,
  };

  /// Upper tonal stationery fill for course folders and headers.
  Color surfaceTint({required bool isDark}) => switch (this) {
    FolderColorToken.cobalt =>
      isDark ? const Color(0xFF1F3859) : const Color(0xFFE4F0FF),
    FolderColorToken.coral =>
      isDark ? const Color(0xFF4A2337) : const Color(0xFFFDE5EF),
    FolderColorToken.indigo =>
      isDark ? const Color(0xFF45371B) : const Color(0xFFFDF2D0),
    FolderColorToken.mint =>
      isDark ? const Color(0xFF183E37) : const Color(0xFFDCF6EC),
  };

  /// Subtle lower tonal fill giving calm vertical depth with crisp edges.
  Color surfaceTintBottom({required bool isDark}) => switch (this) {
    FolderColorToken.cobalt =>
      isDark ? const Color(0xFF182A43) : const Color(0xFFD6E7FF),
    FolderColorToken.coral =>
      isDark ? const Color(0xFF391B2B) : const Color(0xFFFBD7E6),
    FolderColorToken.indigo =>
      isDark ? const Color(0xFF362B15) : const Color(0xFFFAE9BA),
    FolderColorToken.mint =>
      isDark ? const Color(0xFF12302A) : const Color(0xFFCCEFE2),
  };

  /// Alias for accent highlight color.
  Color bloomColor({required bool isDark}) => resolvedTint(isDark: isDark);

  /// Alias for tonal base fill.
  Color mutedBase({required bool isDark}) => surfaceTint(isDark: isDark);

  /// Gradient pair for color picker swatches.
  (Color start, Color end) vibrantGradientFor({required bool isDark}) =>
      switch (this) {
        FolderColorToken.cobalt => (
          const Color(0xFF60B0FF),
          isDark ? skyDark : skyLight,
        ),
        FolderColorToken.coral => (
          const Color(0xFFFF88AD),
          isDark ? roseDark : roseLight,
        ),
        FolderColorToken.indigo => (
          const Color(0xFFFFCF5C),
          isDark ? goldDark : goldLight,
        ),
        FolderColorToken.mint => (
          const Color(0xFF56E3BD),
          isDark ? mintDark : mintLight,
        ),
      };

  (Color start, Color end) get vibrantGradient =>
      vibrantGradientFor(isDark: true);

  Color get orbHighlight => switch (this) {
    FolderColorToken.cobalt => const Color(0xFF9CD0FF),
    FolderColorToken.coral => const Color(0xFFFFA3BF),
    FolderColorToken.indigo => const Color(0xFFFFE599),
    FolderColorToken.mint => const Color(0xFF96F2D7),
  };

  BoxDecoration folderDecoration({required bool isDark}) {
    return BoxDecoration(
      borderRadius: const BorderRadius.all(Radius.circular(22)),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          surfaceTint(isDark: isDark),
          surfaceTintBottom(isDark: isDark),
        ],
      ),
    );
  }
}

/// Application themes pairing Bricolage Grotesque (main/display) with
/// SFProDisplay (subtext/body) on the restored Option A palette.
class AppTheme {
  static const String displayFamily = 'BricolageGrotesque';
  static const String fontFamily = 'SFProDisplay';

  static TextStyle eyebrow(TapTrackColors tokens, {Color? color}) => TextStyle(
    fontFamily: fontFamily,
    fontSize: 11.5,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.0,
    color: color ?? tokens.textMuted,
  );

  static ThemeData dark() => _build(TapTrackColors.dark, Brightness.dark);

  static ThemeData light() => _build(TapTrackColors.light, Brightness.light);

  static ThemeData _build(TapTrackColors tokens, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = isDark
        ? ColorScheme.dark(
            primary: tokens.accent,
            onPrimary: Colors.white,
            secondary: tokens.periwinkle,
            onSecondary: Colors.white,
            surface: tokens.surface,
            onSurface: tokens.textPrimary,
            onSurfaceVariant: tokens.textSecondary,
            outline: tokens.hairline,
            error: tokens.absent,
            onError: Colors.white,
          )
        : ColorScheme.light(
            primary: tokens.accent,
            onPrimary: Colors.white,
            secondary: tokens.periwinkle,
            onSecondary: Colors.white,
            surface: tokens.surface,
            onSurface: tokens.textPrimary,
            onSurfaceVariant: tokens.textSecondary,
            outline: tokens.hairline,
            error: tokens.absent,
            onError: Colors.white,
          );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: tokens.canvas,
      colorScheme: colorScheme,
      dividerColor: tokens.hairline,
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.canvas,
        foregroundColor: tokens.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: displayFamily,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          color: tokens.textPrimary,
        ),
      ),
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) =>
            const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
      ),
      cardTheme: CardThemeData(
        color: isDark ? tokens.surfaceElevated : tokens.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: tokens.primaryActionBg,
          foregroundColor: tokens.primaryActionFg,
          minimumSize: const Size(0, 50),
          textStyle: const TextStyle(
            fontFamily: displayFamily,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(25),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.textPrimary,
          side: BorderSide(color: tokens.hairline, width: 1.2),
          minimumSize: const Size(0, 48),
          textStyle: const TextStyle(
            fontFamily: displayFamily,
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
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
        fillColor: tokens.surfaceElevated,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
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
          borderSide: BorderSide(color: tokens.accent, width: 1.5),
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
        titleTextStyle: TextStyle(
          fontFamily: displayFamily,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
          color: tokens.textPrimary,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: tokens.textSecondary,
        textColor: tokens.textPrimary,
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        checkColor: const WidgetStatePropertyAll(Colors.white),
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? tokens.accent
              : Colors.transparent,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.white
              : tokens.textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? tokens.accent
              : tokens.surfaceHighest,
        ),
      ),
      textTheme: _buildTextTheme(tokens),
      extensions: <ThemeExtension<dynamic>>[tokens],
    );
  }

  static TextTheme _buildTextTheme(TapTrackColors tokens) {
    return TextTheme(
      headlineSmall: TextStyle(
        fontFamily: displayFamily,
        fontSize: 28,
        height: 1.12,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.7,
        color: tokens.textPrimary,
      ),
      titleLarge: TextStyle(
        fontFamily: displayFamily,
        fontSize: 21,
        height: 1.18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.45,
        color: tokens.textPrimary,
      ),
      titleMedium: TextStyle(
        fontFamily: displayFamily,
        fontSize: 17,
        height: 1.22,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.25,
        color: tokens.textPrimary,
      ),
      titleSmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 13,
        height: 1.25,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: tokens.textSecondary,
      ),
      labelLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: tokens.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: tokens.textPrimary,
      ),
      bodySmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: tokens.textSecondary,
      ),
    );
  }
}
