import 'package:flutter/material.dart';

/// خطوط التطبيق العربية.
///
/// خط **Cairo** مضمَّن محلياً في `assets/fonts/` (رخصة SIL Open Font License 1.1)،
/// لذلك لا يتم تنزيل أي خط من الإنترنت أثناء التشغيل — وهو أمر ضروري
/// لأن التطبيق يعمل Offline على أجهزة الجيم.
class AppFonts {
  /// اسم عائلة الخط كما هو مُعرَّف في pubspec.yaml
  static const String family = 'Cairo';

  /// نمط نص بخط Cairo مع أوزان مدعومة (400 / 600 / 700).
  static TextStyle cairo({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? letterSpacing,
    double? height,
    TextDecoration? decoration,
  }) {
    return TextStyle(
      fontFamily: family,
      fontSize: fontSize,
      fontWeight: fontWeight ?? FontWeight.w400,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
      decoration: decoration,
    );
  }

  /// نص عادي بخط Cairo (400).
  static TextStyle regular({
    double? fontSize,
    Color? color,
    FontWeight? fontWeight,
  }) =>
      cairo(fontSize: fontSize, fontWeight: fontWeight, color: color);

  /// نص بوزن شبه عريض (600).
  static TextStyle semiBold({double? fontSize, Color? color}) =>
      cairo(fontSize: fontSize, fontWeight: FontWeight.w600, color: color);

  /// نص عريض (700).
  static TextStyle bold({double? fontSize, Color? color}) =>
      cairo(fontSize: fontSize, fontWeight: FontWeight.w700, color: color);
}
