import 'package:flutter/material.dart';
import '../utils/app_fonts.dart';

class AppTheme {
  // الألوان العصرية الفاخرة (Elite SaaS Palette)
  static const Color primaryColor = Color(0xFF0F172A); // كحلي عميق جداً (Slate 900) - للسايدبار والعناوين
  static const Color accentColor = Color(0xFF2563EB); // أزرق ساطع للأزرار والأكشن (Blue 600)
  static const Color secondaryColor = Color(0xFF10B981); // أخضر زمردي للنجاح والنمو
  static const Color backgroundColor = Color(0xFFF1F5F9); // رمادي بارد فاتح جداً لخلفية النظام
  static const Color surfaceColor = Colors.white; // كروت بيضاء نقية
  static const Color textColor = Color(0xFF1E293B); // نصوص داكنة
  static const Color textLightColor = Color(0xFF64748B); // نصوص ثانوية

  // تدرجات مشتقة من نفس الباليت: أزرق أساسي + نيلي داكن + أخضر للنجاح.
  static const Color accentDark = Color(0xFF1E40AF);
  static const Color accentSoft = Color(0xFFDBEAFE);
  static const Color sidebarBottom = Color(0xFF1E3A8A);
  static const LinearGradient sidebarGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [primaryColor, sidebarBottom],
  );
  static const LinearGradient accentGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [accentColor, Color(0xFF4F46E5)],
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
