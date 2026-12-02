import 'package:flutter/material.dart';

import 'ui.dart';

/// The design system: one accent, a neutral grey scale, semantic colours for the
/// rating bands, and a spacing scale every screen uses. Nothing here is a
/// default Material colour.
class T {
  // Spacing scale.
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 24;
  static const double s6 = 32;

  // Radii.
  static const double rSm = 10;
  static const double rMd = 16;
  static const double rLg = 22;

  // The accent: deep teal, used for actions, the running total and progress.
  static const Color accent = Color(0xFF0E7490);
  static const Color accentSoft = Color(0xFFE0F2F7);

  // The rating bands. Each one has a light and a dark reading.
  static const Color excellent = Color(0xFF157F3D);
  static const Color good = Color(0xFF1D6FB8);
  static const Color fair = Color(0xFF9A6B00);
  static const Color weak = Color(0xFFB3261E);

  static const Color excellentBg = Color(0xFFE3F4E8);
  static const Color goodBg = Color(0xFFE4EEF9);
  static const Color fairBg = Color(0xFFFBF0D9);
  static const Color weakBg = Color(0xFFFBE5E3);

  // Neutral grey scale, light theme.
  static const Color grey050 = Color(0xFFF7F8FA);
  static const Color grey100 = Color(0xFFEFF1F4);
  static const Color grey200 = Color(0xFFE2E5EA);
  static const Color grey400 = Color(0xFF9AA1AC);
  static const Color grey600 = Color(0xFF5C6470);
  static const Color grey900 = Color(0xFF1B1F24);

  // Neutral grey scale, dark theme.
  static const Color darkBg = Color(0xFF14181D);
  static const Color darkSurface = Color(0xFF1B2027);
  static const Color darkSurface2 = Color(0xFF232A32);
  static const Color darkLine = Color(0xFF303841);
  static const Color darkText = Color(0xFFEDF0F3);
  static const Color darkMuted = Color(0xFFA7B0BA);

  /// The colour of a rating band, by its Arabic label, so a re-cut label still
  /// reads as a band rather than falling back to the accent.
  static Color ratingColor(String label, {bool dark = false}) {
    switch (label) {
      case 'ممتاز':
        return dark ? const Color(0xFF5FD68A) : excellent;
      case 'جيد':
        return dark ? const Color(0xFF7DB8F0) : good;
      case 'متوسط':
        return dark ? const Color(0xFFE8C46A) : fair;
      case 'ضعيف':
        return dark ? const Color(0xFFF09A93) : weak;
      default:
        return dark ? darkMuted : grey600;
    }
  }

  static Color ratingBg(String label, {bool dark = false}) {
    switch (label) {
      case 'ممتاز':
        return dark ? const Color(0xFF1B3A28) : excellentBg;
      case 'جيد':
        return dark ? const Color(0xFF1B2E42) : goodBg;
      case 'متوسط':
        return dark ? const Color(0xFF3A301A) : fairBg;
      case 'ضعيف':
        return dark ? const Color(0xFF3D2220) : weakBg;
      default:
        return dark ? darkSurface2 : grey100;
    }
  }
}

class AppTheme {
  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: T.accent,
      onPrimary: Colors.white,
      primaryContainer: T.accentSoft,
      onPrimaryContainer: Color(0xFF06333D),
      secondary: Color(0xFF3F4B5B),
      onSecondary: Colors.white,
      secondaryContainer: T.grey100,
      onSecondaryContainer: T.grey900,
      tertiary: T.excellent,
      onTertiary: Colors.white,
      error: T.weak,
      onError: Colors.white,
      errorContainer: T.weakBg,
      onErrorContainer: Color(0xFF5F1512),
      surface: Colors.white,
      onSurface: T.grey900,
      surfaceContainerHighest: T.grey050,
      onSurfaceVariant: T.grey600,
      outline: T.grey200,
      outlineVariant: T.grey200,
      shadow: Color(0x14000000),
      scrim: Color(0x66000000),
      inverseSurface: T.grey900,
      onInverseSurface: Colors.white,
      inversePrimary: Color(0xFF6ED3E8),
    );
    return _base(scheme, scaffold: T.grey050);
  }

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: Color(0xFF4FC3D9),
      onPrimary: Color(0xFF04262E),
      primaryContainer: Color(0xFF0E3A45),
      onPrimaryContainer: Color(0xFFCDEDF4),
      secondary: Color(0xFFB9C3CE),
      onSecondary: Color(0xFF1B2027),
      secondaryContainer: T.darkSurface2,
      onSecondaryContainer: T.darkText,
      tertiary: Color(0xFF5FD68A),
      onTertiary: Color(0xFF06240F),
      error: Color(0xFFF09A93),
      onError: Color(0xFF3D0F0C),
      errorContainer: Color(0xFF3D2220),
      onErrorContainer: Color(0xFFFFDAD6),
      surface: T.darkSurface,
      onSurface: T.darkText,
      surfaceContainerHighest: T.darkSurface2,
      onSurfaceVariant: T.darkMuted,
      outline: T.darkLine,
      outlineVariant: T.darkLine,
      shadow: Color(0x66000000),
      scrim: Color(0x99000000),
      inverseSurface: T.darkText,
      onInverseSurface: T.darkBg,
      inversePrimary: T.accent,
    );
    return _base(scheme, scaffold: T.darkBg);
  }

  static ThemeData _base(ColorScheme scheme, {required Color scaffold}) {
    final isDark = scheme.brightness == Brightness.dark;
    final cardColor = isDark ? T.darkSurface : Colors.white;
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: 'IBMPlexSansArabic',
      scaffoldBackgroundColor: scaffold,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffold,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 20, fontWeight: FontWeight.w600, color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: 0,
        margin: const EdgeInsets.symmetric(horizontal: T.s4, vertical: T.s2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(T.rMd),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, thickness: 1, space: T.s4),
      chipTheme: ChipThemeData(
        backgroundColor: isDark ? T.darkSurface2 : T.grey100,
        side: BorderSide(color: scheme.outlineVariant),
        labelStyle: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 13, color: scheme.onSurface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        padding: const EdgeInsets.symmetric(horizontal: T.s2, vertical: 0),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.rSm)),
          textStyle: const TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: const TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.rSm)),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: true,
        fillColor: isDark ? T.darkSurface2 : T.grey050,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(T.rSm), borderSide: BorderSide(color: scheme.outlineVariant)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(T.rSm), borderSide: BorderSide(color: scheme.outlineVariant)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(T.rSm), borderSide: BorderSide(color: scheme.primary, width: 1.6)),
        contentPadding: const EdgeInsets.symmetric(horizontal: T.s3, vertical: T.s3),
        labelStyle: TextStyle(fontFamily: 'IBMPlexSansArabic', color: scheme.onSurfaceVariant),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: scheme.primary,
        inactiveTrackColor: scheme.outlineVariant,
        thumbColor: scheme.primary,
        overlayColor: scheme.primary.withValues(alpha: 0.12),
        trackHeight: 6,
        valueIndicatorColor: scheme.primary,
        valueIndicatorTextStyle: TextStyle(fontFamily: 'IBMPlexSansArabic', color: scheme.onPrimary, fontWeight: FontWeight.w600),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary, linearTrackColor: scheme.outlineVariant),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? T.darkSurface2 : T.grey900,
        contentTextStyle: const TextStyle(fontFamily: 'IBMPlexSansArabic', color: Colors.white, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.rSm)),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
        indicatorColor: scheme.primary,
        dividerColor: Colors.transparent,
        labelStyle: const TextStyle(fontFamily: 'IBMPlexSansArabic', fontWeight: FontWeight.w600, fontSize: 14),
        unselectedLabelStyle: const TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 14),
      ),
      listTileTheme: ListTileThemeData(
        titleTextStyle: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 15, fontWeight: FontWeight.w600, color: scheme.onSurface),
        subtitleTextStyle: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 13, color: scheme.onSurfaceVariant),
        contentPadding: const EdgeInsets.symmetric(horizontal: T.s4, vertical: T.s1),
      ),
      textTheme: const TextTheme(
        titleLarge: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 22, fontWeight: FontWeight.w700),
        titleMedium: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 17, fontWeight: FontWeight.w600),
        titleSmall: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 15, fontWeight: FontWeight.w600),
        bodyLarge: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 15),
        bodyMedium: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 14),
        bodySmall: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 12),
        labelLarge: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 14, fontWeight: FontWeight.w600),
        labelMedium: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 12, fontWeight: FontWeight.w500),
        labelSmall: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 11),
      ),
    );
  }
}

/// A small badge that carries a rating band in its own colour.
class RatingBadge extends StatelessWidget {
  const RatingBadge({super.key, required this.label, this.dense = false});

  final String label;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = T.ratingColor(label, dark: dark);
    final bg = T.ratingBg(label, dark: dark);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? T.s2 : T.s3, vertical: dense ? 2 : T.s1),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(
        label.isEmpty ? '—' : bandName(context, label),
        style: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: dense ? 11 : 13, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}

/// An empty state that says what to do, not a blank table.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.body, this.action});

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(T.s6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(color: scheme.primaryContainer, shape: BoxShape.circle),
                child: Icon(icon, size: 34, color: scheme.primary),
              ),
              const SizedBox(height: T.s4),
              Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: T.s2),
              Text(body, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
              if (action != null) ...[
                const SizedBox(height: T.s5),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
