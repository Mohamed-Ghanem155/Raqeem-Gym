import 'dart:io';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

/// يُصلح مقاس التخطيط على الشاشات التي لا يطابق فيها محرك Flutter
/// مقاس النافذة الفعلي (شاشات بمقياس DPI ≠ 100%).
///
/// الخلفية: عند بعض إعدادات Windows، إضافة `window_manager` تضبط حجم طبقة
/// Flutter بالبكسل المادي بينما يرسم المحرك المشهد بمقياس DPI ⇒ يصبح
/// التخطيط أعرض من النافذة ويُقتطع الطرف الأيمن (زرارا النافذة، عمود
/// الإجراءات في الجداول، ...).
///
/// الحل: نقيس مقاس النافذة الفعلي ومقاس التخطيط، ثم — إن كانا مختلفين
/// بمعامل DPI — نُقيّد التخطيط بالعرض المرئي الصحيح.
class ViewportFixer {
  static Size? _windowPhysical;
  static bool _checked = false;

  /// يُستدعى مرة عند الإقلام: يقرأ المقاس الفعلي للنافذة بالبكسل المادي.
  static Future<void> detect() async {
    if (_checked) return;
    _checked = true;
    try {
      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        final size = await windowManager.getSize();
        if (size.width > 0 && size.height > 0) {
          _windowPhysical = size;
        }
      }
    } catch (e) {
      debugPrint('[ViewportFixer] detect failed: $e');
    }
  }

  /// يحسب المقاس المرئي الصحيح (بالبكسل المنطقي) حسب contexte التطبيق.
  static Size visibleSize(BuildContext context) {
    final mq = MediaQuery.of(context);
    final size = mq.size;
    final dpr = mq.devicePixelRatio;
    final physical = _windowPhysical;

    if (physical == null || dpr <= 0.1 || dpr > 4) return size;

    // الحالة الطبيعية: مقاس التخطيط = المقاس المنطقي للنافذة ⇒ لا تعديل
    final layoutMatchesLogical = (size.width - physical.width / dpr).abs() < 2;
    if (layoutMatchesLogical) return size;

    // متوقف: مقاس التخطيط = المقاس المادي ⇒ نُقيّده بالعرض المرئي
    final visibleWidth = physical.width / dpr;
    final visibleHeight = physical.height / dpr;
    return Size(
      visibleWidth.clamp(200.0, size.width),
      visibleHeight.clamp(200.0, size.height),
    );
  }

  /// هل يحتاج التطبيق إلى تصحيح المقاس؟
  static bool needsFix(BuildContext context) {
    final mq = MediaQuery.of(context);
    final physical = _windowPhysical;
    if (physical == null) return false;
    final dpr = mq.devicePixelRatio;
    if (dpr <= 0.1 || dpr > 4) return false;
    return (mq.size.width - physical.width / dpr).abs() >= 2;
  }
}
