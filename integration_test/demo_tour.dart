import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/features/dashboard/presentation/widgets/morning_brief_dialog.dart';
import 'package:gym/features/pos/presentation/widgets/product_card_widget.dart';
import 'package:gym/main.dart' as app;

/// جولة إعلانية: تفتح التطبيق على نسخة مؤقتة من قاعدة البيانات وتنفّذ كل
/// العمليات الحقيقية (إضافة عضو، حضور، تجديد، معاملة، بيع POS، خروج) بإيقاع
/// بطيء، مع التقاط فريم متصل من داخل Flutter نفسه (RepaintBoundary.toImage)
/// لتجميع الفريمات لاحقاً في فيديو ترويجي.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // مجلد الفريمات — نمسح القديم في كل تشغيل.
  final framesDir = Directory(r'G:\gym\promo_frames');
  if (framesDir.existsSync()) framesDir.deleteSync(recursive: true);
  framesDir.createSync(recursive: true);
  var frameNo = 0;
  var frameDims = 'unknown';

  /// لقطة من الـ RepaintBoundary الخارجية — بتلتقط كل ما يرسمه Flutter
  /// (الـ sidebar وشريط العنوان والشاشات) بدقة كاملة.
  Future<void> snap() async {
    try {
      final boundary = app.appRepaintKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary != null) {
        final image = await boundary.toImage(pixelRatio: 1.25);
        final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        final w = image.width;
        final h = image.height;
        image.dispose();
        frameDims = '${w}x$h';
        if (byteData != null) {
          frameNo++;
          final f = File(
            '${framesDir.path}${Platform.pathSeparator}f_${frameNo.toString().padLeft(5, '0')}.rgba',
          );
          await f.writeAsBytes(byteData.buffer.asUint8List());
        }
      }
    } catch (e) {
      debugPrint('[PROMO] snap issue: $e');
    }
  }

  /// تثبيت واقعي: يضخّ فرامات طوال مدة الانتظار الحقيقية،
  /// ويلتقط فريم من داخل التطبيق كل ~130ms تقريباً.
  Future<void> hold(WidgetTester tester, int ms) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 50));
      await snap();
    }
  }

  Future<void> pumpUntil(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 45),
    String? reason,
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 250));
      if (finder.evaluate().isNotEmpty) return;
    }
    fail('انتهت المهلة أثناء انتظار: ${reason ?? finder}');
  }

  /// كتابة حرفاً بحرف — يظهر في الفيديو كأن هناك من يكتب فعلاً.
  /// enterText يمنح الحقل التركيز برمجياً، فلا نحتاج ضغطة فيزيائية قد تخفق
  /// إذا كان حوار ما لا يزال في أنيميشن الدخول فوق الحقل.
  Future<void> typeInto(
    WidgetTester tester,
    Finder field,
    String text, {
    int perCharMs = 70,
  }) async {
    await tester.enterText(field, '');
    await tester.pump(const Duration(milliseconds: 250));
    final buffer = StringBuffer();
    for (final ch in text.split('')) {
      buffer.write(ch);
      await tester.enterText(field, buffer.toString());
      await hold(tester, perCharMs);
    }
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<void> goTab(WidgetTester tester, String label) async {
    final item = find.text(label);
    await tester.scrollUntilVisible(
      item,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.ensureVisible(item);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(item);
    await tester.pump(const Duration(milliseconds: 900));
  }

  Future<void> escape(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('جولة تصوير الإعلان — العمليات الحقيقية', (tester) async {
    // ── نسخة مؤقتة من قاعدة البيانات — لا نلمس بيانات المستخدم الحقيقية ──
    final srcPath = Platform.environment['GYM_DB_SOURCE'];
    if (srcPath == null || srcPath.isEmpty) return;
    final src = File(srcPath);
    expect(src.existsSync(), isTrue, reason: 'قاعدة بيانات المستخدم غير موجودة');
    final tempDir = Directory.systemTemp.createTempSync('gym_promo_video_');
    final dst = File('${tempDir.path}${Platform.pathSeparator}gym_database.db');
    src.copySync(dst.path);
    DatabaseHelper.pathOverride = dst.path;
    MorningBriefDialog.hasShownToday = true;

    app.main();
    await pumpUntil(tester, find.text('1'),
        timeout: const Duration(seconds: 90), reason: 'شاشة تسجيل الدخول');

    // ── افتتاحية: شاشة الدخول تظهر بوضوح ثم نكتب الـ PIN ──────────────────
    await hold(tester, 2500);
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('1'));
      await hold(tester, 450);
    }
    await pumpUntil(tester, find.text('لوحة التحكم'),
        timeout: const Duration(seconds: 45), reason: 'الدخول للرئيسية');

    if (find.text('بدء العمل اليومي 🚀').evaluate().isNotEmpty) {
      await tester.tap(find.text('بدء العمل اليومي 🚀'));
      await tester.pump(const Duration(milliseconds: 600));
    }

    // ── لوحة التحكم: نجوم المشهد (الشخصية + الإيرادات) ────────────────────
    await pumpUntil(tester, find.text('إيرادات اليوم'), reason: 'لوحة التحكم');
    await hold(tester, 3500);

    // ── 1) إضافة عضو جديد بالكتابة الحية ──────────────────────────────────
    await goTab(tester, 'الأعضاء');
    await pumpUntil(tester, find.textContaining('الأعضاء ('), reason: 'صفحة الأعضاء');
    await hold(tester, 1500);

    await tester.tap(find.text('إضافة عضو جديد'));
    await pumpUntil(tester, find.text('حفظ وإضافة'),
        timeout: const Duration(seconds: 20), reason: 'نافذة إضافة عضو');
    await hold(tester, 1200);

    try {
      await typeInto(tester, find.byType(TextField).at(0), 'AHMED01');
      await typeInto(tester, find.byType(TextField).at(1), 'أحمد محمد علي');
      await typeInto(tester, find.byType(TextField).at(2), '01012345678');
      await hold(tester, 700);
      await tester.tap(find.text('حفظ وإضافة'));
      await pumpUntil(tester, find.textContaining('أحمد محمد'),
          timeout: const Duration(seconds: 25), reason: 'حفظ العضو الجديد');
      await hold(tester, 2000);
    } catch (e) {
      debugPrint('[PROMO] add member step issue: $e');
      await escape(tester);
    }

    // ── 2) تسجيل حضور عضو ─────────────────────────────────────────────────
    try {
      await goTab(tester, 'الحضور');
      await pumpUntil(tester, find.text('سجل الحضور اليومي'), reason: 'صفحة الحضور');
      await hold(tester, 1200);
      final attendanceInput = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText?.toString() == 'كود العضو أو رقم الهاتف',
      );
      await typeInto(tester, attendanceInput, '1001', perCharMs: 90);
      await hold(tester, 500);
      await tester.tap(find.text('تسجيل حضور'));
      await hold(tester, 2200);
    } catch (e) {
      debugPrint('[PROMO] attendance step issue: $e');
      await escape(tester);
    }

    // ── 3) تجديد اشتراك فعلي ──────────────────────────────────────────────
    try {
      await goTab(tester, 'الاشتراكات');
      await pumpUntil(tester, find.text('الاشتراكات الحالية'), reason: 'صفحة الاشتراكات');
      await hold(tester, 1500);
      await tester.tap(find.text('تجديد').first);
      await pumpUntil(tester, find.text('تأكيد التجديد'),
          timeout: const Duration(seconds: 20), reason: 'نافذة التجديد');
      await hold(tester, 1500);
      await tester.tap(find.text('تأكيد التجديد'));
      await hold(tester, 2200);
    } catch (e) {
      debugPrint('[PROMO] renew step issue: $e');
      await escape(tester);
    }

    // ── 4) معاملة مالية في الخزينة ────────────────────────────────────────
    try {
      await goTab(tester, 'المدفوعات');
      await pumpUntil(tester, find.text('المدفوعات والخزينة'), reason: 'صفحة المدفوعات');
      await hold(tester, 1200);
      await tester.tap(find.text('إضافة معاملة'));
      await pumpUntil(tester, find.text('إضافة معاملة مالية'),
          timeout: const Duration(seconds: 20), reason: 'نافذة معاملة');
      await hold(tester, 900);
      await typeInto(tester, find.byType(TextField).at(0), 'بيع اشتراك شهري');
      await typeInto(tester, find.byType(TextField).at(1), '300');
      await hold(tester, 500);
      await tester.tap(find.text('حفظ'));
      await pumpUntil(tester, find.textContaining('بيع اشتراك شهري'),
          timeout: const Duration(seconds: 25), reason: 'حفظ المعاملة');
      await hold(tester, 1800);
      await escape(tester);
    } catch (e) {
      debugPrint('[PROMO] payment step issue: $e');
      await escape(tester);
    }

    // ── 5) عملية بيع كاملة في الكاشير POS ─────────────────────────────────
    try {
      await tester.sendKeyEvent(LogicalKeyboardKey.f4);
      await tester.pump(const Duration(milliseconds: 900));
      await pumpUntil(tester, find.text('شاشة البيع السريع ⚡'), reason: 'صفحة POS');
      await hold(tester, 1500);

      final productCard = find.byType(ProductCardWidget).first;
      await tester.tap(productCard);
      await hold(tester, 1000);

      // ربط البيع بعميل — شريحة الشخص في رأس السلة
      try {
        final personChip = find.byIcon(Icons.person_outline_rounded);
        if (personChip.evaluate().isNotEmpty) {
          await tester.tap(personChip.first);
          await pumpUntil(
            tester,
            find.text('عميل زائر (غير مسجل)'),
            timeout: const Duration(seconds: 15),
            reason: 'نافذة اختيار العميل',
          );
          await hold(tester, 900);
          await tester.tap(find.text('عميل زائر (غير مسجل)'));
          await hold(tester, 900);
        }
      } catch (e) {
        debugPrint('[PROMO] customer picker issue: $e');
      }

      await tester.tap(find.text('دفع سريع ⚡'));
      await pumpUntil(
        tester,
        find.textContaining('تم إتمام عملية البيع'),
        timeout: const Duration(seconds: 25),
        reason: 'إتمام البيع',
      );
      await hold(tester, 2600);
      await escape(tester);
    } catch (e) {
      debugPrint('[PROMO] pos step issue: $e');
      await escape(tester);
    }

    // ── 6) ذكاء الأعمال BI ────────────────────────────────────────────────
    try {
      await goTab(tester, 'ذكاء الأعمال BI 🚀');
      await pumpUntil(tester, find.textContaining('مركز ذكاء الأعمال والنمو'),
          reason: 'صفحة BI');
      await hold(tester, 3000);
    } catch (e) {
      debugPrint('[PROMO] bi step issue: $e');
    }

    // ── 7) الأتمتة و CRM ──────────────────────────────────────────────────
    try {
      await goTab(tester, 'الأتمتة و CRM 🤖');
      await tester.pump(const Duration(milliseconds: 1200));
      await hold(tester, 2200);
    } catch (e) {
      debugPrint('[PROMO] crm step issue: $e');
    }

    // ── ختام: تسجيل الخروج ورجوع شاشة الدخول ─────────────────────────────
    try {
      await tester.tap(find.byIcon(Icons.logout));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.tap(find.text('تأكيد الخروج'));
      await pumpUntil(tester, find.text('1'),
          timeout: const Duration(seconds: 20), reason: 'رجوع لشاشة الدخول');
      await hold(tester, 2500);
    } catch (e) {
      debugPrint('[PROMO] logout step issue: $e');
    }

    debugPrint('[PROMO] frame dims: $frameDims');
    debugPrint('[PROMO] TOUR COMPLETE');
  });
}
