import 'package:flutter/material.dart';
import '../utils/app_fonts.dart';
import 'mobile_theme.dart';

class AppTheme {
  // يُضبط بـ --dart-define=MOBILE_THEME=true في بناء الموبايل فقط.
  // الديسكتوب يستخدم القيم الأصلية حرفيًا (الافتراضي false) — ما اتغيرش.
  static const bool _mobile = bool.fromEnvironment('MOBILE_THEME');

  // الألوان العصرية الفاخرة (Elite SaaS Palette)
  static const Color primaryColor =
      _mobile ? MobileTheme.primary : Color(0xFF0F172A);
  static const Color accentColor =
      _mobile ? MobileTheme.primary : Color(0xFF2563EB);
  static const Color secondaryColor = Color(0xFF10B981); // أخضر للنجاح
  static const Color backgroundColor =
      _mobile ? MobileTheme.background : Color(0xFFF1F5F9);
  static const Color surfaceColor =
      _mobile ? MobileTheme.surface : Colors.white;
  static const Color textColor =
      _mobile ? MobileTheme.text : Color(0xFF1E293B);
  static const Color textLightColor =
      _mobile ? MobileTheme.textMuted : Color(0xFF64748B);

  // تدرجات مشتقة من نفس الباليت.
  static const Color accentDark =
      _mobile ? MobileTheme.accent : Color(0xFF1E40AF);
  static const Color accentSoft =
      _mobile ? Color(0xFFFED7AA) : Color(0xFFDBEAFE);
  static const Color sidebarBottom =
      _mobile ? MobileTheme.accent : Color(0xFF1E3A8A);

  static const LinearGradient sidebarGradient = _mobile
      ? LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [MobileTheme.accent, MobileTheme.background],
        )
      : LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF0F172A), Color(0xFF1E3A8A)],
        );

  static const LinearGradient accentGradient = _mobile
      ? MobileTheme.gradient
      : LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFF2563EB), Color(0xFF4F46E5)],
        );

  static ThemeData get lightTheme {
    final baseTextTheme = ThemeData.light(useMaterial3: true).textTheme;

    return ThemeData(
      useMaterial3: true,
      fontFamily: AppFonts.family,
      colorScheme: ColorScheme.fromSeed(
        seedColor: accentColor,
        surface: backgroundColor,
        primary: accentColor,
        secondary: secondaryColor,
      ),
      scaffoldBackgroundColor: backgroundColor,
      textTheme: baseTextTheme.apply(
        fontFamily: AppFonts.family,
        bodyColor: textColor,
        displayColor: textColor,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: textColor),
      ),
      cardTheme: const CardThemeData(
        color: surfaceColor,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(24)), // حواف دائرية قوية وعصرية
        ),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStateProperty.resolveWith((states) => Colors.transparent),
        dataRowColor: WidgetStateProperty.resolveWith((states) => Colors.transparent),
        headingTextStyle: AppFonts.bold(fontSize: 13, color: textLightColor),
        dataTextStyle: AppFonts.semiBold(fontSize: 14, color: textColor),
        dividerThickness: 0, // إخفاء خطوط الجدول بالكامل
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none, // بدون حواف افتراضية
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: accentColor, width: 2),
        ),
        labelStyle: AppFonts.semiBold(color: textLightColor),
        hintStyle: AppFonts.regular(color: const Color(0xFFCBD5E1)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accentColor,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: AppFonts.bold(fontSize: 16),
          elevation: 0,
        ),
      ),
    );
  }
}
