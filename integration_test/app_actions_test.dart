import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/features/dashboard/presentation/widgets/morning_brief_dialog.dart';
import 'package:gym/main.dart' as app;

/// تدقيق حقيقي لتطبيق Windows: يفتح التطبيق نفسه، يسجّل الدخول بالـ PIN،
/// ثم يمر على كل التبويبات ويفتح الإجراءات الأساسية ويتأكد أنها تستجيب.
///
/// يعمل على نسخة مؤقتة من قاعدة البيانات حتى لا يمسّ بيانات المستخدم.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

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
    fail('انتهت المهلة أثناء انتظار: ${reason ?? 'عنصر غير محدد'}');
  }

  Future<void> dismissDialog(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> goTab(WidgetTester tester, String label) async {
    final item = find.text(label);
    expect(item, findsOneWidget, reason: 'تبويب «$label» غير موجود في القائمة الجانبية');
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

  testWidgets('تسجيل الدخول ثم كل التبويبات والإجراءات الأساسية', (tester) async {
    // ── نسخة مؤقتة من قاعدة بيانات المستخدم ──────────────────────────────
    final srcPath = Platform.environment['GYM_DB_SOURCE'];
    if (srcPath == null || srcPath.isEmpty) return;
    final src = File(srcPath);
    expect(src.existsSync(), isTrue, reason: 'قاعدة بيانات المستخدم غير موجودة');
    final tempDir = Directory.systemTemp.createTempSync('gym_ui_audit_');
    final dst = File('${tempDir.path}${Platform.pathSeparator}gym_database.db');
    src.copySync(dst.path);

    // اختيارياً: استبدال ترخيص النسخة المؤقتة بترخيص حقيقي مولّد لهذا الجهاز.
    // لا يغيّر قاعدة المستخدم الأصلية، ويثبت صلاحية الكود المولّد ليوم واحد.
    final testLicense = Platform.environment['GYM_TEST_LICENSE_TOKEN'];
    if (testLicense != null && testLicense.isNotEmpty) {
      databaseFactory = databaseFactoryFfi;
      final tempDb = await databaseFactory.openDatabase(dst.path);
      await tempDb.update(
        'app_license',
        {
          'licenseToken': testLicense,
          'activatedAt': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [1],
      );
      await tempDb.close();
    }
    DatabaseHelper.pathOverride = dst.path;

    // نوقف النافذة الصباحية التلقائية حتى لا تغطي الإجراءات داخل اختبار الواجهة.
    MorningBriefDialog.hasShownToday = true;

    // ── تشغيل التطبيق الحقيقي ─────────────────────────────────────────────
    app.main();
    await pumpUntil(tester, find.text('1'), timeout: const Duration(seconds: 90), reason: 'شاشة تسجيل الدخول');
    expect(find.text('Raqeem Gym'), findsWidgets);

    // ── تسجيل الدخول بنفس أزرار الواجهة (PIN الافتراضي 1111) ──────────────
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('1'));
      await tester.pump(const Duration(milliseconds: 350));
    }
    await tester.pump(const Duration(seconds: 2));

    // إذا كان الحساب ما زال كلمة مروره الافتراضية تظهر نافذة تغيير إلزامية.
    if (find.text('تغيير كلمة المرور (إلزامي)').evaluate().isNotEmpty) {
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Test1234');
      await tester.enterText(fields.at(1), 'Test1234');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('حفظ كلمة المرور'));
      await tester.pump(const Duration(seconds: 2));
    }

    await pumpUntil(
      tester,
      find.text('لوحة التحكم'),
      timeout: const Duration(seconds: 45),
      reason: 'الدخول إلى الشاشة الرئيسية',
    );

    // التقرير الصباحي يظهر تلقائياً مرة واحدة — نغلقه إن ظهر
    if (find.text('بدء العمل اليومي 🚀').evaluate().isNotEmpty) {
      await tester.tap(find.text('بدء العمل اليومي 🚀'));
      await tester.pump(const Duration(milliseconds: 600));
    }

    // ── 1) لوحة التحكم ────────────────────────────────────────────────────
    await pumpUntil(tester, find.text('إيرادات اليوم'), reason: 'لوحة التحكم');
    debugPrint('[UI-AUDIT] dashboard OK');

    // ── 2) الأعضاء: إضافة (فتح/إغلاق) + بحث + ملف العضو ───────────────────
    await goTab(tester, 'الأعضاء');
    await pumpUntil(tester, find.textContaining('الأعضاء ('), reason: 'صفحة الأعضاء');
    expect(find.text('GHANEM'), findsWidgets, reason: 'قائمة الأعضاء لم تُحمّل');

    await tester.tap(find.text('إضافة عضو جديد'));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('حفظ وإضافة'), findsOneWidget, reason: 'نافذة إضافة العضو لم تُفتح');
    await tester.enterText(find.byType(TextField).at(0), 'TESTUI001');
    await tester.enterText(find.byType(TextField).at(1), 'عميل اختبار الواجهة');
    await tester.enterText(find.byType(TextField).at(2), '01012345678');
    await tester.tap(find.text('حفظ وإضافة'));
    await pumpUntil(
      tester,
      find.textContaining('عميل اختبار الواجهة'),
      reason: 'العضو الجديد لم يُضاف',
    );
    debugPrint('[UI-AUDIT] add-member action OK');

    final search = find.byType(TextField).first;
    await tester.enterText(search, 'GHANEM');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('GHANEM'), findsWidgets, reason: 'البحث لم يُظهر العضو');
    await tester.enterText(search, '');
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.text('GHANEM').first);
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.textContaining('كود:'), findsWidgets, reason: 'ملف العضو لم يُفتح');
    await dismissDialog(tester);
    debugPrint('[UI-AUDIT] member search + profile OK');

    // ── 3) الحضور ─────────────────────────────────────────────────────────
    await goTab(tester, 'الحضور');
    await pumpUntil(tester, find.text('سجل الحضور اليومي'), reason: 'صفحة الحضور');
    // GHANEM لا يملك سجلاً اليوم — نسجّل دخوله ثم نعيد المحاولة لإظهار تأكيد التكرار.
    final attendanceInput = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.labelText?.toString() == 'كود العضو أو رقم الهاتف',
    );
    expect(attendanceInput, findsOneWidget, reason: 'حقل بحث الحضور غير موجود');
    await tester.enterText(attendanceInput, '1001');
    await tester.tap(find.text('تسجيل حضور'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(attendanceInput);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(attendanceInput, '1001');
    await tester.tap(find.text('تسجيل حضور'));
    await tester.pump(const Duration(seconds: 2));
    await pumpUntil(
      tester,
      find.text('تسجيل دخول مكرر'),
      reason: 'نافذة تأكيد الحضور المكرر لم تظهر',
    );
    await dismissDialog(tester);
    debugPrint('[UI-AUDIT] attendance duplicate action OK');

    // ── 4) الاشتراكات ─────────────────────────────────────────────────────
    await goTab(tester, 'الاشتراكات');
    await pumpUntil(tester, find.text('الاشتراكات الحالية'), reason: 'صفحة الاشتراكات');

    // تجميد ثم فك التجميد بأمان على النسخة المؤقتة (يعيد الحالة الأصلية).
    final freezeButton = find.descendant(
      of: find.byType(DataTable),
      matching: find.widgetWithIcon(OutlinedButton, Icons.ac_unit),
    );
    await tester.tap(freezeButton.first);
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.textContaining('تجميد الاشتراك'), findsWidgets, reason: 'نافذة التجميد لم تُفتح');
    await tester.tap(find.byType(ElevatedButton).last);
    await pumpUntil(tester, find.text('فك التجميد'), reason: 'الاشتراك لم يتجمد');
    await tester.tap(find.text('فك التجميد'));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.text('نعم، استئناف الاشتراك'));
    await pumpUntil(tester, freezeButton, reason: 'لم يظهر زر تجميد بعد فك التجميد');
    debugPrint('[UI-AUDIT] subscriptions freeze/unfreeze action OK');

    await tester.tap(find.text('تجديد').first);
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('تأكيد التجديد'), findsOneWidget, reason: 'نافذة التجديد لم تُفتح');
    await dismissDialog(tester);
    debugPrint('[UI-AUDIT] subscriptions renew dialog OK');

    // ── 5) التدريب الخاص PT ───────────────────────────────────────────────
    await goTab(tester, 'التدريب الخاص PT');
    await pumpUntil(tester, find.text('التدريب الخاص وحصص المدربين (PT)'), reason: 'صفحة PT');
    await tester.tap(find.text('إضافة مدرب جديد'));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('إلغاء'), findsWidgets, reason: 'نافذة إضافة المدرب لم تُفتح');
    await tester.enterText(find.byType(TextFormField).at(0), 'مدرب اختبار الواجهة');
    await tester.enterText(find.byType(TextFormField).at(1), '01012345679');
    await tester.tap(find.byType(ElevatedButton).last);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.tap(find.text('فريق المدربين'));
    await pumpUntil(
      tester,
      find.textContaining('مدرب اختبار الواجهة'),
      reason: 'المدرب الجديد لم يُضاف',
    );
    debugPrint('[UI-AUDIT] PT add trainer action OK');

    // ── 6) المدفوعات ──────────────────────────────────────────────────────
    await goTab(tester, 'المدفوعات');
    await pumpUntil(tester, find.text('المدفوعات والخزينة'), reason: 'صفحة المدفوعات');
    await tester.tap(find.text('إضافة معاملة'));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('إضافة معاملة مالية'), findsOneWidget, reason: 'نافذة إضافة المعاملة لم تُفتح');
    await tester.enterText(find.byType(TextField).at(0), 'حركة اختبار الواجهة');
    await tester.enterText(find.byType(TextField).at(1), '25');
    await tester.tap(find.text('حفظ'));
    await pumpUntil(
      tester,
      find.textContaining('حركة اختبار الواجهة'),
      reason: 'المعاملة المالية لم تُضاف',
    );
    debugPrint('[UI-AUDIT] payments add transaction action OK');

    // ── 7) البوفيه POS: التبويبات + إضافة صنف ─────────────────────────────
    await dismissDialog(tester);
    // F4 هو الاختصار الأسرع للدخول إلى POS من أي صفحة.
    await tester.sendKeyEvent(LogicalKeyboardKey.f4);
    await tester.pump(const Duration(milliseconds: 900));
    await pumpUntil(tester, find.text('شاشة البيع السريع ⚡'), reason: 'صفحة POS');
    await tester.tap(find.text('المخزون والأصناف 📦'));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.tap(find.text('+ إضافة صنف جديد'));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('إلغاء'), findsWidgets, reason: 'نافذة إضافة الصنف لم تُفتح');
    await tester.enterText(find.byType(TextFormField).at(0), 'مشروب اختبار الواجهة');
    await tester.enterText(find.byType(TextFormField).at(3), '5');
    await tester.enterText(find.byType(TextFormField).at(4), '10');
    await tester.tap(find.byIcon(Icons.check_circle_rounded));
    await pumpUntil(
      tester,
      find.textContaining('مشروب اختبار الواجهة'),
      reason: 'الصنف الجديد لم يُضاف',
    );
    debugPrint('[UI-AUDIT] POS add product action OK');

    // ── 8) الحصص الجماعية ─────────────────────────────────────────────────
    await goTab(tester, 'الحصص الجماعية 🏋️‍♂️');
    await pumpUntil(tester, find.textContaining('جدول الحصص والتمارين الجماعية'), reason: 'صفحة الحصص');
    await tester.tap(find.text('إضافة حصة تدريبية'));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('إضافة حصة تدريبية'), findsWidgets, reason: 'نافذة إضافة الحصة لم تُفتح');
    await tester.enterText(find.byType(TextFormField).at(0), 'حصة اختبار الواجهة');
    await tester.enterText(find.byType(TextFormField).at(1), 'كابتن اختبار');
    await tester.tap(find.byType(ElevatedButton).last);
    await pumpUntil(
      tester,
      find.textContaining('حصة اختبار الواجهة'),
      reason: 'الحصة الجديدة لم تُضاف',
    );
    debugPrint('[UI-AUDIT] classes add class action OK');

    // ── 9) الخزائن ────────────────────────────────────────────────────────
    await goTab(tester, 'الخزائن والدواليب 🔑');
    await pumpUntil(tester, find.textContaining('إدارة الخزائن والدواليب'), reason: 'صفحة الخزائن');
    await tester.tap(find.text('إضافة دولاب جديد'));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(ElevatedButton), findsWidgets, reason: 'نافذة إضافة الدولاب لم تُفتح');
    await tester.enterText(find.byType(TextFormField).at(0), 'TEST-99');
    await tester.tap(find.byType(ElevatedButton).last);
    await pumpUntil(
      tester,
      find.textContaining('TEST-99', skipOffstage: false),
      reason: 'الدولاب الجديد لم يُضاف',
    );
    debugPrint('[UI-AUDIT] lockers add locker action OK');

    // ── 10) التقارير ──────────────────────────────────────────────────────
    await goTab(tester, 'التقارير');
    await pumpUntil(tester, find.text('التقارير والإحصائيات'), reason: 'صفحة التقارير');
    expect(find.text('تحديد الفترة'), findsWidgets);
    debugPrint('[UI-AUDIT] reports OK');

    // ── 11) ذكاء الأعمال BI ───────────────────────────────────────────────
    await goTab(tester, 'ذكاء الأعمال BI 🚀');
    await pumpUntil(tester, find.textContaining('مركز ذكاء الأعمال والنمو'), reason: 'صفحة BI');
    debugPrint('[UI-AUDIT] BI OK');

    // ── 12) الأتمتة و CRM ─────────────────────────────────────────────────
    await goTab(tester, 'الأتمتة و CRM 🤖');
    final crmTestKey = Platform.environment['GYM_TEST_CRM_KEY'];
    final hasCrmTestKey = crmTestKey != null && crmTestKey.isNotEmpty;

    if (!hasCrmTestKey) {
      // بدون مفتاح صالح نتأكد فقط أن بوابة الترقية تعمل ولا نجبر التطبيق على CRM.
      await pumpUntil(
        tester,
        find.text('موديول الأتمتة الذكي و CRM 🤖'),
        reason: 'صفحة CRM',
      );
      await tester.tap(find.text('تفعيل موديول الـ CRM الذكي'));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byType(TextField), findsWidgets, reason: 'نافذة تفعيل CRM لم تُفتح');
      await dismissDialog(tester);
      debugPrint('[UI-AUDIT] CRM upgrade gate OK');
    } else {
      // بمفتاح مولّد محليًا نؤكد التفعيل ثم نمر على تبويبات الموديول بدون إرسال رسائل حقيقية.
      await pumpUntil(
        tester,
        find.text('موديول الأتمتة الذكي و CRM 🤖'),
        reason: 'صفحة CRM',
      );
      await tester.tap(find.text('تفعيل موديول الـ CRM الذكي'));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byType(TextField), findsOneWidget, reason: 'حقل مفتاح CRM غير موجود');
      // مفتاح غير صالح بوضوح — نتحقق من رسالة الخطأ قبل إدخال المفتاح الصحيح.
      await tester.enterText(find.byType(TextField), 'CRM-1111-1111-1111');
      await tester.tap(find.text('تفعيل الموديول الآن'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('غير صالح'), findsWidgets, reason: 'لم يظهر خطأ المفتاح غير الصالح');

      // أغلق النافذة وافتحها من جديد، كما يفعل المستخدم بعد رسالة الخطأ.
      await dismissDialog(tester);
      await tester.tap(find.text('تفعيل موديول الـ CRM الذكي'));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.enterText(find.byType(TextField), crmTestKey);
      await tester.tap(find.text('تفعيل الموديول الآن'));
      await pumpUntil(tester, find.text('محرك الواتساب و QR'), reason: 'تفعيل CRM لم يكتمل');
      // ننتظر انسحاب نافذة التفعيل قبل الضغط على أي زر خلفها.
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('ترقية موديول MG-Raqeem CRM 🤖'), findsNothing, reason: 'نافذة تفعيل CRM لم تُغلق بعد النجاح');
      debugPrint('[UI-AUDIT] CRM license activated OK');

      // Gateway: نتحقق من ظهور خيارات الربط والحفظ بدون ضغط أزرار ترسل أو تفتح روابط خارجية.
      expect(find.text('فتح محادثة (wa.me)'), findsWidgets);
      expect(find.textContaining('حفظ وتفعيل'), findsWidgets);
      debugPrint('[UI-AUDIT] CRM gateway controls rendered OK');

      // المكونات الداخلية تُعرض وتظهر أزرارها. لا نضغط أزرار «إرسال/واتساب» منعاً لأي تأثير خارجي.
      await tester.tap(find.text('بوتات الأتمتة والقوالب'));
      await pumpUntil(tester, find.textContaining('بوت الترحيب بالأعضاء الجدد'), reason: 'تبويب البوتات لم يفتح');
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(Switch), findsWidgets, reason: 'مفاتيح البوتات غير ظاهرة');
      expect(find.text('تخصيص نص ورسالة البوت'), findsWidgets, reason: 'أزرار تخصيص القوالب غير ظاهرة');
      debugPrint('[UI-AUDIT] CRM bots tab rendered OK');

      // Logs: نتحقق من وجود زر تحديث السجل والمسح بدون تنفيذ الحذف أو فتح واتساب.
      await tester.tap(find.text('سجل الرسائل الحية'));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byIcon(Icons.refresh), findsWidgets, reason: 'زر تحديث سجل الرسائل غير موجود');
      debugPrint('[UI-AUDIT] CRM logs tab rendered OK');

      // Campaigns: نفتح تبويبها فقط. لا نضغط «إرسال» حتى لا تصل رسائل حقيقية.
      await tester.tap(find.text('الحملات التسويقية'));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('الحملات التسويقية'), findsWidgets, reason: 'تبويب الحملات التسويقية لم يفتح');
      debugPrint('[UI-AUDIT] CRM campaigns tab OK');
    }

    // ── 13) الإعدادات ─────────────────────────────────────────────────────
    await goTab(tester, 'الإعدادات');
    await pumpUntil(tester, find.text('الإعدادات والنسخ الاحتياطي'), reason: 'صفحة الإعدادات');
    debugPrint('[UI-AUDIT] settings OK');

    // ── 14) اختصارات لوحة المفاتيح: F1 ثم Esc ─────────────────────────────
    await tester.sendKeyEvent(LogicalKeyboardKey.f1);
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('بحث سريع عن مشترك'), findsOneWidget, reason: 'اختصار F1 لم يفتح البحث السريع');
    await dismissDialog(tester);
    debugPrint('[UI-AUDIT] F1 hotkey OK');

    // ── 15) F2: ينتقل للأعضاء ويفتح نافذة الإضافة ─────────────────────────
    await tester.sendKeyEvent(LogicalKeyboardKey.f2);
    await tester.pump(const Duration(milliseconds: 900));
    await pumpUntil(tester, find.text('حفظ وإضافة'), reason: 'F2 لم يفتح نافذة إضافة العضو');
    await dismissDialog(tester);
    debugPrint('[UI-AUDIT] F2 hotkey OK');

    // ── 15) F3 / F4 / F5: تنقل وتحديث بدون كسر الواجهة ────────────────────
    await tester.sendKeyEvent(LogicalKeyboardKey.f3);
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('سجل الحضور اليومي'), findsOneWidget, reason: 'F3 لم يفتح الحضور');
    debugPrint('[UI-AUDIT] F3 hotkey OK');

    await tester.sendKeyEvent(LogicalKeyboardKey.f4);
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('شاشة البيع السريع ⚡'), findsWidgets, reason: 'F4 لم يفتح POS');
    debugPrint('[UI-AUDIT] F4 hotkey OK');

    await tester.sendKeyEvent(LogicalKeyboardKey.f5);
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('شاشة البيع السريع ⚡'), findsWidgets, reason: 'F5 تعطلت شاشة POS');
    debugPrint('[UI-AUDIT] F5 hotkey OK');

    // ── 16) نافذة تغيير كلمة المرور من الشريط الجانبي ─────────────────────
    await tester.tap(find.byIcon(Icons.lock_reset_rounded));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('تغيير كلمة المرور'), findsWidgets, reason: 'نافذة تغيير كلمة المرور لم تُفتح');
    await dismissDialog(tester);
    debugPrint('[UI-AUDIT] change-password dialog OK');

    // ── 17) تسجيل الخروج ──────────────────────────────────────────────────
    await tester.tap(find.byIcon(Icons.logout));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('تسجيل خروج'), findsOneWidget);
    await tester.tap(find.text('تأكيد الخروج'));
    await pumpUntil(tester, find.text('1'), timeout: const Duration(seconds: 20), reason: 'تسجيل الخروج لم يرجع للدخول');
    debugPrint('[UI-AUDIT] logout OK');

    debugPrint('[UI-AUDIT] ALL CHECKS PASSED');
  });
}
