import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// منصة آلين colours, taken from the logo: royal blue, turquoise and orange.
class AlinTheme {
  // Brand
  static const blue = Color(0xFF00369A);
  static const blueDeep = Color(0xFF002A78);
  static const blueBright = Color(0xFF0A4BC0);
  static const cyan = Color(0xFF01B4CB);
  static const orange = Color(0xFFF8AB2B);
  static const onOrange = Color(0xFF3A2400);

  // Soft tints for icon tiles and chips
  static const softBlue = Color(0xFFE7EFFD);
  static const softCyan = Color(0xFFE1F6F9);
  static const softOrange = Color(0xFFFFF2DC);
  static const softPink = Color(0xFFFDE8EA);
  static const heart = Color(0xFFE0465A);
  static const success = Color(0xFF16A06B);

  // Older names kept so every screen picks up the new colours.
  static const navy = blue;
  static const gold = orange;

  static const background = Color(0xFFF3F7FE);
  static const line = Color(0xFFD6E2F5);
  static const ink = Color(0xFF0E1B33);
  static const muted = Color(0xFF5B6B85);
  static const darkBackground = Color(0xFF08111F);
  static const darkSurface = Color(0xFF111D33);
  static const darkSurface2 = Color(0xFF172742);
  static const darkLine = Color(0xFF26395A);
  static const darkInk = Color(0xFFEFF4FC);
  static const darkMuted = Color(0xFFA9B7CC);
  static const darkBlue = Color(0xFF7FB0FF);

  static ThemeData light() => _theme(Brightness.light);
  static ThemeData dark() => _theme(Brightness.dark);

  static TextTheme _text(TextTheme base) {
    try {
      return GoogleFonts.almaraiTextTheme(base);
    } catch (_) {
      return base;
    }
  }

  static ThemeData _theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final surface = dark ? darkSurface : Colors.white;
    final backgroundColor = dark ? darkBackground : background;
    final text = dark ? darkInk : ink;
    final border = dark ? darkLine : line;
    final primary = dark ? darkBlue : blue;
    final scheme = ColorScheme.fromSeed(
      seedColor: blue,
      primary: primary,
      onPrimary: dark ? const Color(0xFF04173D) : Colors.white,
      secondary: cyan,
      tertiary: orange,
      surface: surface,
      onSurface: text,
      onSurfaceVariant: dark ? darkMuted : muted,
      surfaceContainerHighest: dark ? darkSurface2 : softBlue,
      brightness: brightness,
    );
    final base = ThemeData(useMaterial3: true, brightness: brightness);
    final shape16 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: backgroundColor,
      textTheme: _text(base.textTheme).apply(bodyColor: text, displayColor: text),
      appBarTheme: AppBarTheme(
        backgroundColor: backgroundColor,
        surfaceTintColor: Colors.transparent,
        foregroundColor: text,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: _text(base.textTheme).titleLarge?.copyWith(fontWeight: FontWeight.w800, color: text, fontSize: 20),
      ),
      dividerColor: border,
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? darkSurface2 : Colors.white,
        labelStyle: TextStyle(color: dark ? darkMuted : muted),
        hintStyle: TextStyle(color: dark ? darkMuted : muted),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: primary, width: 1.6)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: scheme.onPrimary,
          elevation: 0,
          minimumSize: const Size(0, 50),
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          shape: shape16,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 46),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
          shape: shape16,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 46),
          side: BorderSide(color: border),
          shape: shape16,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: dark ? const Color(0xFF1C3A6E) : softBlue,
        side: BorderSide(color: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        labelStyle: TextStyle(color: text, fontWeight: FontWeight.w700),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: dark ? const Color(0xFF1C3A6E) : softBlue,
          selectedForegroundColor: primary,
          side: BorderSide(color: border),
          shape: shape16,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? darkSurface2 : ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: primary),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: dark ? const Color(0xFF1C3A6E) : softBlue,
      ),
    );
  }
}
