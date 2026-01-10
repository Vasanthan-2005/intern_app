// theme/app_theme.dart
import 'package:flutter/material.dart';

class AppTheme {
  // Medical-grade color palette - neutral, professional, clinical
  // Muted teal accent (desaturated, professional)
  static const Color accentTeal = Color(0xFF5A9B8F);
  static const Color accentTealLight = Color(0xFF7AB5A8);
  
  // Neutral dark greys (charcoal, slate, graphite)
  static const Color darkBackground = Color(0xFF0F1419); // Deep charcoal
  static const Color darkSurface = Color(0xFF1A1F26); // Slate
  static const Color darkSurfaceVariant = Color(0xFF252B33); // Graphite
  static const Color darkSurfaceElevated = Color(0xFF2D343C);
  
  // Text colors - high contrast but not harsh
  static const Color darkOnSurface = Color(0xFFE8EAED); // Soft white
  static const Color darkOnSurfaceVariant = Color(0xFF9AA0A6); // Muted grey
  static const Color darkOnSurfaceMuted = Color(0xFF6B7378); // Very muted

  static ThemeData dark = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: 'Roboto', // Professional sans-serif
    colorScheme: ColorScheme.dark(
      primary: accentTeal, // Muted teal for key metrics
      secondary: accentTealLight, // Lighter teal for secondary actions
      tertiary: darkOnSurfaceVariant, // Neutral for tertiary elements
      surface: darkSurface,
      surfaceVariant: darkSurfaceVariant,
      background: darkBackground,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: darkOnSurface,
      onSurfaceVariant: darkOnSurfaceVariant,
      onBackground: darkOnSurface,
      error: const Color(0xFFB3261E), // Medical red (muted)
      onError: Colors.white,
    ),
    scaffoldBackgroundColor: darkBackground,
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)), // Minimal rounding
      color: darkSurface,
      shadowColor: Colors.transparent, // No shadows
      margin: const EdgeInsets.symmetric(horizontal: 0, vertical: 8),
    ),
    textTheme: const TextTheme(
      displayLarge: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w600, // Semibold, not bold
          color: darkOnSurface,
          letterSpacing: -0.2),
      displayMedium: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w600,
          color: darkOnSurface,
          letterSpacing: -0.2),
      displaySmall: TextStyle(
          fontSize: 20, fontWeight: FontWeight.w600, color: darkOnSurface),
      titleLarge: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w500, // Medium weight
          color: darkOnSurface,
          letterSpacing: 0),
      titleMedium: TextStyle(
          fontSize: 16, fontWeight: FontWeight.w500, color: darkOnSurface),
      titleSmall: TextStyle(
          fontSize: 14, fontWeight: FontWeight.w500, color: darkOnSurface),
      bodyLarge: TextStyle(fontSize: 15, color: darkOnSurface, height: 1.4),
      bodyMedium:
          TextStyle(fontSize: 13, color: darkOnSurfaceVariant, height: 1.4),
      bodySmall: TextStyle(fontSize: 11, color: darkOnSurfaceMuted),
      labelLarge: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: Colors.white,
          letterSpacing: 0.2),
      labelMedium: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: darkOnSurfaceVariant),
      labelSmall: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w500,
          color: darkOnSurfaceMuted),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: darkSurfaceVariant,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6), // Minimal rounding
        borderSide: BorderSide(color: darkSurfaceElevated, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: darkSurfaceElevated, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: accentTeal, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: Color(0xFFB3261E), width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: Color(0xFFB3261E), width: 1.5),
      ),
      hintStyle: TextStyle(color: darkOnSurfaceMuted),
      labelStyle: TextStyle(color: darkOnSurfaceVariant, fontSize: 13),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: accentTeal,
        foregroundColor: Colors.white,
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        textStyle: const TextStyle(
            fontSize: 14, fontWeight: FontWeight.w500, letterSpacing: 0.2),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: darkSurfaceElevated,
      contentTextStyle: const TextStyle(color: darkOnSurface, fontSize: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      elevation: 0,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: darkBackground,
      elevation: 0,
      centerTitle: false,
      iconTheme: const IconThemeData(color: darkOnSurface, size: 22),
      titleTextStyle: const TextStyle(
        color: darkOnSurface,
        fontSize: 17,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
      ),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: darkSurface,
      selectedItemColor: accentTeal,
      unselectedItemColor: darkOnSurfaceMuted,
      elevation: 0,
      type: BottomNavigationBarType.fixed,
      selectedLabelStyle:
          const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
      unselectedLabelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w400),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: MaterialStateProperty.resolveWith((states) {
        if (states.contains(MaterialState.selected)) return accentTeal;
        return darkOnSurfaceMuted;
      }),
      trackColor: MaterialStateProperty.resolveWith((states) {
        if (states.contains(MaterialState.selected))
          return accentTeal.withOpacity(0.4);
        return darkSurfaceElevated;
      }),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: darkSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      titleTextStyle: const TextStyle(
          color: darkOnSurface, fontSize: 17, fontWeight: FontWeight.w500),
      contentTextStyle: TextStyle(color: darkOnSurfaceVariant, fontSize: 13),
    ),
  );

  // Keep light theme for backward compatibility
  static ThemeData light = ThemeData(
    useMaterial3: true,
    fontFamily: 'Inter',
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF6200EE),
      primary: const Color(0xFF6200EE),
      secondary: const Color(0xFF03DAC6),
      surface: Colors.white,
      background: const Color(0xFFF2F4F8),
    ),
    scaffoldBackgroundColor: const Color(0xFFF2F4F8),
    cardTheme: CardThemeData(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: Colors.white,
      shadowColor: Colors.black.withOpacity(0.1),
    ),
    textTheme: const TextTheme(
      titleLarge: TextStyle(
          fontSize: 24, fontWeight: FontWeight.bold, color: Colors.black87),
      titleMedium: TextStyle(
          fontSize: 18, fontWeight: FontWeight.w600, color: Colors.black87),
      bodyMedium: TextStyle(fontSize: 14, color: Colors.black54),
      labelLarge: TextStyle(
          fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF6200EE), width: 2),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF6200EE),
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Color(0xFF323232),
      contentTextStyle: TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8))),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: Colors.black87),
      titleTextStyle: TextStyle(
          color: Colors.black87, fontSize: 20, fontWeight: FontWeight.bold),
    ),
  );
}
