import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// أدوات كشف المنصة — تعمل على كل المنصات بدون استيراد dart:io
/// (حتى لا تنكسر نسخة الويب مستقبلاً).
class PlatformUtils {
  PlatformUtils._();

  /// منصات سطح المكتب: Windows / Linux / macOS
  static bool get isDesktop =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.macOS);

  /// منصات الموبايل: Android / iOS
  static bool get isMobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// iPhone / iPad — مهم للفتح المباشر لملفات التصدير والنسخ الاحتياطي.
  static bool get isIOS =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// هل نستخدم تخطيط الموبايل المضغوط؟
  /// يعتمد على عرض الشاشة أيضاً حتى تعمل الأجهزة اللوحية والنوافذ الصغيرة
  /// على سطح المكتب بنفس التخطيط المريح.
  static bool useCompactLayout(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 900;

  /// عرض مناسب لحوار: يأخذ القيمة الأصلية على الشاشات الواسعة،
  /// ويُقيَّد بعرض الشاشة (ناقص هوامش) على الموبايل.
  ///
  /// ملاحظة مهمة: `AlertDialog` يحجز 40dp أفقياً من كل جهة (insetPadding)
  /// بالإضافة إلى 24dp padding لكل من العنوان والمحتوى = 128dp إجمالاً.
  /// لذلك عرض المحتوى يجب ألا يتجاوز `width - 128` وإلا انفجر الـ RenderFlex
  /// وظهر تداخل بين عناصر الحوار على شاشات الموبايل.
  static double dialogWidth(BuildContext context, double preferred) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= preferred + 48) return preferred;
    return (width - 128).clamp(200.0, preferred);
  }

  /// ارتفاع مناسب لمحتوى حوار: يُقيَّد بـ 60% من ارتفاع الشاشة على الموبايل
  /// حتى لا يخرج المحتوى أو أزرار الحوار خارج الشاشة.
  static double dialogHeight(BuildContext context, double preferred) {
    final height = MediaQuery.sizeOf(context).height;
    final maxHeight = height * 0.6;
    return preferred > maxHeight ? maxHeight : preferred;
  }
}
