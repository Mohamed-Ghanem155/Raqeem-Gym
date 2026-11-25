import 'package:flutter/material.dart';

/// ألوان واجهة الموبايل فقط. لا تُستخدم في نسخة الديسكتوب أبدًا.
class MobileTheme {
  static const Color background = Color(0xFF0B1220);
  static const Color surface = Color(0xFF131C2E);
  static const Color primary = Color(0xFFF97316); // برتقالي
  static const Color accent = Color(0xFFEF4444); // أحمر
  static const Color text = Color(0xFFE8EFF9);
  static const Color textMuted = Color(0xFF9FB0C8);

  static const LinearGradient gradient = LinearGradient(
    colors: [accent, primary],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static ThemeData get theme => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.dark,
          primary: primary,
          onPrimary: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: surface,
          foregroundColor: text,
          elevation: 0,
        ),
      );
}
