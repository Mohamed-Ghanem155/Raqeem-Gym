import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'platform_utils.dart';

/// Helper مركزي لتبسيط القيم التكيفية (Responsive) بين الموبايل وسطح المكتب.
/// على الموبايل: يستعمل ScreenUtil (.sp, .w, .h, .r).
/// على الديسكتوب: يستعمل قيم ثابتة محددة حتى لا يتأثر شكل البرنامج إطلاقاً.
class R {
  R._();

  /// فحص هل الواجهة تعمل على شاشة هاتف / منصة هاتف
  static bool isMobile(BuildContext context) {
    if (PlatformUtils.isMobile) return true;
    return MediaQuery.sizeOf(context).width < 650;
  }

  /// فحص هل العرض لوحي أو متوسط
  static bool isTablet(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width >= 650 && width < 1024;
  }

  // ─── مقاسات الخطوط (Typography) ───
  static double h1(bool isMob) => isMob ? 20.sp : 20.0;
  static double h2(bool isMob) => isMob ? 17.sp : 17.0;
  static double title(bool isMob) => isMob ? 15.sp : 15.0;
  static double body(bool isMob) => isMob ? 13.sp : 13.0;
  static double caption(bool isMob) => isMob ? 11.sp : 11.0;
  static double micro(bool isMob) => isMob ? 9.5.sp : 10.0;

  // ─── المسافات والهوامش (Spacing & Padding) ───
  static double pad(bool isMob) => isMob ? 14.w : 16.0;
  static double padH(bool isMob) => isMob ? 14.w : 20.0;
  static double padV(bool isMob) => isMob ? 12.h : 16.0;
  static double gap(bool isMob) => isMob ? 10.h : 12.0;
  static double gapL(bool isMob) => isMob ? 16.h : 20.0;

  // ─── الحواف الدائرية (Border Radius) ───
  static double radius(bool isMob) => isMob ? 14.r : 16.0;
  static double radiusL(bool isMob) => isMob ? 20.r : 24.0;

  // ─── كروت ونماذج ───
  static double iconSize(bool isMob) => isMob ? 20.r : 22.0;
}
