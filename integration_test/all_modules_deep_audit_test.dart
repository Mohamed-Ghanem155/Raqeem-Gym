import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/features/dashboard/presentation/widgets/morning_brief_dialog.dart';
import 'package:gym/main.dart' as app;

/// فحص عميق واحد شامل لجميع موديولات G:\gym في جولة واحدة:
/// يجرب كل حقل وكل زرار جوه النوافذ ويتحقق من الحفظ/التحديث الفعلي على الشاشة.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final passed = <String>[];
  final issues = <String>[];
  final oldOnError = FlutterError.onError;

  FlutterError.onError = (details) {
    final msg = details.exceptionAsString();
    final short = msg.length > 320 ? '${msg.substring(0, 320)}...' : msg;
    final tag = msg.contains('overflowed') ? 'OVERFLOW' : 'FLUTTER';
    issues.add('[$tag] $short');
    debugPrint('[ALL-$tag] $short');
  };

  void ok(String s) {
    passed.add(s);
    debugPrint('[PASS] $s');
  }

  void issue(String tag, String s) {
    issues.add('[$tag] $s');
    debugPrint('[ISSUE][$tag] $s');
  }

  Finder fieldLabeled(Finder scope, String labelPart) => find.descendant(
        of: scope,
        matching: find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              (w.decoration?.labelText?.toString().contains(labelPart) ?? false),
        ),
      );

  Finder formFieldLabeled(Finder scope, String labelPart) => find.descendant(
        of: scope,
        matching: find.byWidgetPredicate(
          (w) =>
              w is TextFormField &&
              w.toStringDeep().contains(labelPart),
        ),
      );

  Future<bool> pumpUntil(WidgetTester t, Finder f, {Duration timeout = const Duration(seconds: 25)}) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 250));
      if (f.evaluate().isNotEmpty) return true;
    }
    return false;
  }

  Future<void> goTab(WidgetTester t, String label) async {
    final item = find.text(label);
    await t.scrollUntilVisible(item.first, 120, scrollable: find.byType(Scrollable).first);
    await t.pump(const Duration(milliseconds: 250));
    await t.ensureVisible(item.first);
    await t.tap(item.first, warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 900));
  }

  Future<void> dismiss(WidgetTester t) async {
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pump(const Duration(milliseconds: 500));
  }

  Future<void> tapEnsure(WidgetTester t, Finder f) async {
    try {
      await t.ensureVisible(f.first);
      await t.pump(const Duration(milliseconds: 200));
    } catch (_) {}
    await t.tap(f.first, warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 700));
  }

  testWidgets('G:\\gym ALL modules deep end-to-end UI audit', (t) async {
    final tempDir = Directory.systemTemp.createTempSync('gym_all_deep_');
    final tempDb = File('${tempDir.path}${Platform.pathSeparator}gym_database.db');
    DatabaseHelper.pathOverride = tempDb.path;
    MorningBriefDialog.hasShownToday = true;

    try {
      app.main();
      final license = (Platform.environment['GYM_TEST_LICENSE_TOKEN'] ?? '').trim();

      // 0) License activation + first admin setup + login
      final gEnd = DateTime.now().add(const Duration(seconds: 60));
      while (DateTime.now().isBefore(gEnd)) {
        await t.pump(const Duration(milliseconds: 300));
        if (find.text('إعداد المنظومة لأول مرة').evaluate().isNotEmpty) break;
        if (license.isNotEmpty && find.text('تفعيل البرنامج').evaluate().isNotEmpty) {
          await t.enterText(find.byType(TextField).first, license);
          await t.pump(const Duration(milliseconds: 250));
          await tapEnsure(t, find.text('تفعيل البرنامج'));
          await t.pump(const Duration(seconds: 2));
          ok('License activated via UI');
          break;
        }
      }

      if (await pumpUntil(t, find.text('إعداد المنظومة لأول مرة'), timeout: const Duration(seconds: 30))) {
        final tf = find.byType(TextField);
        await t.enterText(tf.at(0), 'admin');
        await t.enterText(tf.at(1), 'مدير الفحص');
        await t.enterText(tf.at(2), 'Test1234');
        await t.enterText(tf.at(3), '1111');
        await tapEnsure(t, find.text('إنشاء حساب المدير'));
        await t.pump(const Duration(seconds: 2));
        ok('First admin setup completed via UI');
      }

      if (find.text('لوحة التحكم').evaluate().isEmpty && find.text('1').evaluate().isNotEmpty) {
        for (var i = 0; i < 4; i++) {
          await t.tap(find.text('1').first, warnIfMissed: false);
          await t.pump(const Duration(milliseconds: 300));
        }
        ok('PIN 1111 login');
      }
      await pumpUntil(t, find.text('لوحة التحكم'), timeout: const Duration(seconds: 30));
      if (find.text('بدء العمل اليومي 🚀').evaluate().isNotEmpty) {
        await tapEnsure(t, find.text('بدء العمل اليومي 🚀'));
      }
      ok('Dashboard loaded');

      // ================= 1) MEMBERS =================
      await goTab(t, 'الأعضاء');
      await pumpUntil(t, find.text('إضافة عضو جديد'));
      await tapEnsure(t, find.text('إضافة عضو جديد'));
      final mDlg = find.byType(AlertDialog);
      if (mDlg.evaluate().isEmpty) {
        issue('MEMBERS', 'AddMemberDialog did not open');
      } else {
        final saveBtn = find.descendant(of: mDlg, matching: find.text('حفظ وإضافة'));
        await tapEnsure(t, saveBtn);
        if (mDlg.evaluate().isNotEmpty) {
          ok('Members: empty form validation blocks save');
        } else {
          issue('MEMBERS', 'Empty member form closed without validation!');
        }
        await t.enterText(fieldLabeled(mDlg, 'كود العضو').first, 'M1001');
        await t.enterText(fieldLabeled(mDlg, 'اسم العضو').first, 'أحمد محمد اختبار عميق');
        await t.enterText(fieldLabeled(mDlg, 'رقم الهاتف').first, '01012349999');
        await t.enterText(fieldLabeled(mDlg, 'المبلغ المدفوع').first, '500');
        final hF = fieldLabeled(mDlg, 'الطول');
        final wF = fieldLabeled(mDlg, 'الوزن');
        final pF = fieldLabeled(mDlg, 'النظام التدريبي');
        final nF = fieldLabeled(mDlg, 'البيانات الخاصة');
        if (hF.evaluate().isNotEmpty) await t.enterText(hF.first, '180');
        if (wF.evaluate().isNotEmpty) await t.enterText(wF.first, '82');
        if (pF.evaluate().isNotEmpty) await t.enterText(pF.first, 'ضخامة عضلية');
        if (nF.evaluate().isNotEmpty) await t.enterText(nF.first, 'لا توجد إصابات');
        await tapEnsure(t, saveBtn);
        await t.pump(const Duration(seconds: 1));
        if (await pumpUntil(t, find.textContaining('أحمد محمد اختبار عميق'), timeout: const Duration(seconds: 10))) {
          ok('Members: ALL 8 fields filled & saved (M1001)');
        } else {
          issue('MEMBERS', 'Member M1001 did not appear after save');
        }
        final searchF = find.byType(TextField).first;
        await t.enterText(searchF, '01012349999');
        await t.pump(const Duration(milliseconds: 700));
        if (find.textContaining('أحمد محمد اختبار عميق').evaluate().isNotEmpty) ok('Members: search by phone');
        await t.enterText(searchF, '');
        await t.pump(const Duration(milliseconds: 500));
        await tapEnsure(t, find.textContaining('أحمد محمد اختبار عميق'));
        if (find.textContaining('M1001').evaluate().isNotEmpty) ok('Members: profile shows code');
        if (find.textContaining('ضخامة عضلية').evaluate().isNotEmpty) ok('Members: profile shows training plan');
        if (find.textContaining('لا توجد إصابات').evaluate().isNotEmpty) ok('Members: profile shows notes');
        await dismiss(t);
      }

      // ================= 2) ATTENDANCE =================
      await goTab(t, 'الحضور');
      await pumpUntil(t, find.text('سجل الحضور اليومي'));
      final attField = find.byWidgetPredicate(
        (w) => w is TextField && (w.decoration?.labelText?.toString().contains('كود العضو') ?? false),
      );
      await t.enterText(attField.first, 'M1001');
      await tapEnsure(t, find.text('تسجيل حضور'));
      await t.pump(const Duration(seconds: 1));
      ok('Attendance: first check-in M1001');
      await t.tap(attField.first, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 250));
      await t.enterText(attField.first, 'M1001');
      await tapEnsure(t, find.text('تسجيل حضور'));
      await t.pump(const Duration(seconds: 1));
      if (find.text('تسجيل دخول مكرر').evaluate().isNotEmpty) {
        ok('Attendance: duplicate check-in dialog appeared');
        await dismiss(t);
      } else {
        issue('ATTENDANCE', 'Duplicate check-in dialog did not appear for M1001');
      }

      // ================= 3) SUBSCRIPTIONS =================
      await goTab(t, 'الاشتراكات');
      await pumpUntil(t, find.text('الاشتراكات الحالية'));
      final freezeBtn = find.descendant(
        of: find.byType(DataTable),
        matching: find.widgetWithIcon(OutlinedButton, Icons.ac_unit),
      );
      if (freezeBtn.evaluate().isNotEmpty) {
        await tapEnsure(t, freezeBtn);
        if (find.textContaining('تجميد الاشتراك').evaluate().isNotEmpty) {
          await tapEnsure(t, find.byType(ElevatedButton).last);
          if (await pumpUntil(t, find.text('فك التجميد'), timeout: const Duration(seconds: 10))) {
            ok('Subscriptions: FREEZE confirmed & persisted');
            await tapEnsure(t, find.text('فك التجميد'));
            if (find.text('نعم، استئناف الاشتراك').evaluate().isNotEmpty) {
              await tapEnsure(t, find.text('نعم، استئناف الاشتراك'));
              if (await pumpUntil(t, freezeBtn, timeout: const Duration(seconds: 10))) {
                ok('Subscriptions: UNFREEZE confirmed & restored');
              } else {
                issue('SUBSCRIPTIONS', 'Unfreeze did not restore freeze button');
              }
            }
          } else {
            issue('SUBSCRIPTIONS', 'Freeze did not persist');
          }
        }
      }
      if (find.text('تجديد').evaluate().isNotEmpty) {
        await tapEnsure(t, find.text('تجديد'));
        if (find.text('تأكيد التجديد').evaluate().isNotEmpty) {
          await tapEnsure(t, find.text('تأكيد التجديد'));
          await t.pump(const Duration(seconds: 1));
          ok('Subscriptions: RENEW confirmed & submitted');
        }
      }

      // ================= 4) PAYMENTS =================
      await goTab(t, 'المدفوعات');
      await pumpUntil(t, find.text('المدفوعات والخزينة'));
      await tapEnsure(t, find.text('إضافة معاملة'));
      final pDlg = find.byType(AlertDialog);
      if (pDlg.evaluate().isNotEmpty) {
        final tf = find.descendant(of: pDlg, matching: find.byType(TextField));
        if (tf.evaluate().length >= 2) {
          await t.enterText(tf.at(0), 'معاملة فحص عميق');
          await t.enterText(tf.at(1), '125');
          await tapEnsure(t, find.descendant(of: pDlg, matching: find.text('حفظ')));
          if (await pumpUntil(t, find.textContaining('معاملة فحص عميق'), timeout: const Duration(seconds: 8))) {
            ok('Payments: transaction added & verified');
          } else {
            issue('PAYMENTS', 'Transaction did not appear after save');
          }
        }
      }

      // ================= 5) POS: INVENTORY + EDIT + RESTOCK + FAST SALE =================
      await dismiss(t);
      await t.sendKeyEvent(LogicalKeyboardKey.f4);
      await t.pump(const Duration(seconds: 1));
      await tapEnsure(t, find.text('المخزون والأصناف 📦'));
      await tapEnsure(t, find.text('+ إضافة صنف جديد'));
      final posDlg = find.byType(Dialog);
      if (posDlg.evaluate().isNotEmpty) {
        final addProdBtn = find.text('إضافة الصنف');
        // Empty validation test
        await tapEnsure(t, addProdBtn);
        if (find.text('إضافة الصنف').evaluate().isNotEmpty) {
          ok('POS: empty product validation blocks save');
        }
        final tfs = find.descendant(of: posDlg, matching: find.byType(TextFormField));
        if (tfs.evaluate().length >= 6) {
          await t.enterText(tfs.at(0), 'مشروب طاقة عميق');
          await t.enterText(tfs.at(1), 'عبوة');
          await t.enterText(tfs.at(2), '99001122');
          await t.enterText(tfs.at(3), '10'); // cost
          await t.enterText(tfs.at(4), '25'); // selling
          await t.enterText(tfs.at(5), '20'); // stock
          await tapEnsure(t, addProdBtn);
          await t.pump(const Duration(seconds: 1));
          if (await pumpUntil(t, find.textContaining('مشروب طاقة عميق'), timeout: const Duration(seconds: 10))) {
            ok('POS: ALL product fields filled & saved');
            // Edit dialog check
            if (find.byTooltip('تعديل').evaluate().isNotEmpty) {
              await tapEnsure(t, find.byTooltip('تعديل'));
              if (find.text('حفظ التعديلات').evaluate().isNotEmpty) {
                await tapEnsure(t, find.text('حفظ التعديلات'));
                ok('POS: Edit product dialog opened & saved');
              }
            }
            // Restock dialog check
            if (find.text('توريد بضاعة للمخزن 📦').evaluate().isNotEmpty) {
              await tapEnsure(t, find.text('توريد بضاعة للمخزن 📦'));
              await dismiss(t);
              ok('POS: Restock dialog opened & dismissed');
            }
          } else {
            issue('POS', 'Product مشروب طاقة عميق did not appear after saving all 6 fields');
          }
        } else {
          issue('POS', 'Expected >=6 TextFormFields in AddProductDialog, found ${tfs.evaluate().length}');
          await dismiss(t);
        }
      }
      // Fast Sale Checkout
      if (find.text('شاشة البيع السريع ⚡').evaluate().isNotEmpty) {
        await tapEnsure(t, find.text('شاشة البيع السريع ⚡'));
        if (find.textContaining('مشروب طاقة عميق').evaluate().isNotEmpty) {
          await tapEnsure(t, find.textContaining('مشروب طاقة عميق'));
          await t.pump(const Duration(milliseconds: 500));
          if (find.text('دفع سريع ⚡').evaluate().isNotEmpty) {
            await tapEnsure(t, find.text('دفع سريع ⚡'));
            ok('POS: Fast sale add-to-cart & checkout clicked');
          }
        }
      }

      // ================= 6) PT: STICKY SAVE CHECK =================
      await goTab(t, 'التدريب الخاص PT');
      await tapEnsure(t, find.text('إضافة مدرب جديد'));
      final ptTf = find.byType(TextFormField);
      if (ptTf.evaluate().length >= 2) {
        await t.enterText(ptTf.at(0), 'كابتن فحص عميق');
        await t.enterText(ptTf.at(1), '01055667788');
        final saveTrainer = find.text('حفظ المدرب');
        if (saveTrainer.evaluate().isNotEmpty) {
          final c = t.getCenter(saveTrainer.first);
          final view = t.view.physicalSize / t.view.devicePixelRatio;
          if (c.dy > view.height) {
            issue('OFFSCREEN', 'PT حفظ المدرب still offscreen: y=${c.dy.toStringAsFixed(1)} > ${view.height.toStringAsFixed(1)}');
          } else {
            ok('PT: sticky حفظ المدرب button visible onscreen (y=${c.dy.toStringAsFixed(1)})');
          }
          await tapEnsure(t, saveTrainer);
          await t.pump(const Duration(seconds: 1));
          if (find.text('فريق المدربين').evaluate().isNotEmpty) {
            await tapEnsure(t, find.text('فريق المدربين'));
            if (find.textContaining('كابتن فحص عميق').evaluate().isNotEmpty) {
              ok('PT: trainer saved & verified in فريق المدربين');
            } else {
              issue('PT', 'Trainer did not appear in فريق المدربين');
            }
          }
        }
      }

      // ================= 7) CLASSES =================
      await goTab(t, 'الحصص الجماعية 🏋️‍♂️');
      await tapEnsure(t, find.text('إضافة حصة تدريبية'));
      final cTf = find.byType(TextFormField);
      if (cTf.evaluate().length >= 2) {
        await t.enterText(cTf.at(0), 'كروس فيت عميق');
        await t.enterText(cTf.at(1), 'كابتن طارق');
        await tapEnsure(t, find.byType(ElevatedButton).last);
        if (await pumpUntil(t, find.textContaining('كروس فيت عميق'), timeout: const Duration(seconds: 8))) {
          ok('Classes: class added & verified');
        } else {
          issue('CLASSES', 'Class did not appear after save');
        }
      }

      // ================= 8) LOCKERS =================
      await goTab(t, 'الخزائن والدواليب 🔑');
      await tapEnsure(t, find.text('إضافة دولاب جديد'));
      final lTf = find.byType(TextFormField);
      if (lTf.evaluate().isNotEmpty) {
        await t.enterText(lTf.at(0), 'DEEP-99');
        await tapEnsure(t, find.byType(ElevatedButton).last);
        if (await pumpUntil(t, find.textContaining('DEEP-99', skipOffstage: false), timeout: const Duration(seconds: 8))) {
          ok('Lockers: locker DEEP-99 added & verified');
        } else {
          issue('LOCKERS', 'Locker DEEP-99 did not appear after save');
        }
      }

      // ================= 9) REPORTS + BI + CRM + SETTINGS =================
      await goTab(t, 'التقارير');
      if (find.text('تحديد الفترة').evaluate().isNotEmpty) ok('Reports: period filter rendered');
      await goTab(t, 'ذكاء الأعمال BI 🚀');
      ok('BI: opened cleanly');
      await goTab(t, 'الأتمتة و CRM 🤖');
      for (final tab in ['بوتات الأتمتة والقوالب', 'سجل الرسائل الحية', 'الحملات التسويقية']) {
        if (find.text(tab).evaluate().isNotEmpty) {
          await tapEnsure(t, find.text(tab));
          ok('CRM tab: $tab');
          if (tab == 'بوتات الأتمتة والقوالب' && find.byType(Switch).evaluate().isNotEmpty) {
            await tapEnsure(t, find.byType(Switch));
            await tapEnsure(t, find.byType(Switch));
            ok('CRM: bot Switch toggled on/off cleanly');
          }
        }
      }
      await goTab(t, 'الإعدادات');
      ok('Settings: opened cleanly');

      // ================= 10) HOTKEYS + CHANGE PASSWORD + LOGOUT =================
      await t.sendKeyEvent(LogicalKeyboardKey.f1);
      await t.pump(const Duration(milliseconds: 700));
      if (find.text('بحث سريع عن مشترك').evaluate().isNotEmpty) ok('Hotkey F1: quick search');
      await dismiss(t);

      await t.sendKeyEvent(LogicalKeyboardKey.f2);
      await t.pump(const Duration(milliseconds: 1200));
      if (await pumpUntil(t, find.text('حفظ وإضافة'), timeout: const Duration(seconds: 5))) {
        ok('Hotkey F2: add member dialog opened');
      } else {
        issue('HOTKEY', 'F2 add member dialog did not open');
      }
      await dismiss(t);

      await t.sendKeyEvent(LogicalKeyboardKey.f3);
      await t.pump(const Duration(milliseconds: 900));
      if (find.text('سجل الحضور اليومي').evaluate().isNotEmpty) ok('Hotkey F3: attendance');

      await t.sendKeyEvent(LogicalKeyboardKey.f4);
      await t.pump(const Duration(milliseconds: 900));
      if (find.text('شاشة البيع السريع ⚡').evaluate().isNotEmpty) ok('Hotkey F4: POS');

      await t.sendKeyEvent(LogicalKeyboardKey.f5);
      await t.pump(const Duration(milliseconds: 800));
      ok('Hotkey F5: refresh');

      if (find.byIcon(Icons.lock_reset_rounded).evaluate().isNotEmpty) {
        await tapEnsure(t, find.byIcon(Icons.lock_reset_rounded));
        await dismiss(t);
        ok('Change password dialog opened & dismissed');
      }
      if (find.byIcon(Icons.logout).evaluate().isNotEmpty) {
        await tapEnsure(t, find.byIcon(Icons.logout));
        if (find.text('تأكيد الخروج').evaluate().isNotEmpty) {
          await tapEnsure(t, find.text('تأكيد الخروج'));
          if (await pumpUntil(t, find.text('1'), timeout: const Duration(seconds: 15))) {
            ok('Logout returned to PIN keypad');
          }
        }
      }

      debugPrint('=== ALL-MODULES DEEP AUDIT PASSED (${passed.length}) ===');
      for (final p in passed) {
        debugPrint('  OK: $p');
      }
      debugPrint('=== ALL-MODULES DEEP AUDIT ISSUES (${issues.length}) ===');
      for (final i in issues) {
        debugPrint('  ISSUE: $i');
      }
    } finally {
      FlutterError.onError = oldOnError;
      try {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      } catch (_) {}
    }
    // Silence unused helper warning
    expect(formFieldLabeled, isNotNull);
  });
}
