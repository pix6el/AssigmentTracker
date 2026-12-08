import 'package:flutter/material.dart';

import '../models/app_settings.dart';

/// Brand palette derived from the "AT" app logo.
class AppColors {
  AppColors._();

  static const navy = Color(0xFF121D33);
  static const navyLight = Color(0xFF1E2A47);
  static const teal = Color(0xFF20B2A0);
  static const tealDark = Color(0xFF14897B);
  static const lightBackground = Color(0xFFF6F7F9);
  static const darkBackground = Color(0xFF000000);
  static const darkSurface = Color(0xFF0E0E0E);

  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [navy, navyLight, tealDark],
    stops: [0.0, 0.55, 1.0],
  );

  static const heroGradientDark = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0A0A0A), Color(0xFF101920), Color(0xFF0E3E38)],
    stops: [0.0, 0.55, 1.0],
  );
}

class AppTheme {
  AppTheme._();

  static ThemeData light([AppColorTheme colorTheme = AppColorTheme.teal]) =>
      _build(Brightness.light, colorTheme);

  static ThemeData dark([AppColorTheme colorTheme = AppColorTheme.teal]) =>
      _build(Brightness.dark, colorTheme);

  static LinearGradient heroGradient(
    AppColorTheme colorTheme,
    Brightness brightness,
  ) {
    if (brightness == Brightness.dark) {
      final accent = Color.lerp(Colors.black, colorTheme.darkPrimary, 0.35)!;
      final mid = Color.lerp(const Color(0xFF0A0A0A), colorTheme.heroBase, 0.45)!;
      return LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [const Color(0xFF0A0A0A), mid, accent],
        stops: const [0.0, 0.55, 1.0],
      );
    }
    final mid = Color.lerp(colorTheme.heroBase, colorTheme.lightPrimary, 0.35)!;
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [colorTheme.heroBase, mid, colorTheme.lightPrimary],
      stops: const [0.0, 0.55, 1.0],
    );
  }

  static ThemeData _build(Brightness brightness, AppColorTheme colorTheme) {
    final isDark = brightness == Brightness.dark;
    final primary = isDark ? colorTheme.darkPrimary : colorTheme.lightPrimary;

    final base = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
    );
    final scheme = base.copyWith(
      primary: primary,
      onPrimary: Colors.white,
      secondary: isDark ? const Color(0xFFA0A8B8) : colorTheme.heroBase,
      onSecondary: isDark ? Colors.black : Colors.white,
      surface: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      surfaceContainerLowest: isDark ? Colors.black : Colors.white,
      surfaceContainerLow: isDark ? AppColors.darkSurface : Colors.white,
      surfaceContainer: isDark ? const Color(0xFF121212) : const Color(0xFFF0F2F6),
      surfaceContainerHigh: isDark ? const Color(0xFF181818) : const Color(0xFFE9ECF2),
      surfaceContainerHighest: isDark ? const Color(0xFF1F1F1F) : const Color(0xFFE2E6EE),
      outlineVariant: isDark ? const Color(0xFF222222) : const Color(0xFFE3E7EE),
    );

    final cardColor = isDark ? AppColors.darkSurface : Colors.white;
    final radius16 = BorderRadius.circular(16);
    final radius20 = BorderRadius.circular(20);

    final baseTheme = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
    );
    final textTheme = baseTheme.textTheme.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      textTheme: textTheme.copyWith(
        headlineSmall: textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
        titleLarge: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
        titleMedium: textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
          color: scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: radius20,
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardColor,
        hintStyle: TextStyle(color: scheme.onSurfaceVariant),
        labelStyle: TextStyle(color: scheme.onSurfaceVariant),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: radius16,
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius16,
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius16,
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(color: scheme.outlineVariant),
        backgroundColor: cardColor,
        selectedColor: scheme.primary.withValues(alpha: 0.15),
        labelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
        secondaryLabelStyle: TextStyle(
          fontWeight: FontWeight.w700,
          color: scheme.primary,
        ),
        showCheckmark: false,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(borderRadius: radius16),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 46),
          foregroundColor: scheme.onSurface,
          shape: RoundedRectangleBorder(borderRadius: radius16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: radius16),
          foregroundColor: scheme.onSurface,
          selectedBackgroundColor: scheme.primary.withValues(alpha: 0.15),
          selectedForegroundColor: scheme.primary,
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: isDark ? primary : colorTheme.heroBase,
        foregroundColor: Colors.white,
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: radius20),
        extendedTextStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        elevation: 0,
        backgroundColor: isDark ? Colors.black : cardColor,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primary.withValues(alpha: 0.16),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? const Color(0xFF1A1A1A) : colorTheme.heroBase,
        contentTextStyle: const TextStyle(color: Colors.white),
        actionTextColor: colorTheme.darkPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
      ),
    );
  }
}
