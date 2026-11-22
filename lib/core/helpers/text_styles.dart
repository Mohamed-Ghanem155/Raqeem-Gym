import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../theme/app_theme.dart';

/// مكتبة الـ TextStyles الموحّدة — responsive باستخدام ScreenUtil
/// مبنية على نفس pattern مشروع Vantage (.sp للحجم، .w/.h للمسافات)
class GymTextStyles {
  GymTextStyles._();

  // ─── White / Light (login screen & dark backgrounds) ────────────────────
  static TextStyle get heading1White => TextStyle(
        fontSize: 22.sp,
        fontWeight: FontWeight.w900,
        color: Colors.white,
        letterSpacing: 0.5,
      );

  static TextStyle get heading2White => TextStyle(
        fontSize: 18.sp,
        fontWeight: FontWeight.bold,
        color: Colors.white,
      );

  static TextStyle get subtitleGray => TextStyle(
        fontSize: 12.sp,
        color: Colors.grey.shade400,
      );

  static TextStyle get bodyWhite => TextStyle(
        fontSize: 14.sp,
        color: Colors.white,
      );

  static TextStyle get labelGray => TextStyle(
        fontSize: 13.sp,
        color: Colors.grey.shade400,
      );

  static TextStyle get tabSelected => TextStyle(
        fontSize: 12.sp,
        color: Colors.white,
        fontWeight: FontWeight.bold,
      );

  static TextStyle get tabUnselected => TextStyle(
        fontSize: 12.sp,
        color: Colors.grey.shade400,
        fontWeight: FontWeight.w600,
      );

  static TextStyle get pinKeypadDigit => TextStyle(
        fontSize: 18.sp,
        fontWeight: FontWeight.bold,
        color: Colors.white,
      );

  static TextStyle get buttonLabel => TextStyle(
        fontSize: 15.sp,
        fontWeight: FontWeight.bold,
        color: Colors.white,
      );

  static TextStyle get securityFooter => TextStyle(
        fontSize: 11.sp,
        color: Colors.white38,
      );

  // ─── Dark / App (light theme, desktop) ───────────────────────────────────
  static TextStyle get heading1Dark => TextStyle(
        fontSize: 22.sp,
        fontWeight: FontWeight.w900,
        color: AppTheme.textColor,
      );

  static TextStyle get bodyDark => TextStyle(
        fontSize: 14.sp,
        color: AppTheme.textColor,
      );

  static TextStyle get bodySecondary => TextStyle(
        fontSize: 13.sp,
        color: AppTheme.textLightColor,
      );
}
