import 'package:flutter/material.dart';

class AppColors {
  static const primary = Color(0xFF64748B); // slate (#64748b)
  static const dark = Color(0xFF334155); // slate 700
  static const light = Color(0xFFF1F5F9); // slate 100
  static const background = Color(0xFFF8FAFC); // slate 50
  static const accent = Color(0xFFFF7A3D); // orange
  static const blue = Color(0xFF1E293B); // slate 800, second gradient colour
  static const navBar = Color(0xFF0F172A); // slate 900
  static const income = Color(0xFF2E7D32);
  static const expense = Color(0xFFC62828);
  static const warning = Color(0xFFEF6C00);
}

/// Colours that change between light and dark mode.
extension AppThemeColors on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get softBg => isDark ? const Color(0xFF1E293B) : AppColors.light;
  Color get strongText => isDark ? const Color(0xFFCBD5E1) : AppColors.dark;
  Color get navBarColor => isDark ? const Color(0xFF1E293B) : AppColors.navBar;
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
            side: const BorderSide(color: Color(0xFFE2E8F0)),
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
