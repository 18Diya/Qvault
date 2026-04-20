import 'package:flutter/material.dart';

final ThemeData qvaultTheme = ThemeData(
  useMaterial3: true,
  brightness: Brightness.light,
  scaffoldBackgroundColor: const Color(0xFFF9FAFB),
  primaryColor: const Color(0xFF111827),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFD1D5DB)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFF6366F1), width: 2),
    ),
  ),
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: const Color(0xFF111827),
      foregroundColor: Colors.white,
      textStyle: const TextStyle(fontWeight: FontWeight.w600),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      elevation: 2,
    ),
  ),
  cardTheme: CardTheme(
    color: Colors.white,
    shadowColor: Colors.black12,
    elevation: 3,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    ),
    margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: Colors.white,
    foregroundColor: Colors.black,
    elevation: 1,
  ),
);

final ThemeData qvaultDarkTheme = ThemeData(
  useMaterial3: true,
  brightness: Brightness.dark,
  scaffoldBackgroundColor: const Color(0xFF121212),
  primaryColor: const Color(0xFF9FA8DA),
  colorScheme: const ColorScheme.dark(
    primary: Color(0xFF9FA8DA),
    surface: Color(0xFF1A1A1A),
    onSurface: Colors.white,
    onPrimary: Colors.white,
    background: Color(0xFF121212),
    onBackground: Colors.white,
    surfaceVariant: Color(0xFF1A1A1A),
    onSurfaceVariant: Colors.white,
    // Force container colors
    primaryContainer: Color(0xFF1A1A1A),
    secondaryContainer: Color(0xFF1A1A1A),
    tertiaryContainer: Color(0xFF1A1A1A),
  ),
  textTheme: const TextTheme(
    bodyLarge: TextStyle(color: Colors.white, fontSize: 16),
    bodyMedium: TextStyle(color: Colors.white, fontSize: 14),
    bodySmall: TextStyle(color: Colors.white, fontSize: 12),
    titleLarge: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600),
    titleMedium: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w500),
    titleSmall: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500),
    headlineMedium: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
    headlineSmall: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
    labelLarge: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500),
    labelMedium: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
    labelSmall: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: const Color(0xFF2D2D2D),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFF374151)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFF818CF8), width: 2),
    ),
    labelStyle: const TextStyle(color: Colors.white),
    hintStyle: const TextStyle(color: Colors.white70),
  ),
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: const Color(0xFF374151),
      foregroundColor: Colors.white,
      textStyle: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    ),
  ),
  cardTheme: CardTheme(
    color: const Color(0xFF1A1A1A),
    shadowColor: Colors.black45,
    elevation: 2,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    ),
    margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: Color(0xFF121212),
    foregroundColor: Colors.white,
    elevation: 1,
    titleTextStyle: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600),
  ),
  // Force other colors
  dividerColor: Colors.grey.shade600,
  dialogBackgroundColor: const Color(0xFF1A1A1A),
  canvasColor: const Color(0xFF1A1A1A),
);