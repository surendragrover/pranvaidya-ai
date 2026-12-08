import 'package:flutter/material.dart';

/// PranVaidya brand palette, from the 2026-12-08 brand suite:
/// forest green, herbal green, ayurvedic gold and soft cream.
class PV {
  static const Color teal = Color(0xFF0B5E3C);
  static const Color tealDeep = Color(0xFF063A24);
  static const Color emerald = Color(0xFF2E7D32);
  static const Color leaf = Color(0xFF7CB342);
  static const Color gold = Color(0xFFD4A437);
  static const Color goldLight = Color(0xFFF3D68A);
  static const Color cream = Color(0xFFF8F7EE);
  static const Color ivory = Color(0xFFFFFDF7);
  static const Color ink = Color(0xFF1B2A20);
  static const Color lotus = Color(0xFFE8664A);
  static const Color danger = Color(0xFFB3261E);

  static const LinearGradient royal = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [tealDeep, teal, emerald],
  );

  static const LinearGradient goldShine = LinearGradient(
    colors: [Color(0xFFB8892E), goldLight, Color(0xFFB8892E)],
  );

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: teal,
      primary: teal,
      secondary: gold,
      tertiary: emerald,
      surface: ivory,
      brightness: Brightness.light,
    );
    return _base(scheme).copyWith(scaffoldBackgroundColor: cream);
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: teal,
      primary: leaf,
      secondary: goldLight,
      tertiary: leaf,
      surface: const Color(0xFF10201E),
      brightness: Brightness.dark,
    );
    return _base(scheme).copyWith(scaffoldBackgroundColor: const Color(0xFF0A1716));
  }

  static ThemeData _base(ColorScheme scheme) {
    final dark = scheme.brightness == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamilyFallback: const [
        'Noto Sans', 'Noto Sans Devanagari', 'Noto Sans Bengali',
        'Noto Nastaliq Urdu', 'Noto Sans Arabic', 'Noto Sans SC',
        'Nirmala UI', 'Segoe UI', 'Microsoft YaHei', 'Roboto',
      ],
      textTheme: TextTheme(
        displaySmall: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5, color: dark ? Colors.white : teal),
        headlineSmall: TextStyle(fontWeight: FontWeight.w800, color: dark ? Colors.white : teal),
        titleLarge: const TextStyle(fontWeight: FontWeight.w700),
        bodyLarge: const TextStyle(height: 1.5, fontSize: 15.5),
        bodyMedium: const TextStyle(height: 1.5),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: dark ? const Color(0xFF142926) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: gold.withOpacity(dark ? 0.25 : 0.35)),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: gold.withOpacity(0.45)),
        labelStyle: TextStyle(fontWeight: FontWeight.w600, color: dark ? Colors.white : teal),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? const Color(0xFF142926) : Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide(color: gold.withOpacity(0.35)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: const BorderSide(color: gold, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: teal,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: Colors.white,
      ),
    );
  }
}
