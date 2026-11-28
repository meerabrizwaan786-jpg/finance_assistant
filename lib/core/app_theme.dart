import 'package:flutter/material.dart';

class AppColors {
  static const primary = Color(0xFF6C3CE9); // violet
  static const dark = Color(0xFF3B1E8F);
  static const light = Color(0xFFEEE8FF);
  static const background = Color(0xFFF6F5FB);
  static const accent = Color(0xFFFF7A3D); // orange
  static const blue = Color(0xFF4F7BFF);
  static const navBar = Color(0xFF1F1B2E);
  static const income = Color(0xFF2E7D32);
  static const expense = Color(0xFFC62828);
  static const warning = Color(0xFFEF6C00);
}

/// Colours that change between light and dark mode.
extension AppThemeColors on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get softBg => isDark ? const Color(0xFF2B2440) : AppColors.light;
  Color get strongText => isDark ? const Color(0xFFCDBBFF) : AppColors.dark;
  Color get navBarColor => isDark ? const Color(0xFF2A2640) : AppColors.navBar;
}

class AppTheme {
  static ThemeData get lightTheme => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
        ),
        scaffoldBackgroundColor: AppColors.background,
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.dark,
          elevation: 0,
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFECEAF3)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );

  static ThemeData get darkTheme => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.dark,
        ),
        appBarTheme: const AppBarTheme(elevation: 0),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
}
