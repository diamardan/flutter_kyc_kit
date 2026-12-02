import 'package:flutter/material.dart';

class IdentityVerificationTheme {
  const IdentityVerificationTheme({
    this.primaryColor = const Color(0xFF2457D6),
    this.backgroundColor = Colors.white,
    this.foregroundColor = const Color(0xFF172033),
    this.mutedColor = const Color(0xFF667085),
    this.successColor = const Color(0xFF16865B),
    this.errorColor = const Color(0xFFB42318),
    this.borderRadius = 20,
  });

  final Color primaryColor;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color mutedColor;
  final Color successColor;
  final Color errorColor;
  final double borderRadius;

  ThemeData toThemeData() => ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: backgroundColor,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryColor,
          surface: backgroundColor,
        ),
        cardTheme: CardThemeData(
          color: backgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
        ),
      );
}
