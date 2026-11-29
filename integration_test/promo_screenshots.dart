import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OffsetLayer;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/features/dashboard/presentation/widgets/morning_brief_dialog.dart';
import 'package:gym/main.dart' as app;

/// جولة تصوير إعلاني: تفتح التطبيق على نسخة مؤقتة من قاعدة البيانات،
/// تمر على كل الشاشات المهمة وتحفظ لقطة PNG لكل واحدة في مجلد promo_shots.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> shoot(WidgetTester tester, String name) async {
    // مهلة تسمح بأنيميشن الدخول والعدّادات توصل لحالتها النهائية.
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    try {
      final renderView = binding.renderViews.first;
      final layer = renderView.debugLayer;
      if (layer is OffsetLayer) {
        final size = renderView.size;
        final image = await layer.toImage(Offset.zero & size);
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        if (byteData != null) {
          final dir = Directory(r'G:\gym\promo_shots');
          if (!dir.existsSync()) dir.createSync(recursive: true);
          final file = File('${dir.path}${Platform.pathSeparator}$name.png');
          await file.writeAsBytes(byteData.buffer.asUint8List());
          debugPrint('[PROMO] saved $name.png (${byteData.lengthInBytes} bytes)');
        }
        image.dispose();
      }
    } catch (e) {
      debugPrint('[PROMO] FAILED $name: $e');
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

  testWidgets('جولة تصوير كل شاشات التطبيق للإعلان', (tester) async {
    // نسخة مؤقتة من قاعدة البيانات — لا نلمس بيانات المستخدم الحقيقية.
    final srcPath = Platform.environment['GYM_DB_SOURCE'];
    if (srcPath == null || srcPath.isEmpty) return;
    final src = File(srcPath);
    expect(src.existsSync(), isTrue, reason: 'قاعدة بيانات المستخدم غير موجودة');
    final tempDir = Directory.systemTemp.createTempSync('gym_promo_');
    final dst = File('${tempDir.path}${Platform.pathSeparator}gym_database.db');
    src.copySync(dst.path);
    DatabaseHelper.pathOverride = dst.path;

    MorningBriefDialog.hasShownToday = true;

    app.main();
    await tester.pump(const Duration(seconds: 6));

    // شاشة تسجيل الدخول (لو ظهرت) — PIN الافتراضي 1111
    final oneButton = find.text('1');
    if (oneButton.evaluate().isNotEmpty) {
      await shoot(tester, '01_login');
      for (var i = 0; i < 4; i++) {
        await tester.tap(oneButton.first);
        await tester.pump(const Duration(milliseconds: 350));
      }
      await tester.pump(const Duration(seconds: 2));
    }

    // نافذة تغيير كلمة المرور الإلزامية (إن ظهرت)
    if (find.text('تغيير كلمة المرور (إلزامي)').evaluate().isNotEmpty) {
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Test1234');
      await tester.enterText(fields.at(1), 'Test1234');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('حفظ كلمة المرور'));
      await tester.pump(const Duration(seconds: 2));
    }

    await pumpUntil(tester, find.text('لوحة التحكم'),
        timeout: const Duration(seconds: 45), reason: 'الدخول للشاشة الرئيسية');

    // التقرير الصباحي — نغلقه إن ظهر
    if (find.text('بدء العمل اليومي 🚀').evaluate().isNotEmpty) {
      await shoot(tester, '02_morning_brief');
      await tester.tap(find.text('بدء العمل اليومي 🚀'));
      await tester.pump(const Duration(milliseconds: 600));
    }

    // 1) لوحة التحكم — إيرادات اليوم + الشخصية المتحركة
    await pumpUntil(tester, find.text('إيرادات اليوم'), reason: 'لوحة التحكم');
    await shoot(tester, '03_dashboard');

    // 2) الأعضاء
    await goTab(tester, 'الأعضاء');
    await pumpUntil(tester, find.textContaining('الأعضاء ('), reason: 'صفحة الأعضاء');
    await shoot(tester, '04_members');

    // نافذة إضافة عضو (لقطة جميلة للإعلان)
    if (find.text('إضافة عضو جديد').evaluate().isNotEmpty) {
      await tester.tap(find.text('إضافة عضو جديد'));
      await tester.pump(const Duration(milliseconds: 800));
      await shoot(tester, '05_add_member');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump(const Duration(milliseconds: 500));
    }

    // 3) الحضور
    await goTab(tester, 'الحضور');
    await pumpUntil(tester, find.text('سجل الحضور اليومي'), reason: 'صفحة الحضور');
    await shoot(tester, '06_attendance');

    // 4) الاشتراكات
    await goTab(tester, 'الاشتراكات');
    await pumpUntil(tester, find.text('الاشتراكات الحالية'), reason: 'صفحة الاشتراكات');
    await shoot(tester, '07_subscriptions');

    // 5) التدريب الخاص PT
    await goTab(tester, 'التدريب الخاص PT');
    await pumpUntil(tester, find.text('التدريب الخاص وحصص المدربين (PT)'),
        reason: 'صفحة PT');
    await shoot(tester, '08_pt');

    // 6) المدفوعات
    await goTab(tester, 'المدفوعات');
    await pumpUntil(tester, find.text('المدفوعات والخزينة'), reason: 'صفحة المدفوعات');
    await shoot(tester, '09_payments');

    // 7) الكاشير POS (اختصار F4)
    await tester.sendKeyEvent(LogicalKeyboardKey.f4);
    await tester.pump(const Duration(milliseconds: 900));
    await pumpUntil(tester, find.text('شاشة البيع السريع ⚡'), reason: 'صفحة POS');
    await shoot(tester, '10_pos');

    // 8) الحصص الجماعية
    await goTab(tester, 'الحصص الجماعية 🏋️‍♂️');
    await pumpUntil(tester, find.textContaining('جدول الحصص والتمارين الجماعية'),
        reason: 'صفحة الحصص');
    await shoot(tester, '11_classes');

    // 9) الخزائن والدواليب
    await goTab(tester, 'الخزائن والدواليب 🔑');
    await pumpUntil(tester, find.textContaining('إدارة الخزائن والدواليب'),
        reason: 'صفحة الخزائن');
    await shoot(tester, '12_lockers');

    // 10) التقارير
    await goTab(tester, 'التقارير');
    await pumpUntil(tester, find.text('التقارير والإحصائيات'), reason: 'صفحة التقارير');
    await shoot(tester, '13_reports');

    // 11) ذكاء الأعمال BI — الرسوم البيانية
    await goTab(tester, 'ذكاء الأعمال BI 🚀');
    await pumpUntil(tester, find.textContaining('مركز ذكاء الأعمال والنمو'),
        reason: 'صفحة BI');
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await shoot(tester, '14_bi');

    // 12) الأتمتة و CRM
    await goTab(tester, 'الأتمتة و CRM 🤖');
    await tester.pump(const Duration(milliseconds: 1200));
    await shoot(tester, '15_crm');

    // 13) الإعدادات
    await goTab(tester, 'الإعدادات');
    await tester.pump(const Duration(milliseconds: 1200));
    await shoot(tester, '16_settings');

    debugPrint('[PROMO] TOUR COMPLETE');
  });
}
