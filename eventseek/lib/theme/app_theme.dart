import 'package:flutter/material.dart';

class AppColors {
  static const bg = Color(0xFF0B0B14);
  static const card = Color(0xFF14141F);
  static const field = Color(0xFF1B1B2A);
  static const border = Color(0xFF2A2A3D);
  static const purple = Color(0xFFA78BFA);
  static const cyan = Color(0xFF22D3EE);
  static const pink = Color(0xFFEC4899);
  static const textDim = Color(0xFF9CA3AF);

  static const gradient = LinearGradient(
    colors: [purple, cyan],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );
}

class AppTheme {
  static ThemeData get dark {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.bg,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.purple,
        secondary: AppColors.cyan,
        surface: AppColors.card,
      ),
    );
  }
}