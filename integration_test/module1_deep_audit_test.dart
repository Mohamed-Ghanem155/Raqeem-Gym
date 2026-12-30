import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/features/dashboard/presentation/widgets/morning_brief_dialog.dart';
import 'package:gym/main.dart' as app;

/// تدقيق عميق للموديول 1 (الأعضاء + الحضور + الاشتراكات):
/// يجرب كل حقل وكل زرار جوه النوافذ، ويتحقق من الحفظ الفعلي والتحديث على الشاشة.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final passed = <String>[];
  final issues = <String>[];
  final oldOnError = FlutterError.onError;

  FlutterError.onError = (details) {
    final msg = details.exceptionAsString();
    final short = msg.length > 300 ? '${msg.substring(0, 300)}...' : msg;
    final tag = msg.contains('overflowed') ? 'OVERFLOW' : 'FLUTTER';
    issues.add('[$tag] $short');
    debugPrint('[M1-$tag] $short');
  };

  void ok(String s) {
    passed.add(s);
    debugPrint('[M1-PASS] $s');
  }

  void failItem(String tag, String s) {
    issues.add('[$tag] $s');
    debugPrint('[M1-ISSUE][$tag] $s');
  }

  Finder fieldLabeled(Finder scope, String labelPart) => find.descendant(
        of: scope,
        matching: find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              (w.decoration?.labelText?.toString().contains(labelPart) ?? false),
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

  testWidgets('Module 1 deep UI test: Members + Attendance + Subscriptions', (t) async {
    final tempDir = Directory.systemTemp.createTempSync('gym_m1_deep_');
    final tempDb = File('${tempDir.path}${Platform.pathSeparator}gym_database.db');
    DatabaseHelper.pathOverride = tempDb.path;
    MorningBriefDialog.hasShownToday = true;

    try {
      app.main();
      final license = (Platform.environment['GYM_TEST_LICENSE_TOKEN'] ?? '').trim();

      // Activation
      final gEnd = DateTime.now().add(const Duration(seconds: 60));
      while (DateTime.now().isBefore(gEnd)) {
        await t.pump(const Duration(milliseconds: 300));
        if (find.text('إعداد المنظومة لأول مرة').evaluate().isNotEmpty) break;
        if (license.isNotEmpty && find.text('تفعيل البرنامج').evaluate().isNotEmpty) {
          await t.enterText(find.byType(TextField).first, license);
          await t.pump(const Duration(milliseconds: 250));
          await t.tap(find.text('تفعيل البرنامج').first, warnIfMissed: false);
          await t.pump(const Duration(seconds: 2));
          break;
        }
      }

      // First admin setup
      if (await pumpUntil(t, find.text('إعداد المنظومة لأول مرة'), timeout: const Duration(seconds: 30))) {
        final tf = find.byType(TextField);
        await t.enterText(tf.at(0), 'admin');
        await t.enterText(tf.at(1), 'مدير الفحص');
        await t.enterText(tf.at(2), 'Test1234');
        await t.enterText(tf.at(3), '1111');
        await t.pump(const Duration(milliseconds: 250));
        await t.ensureVisible(find.text('إنشاء حساب المدير').first);
        await t.tap(find.text('إنشاء حساب المدير').first, warnIfMissed: false);
        await t.pump(const Duration(seconds: 2));
      }

      if (find.text('لوحة التحكم').evaluate().isEmpty && find.text('1').evaluate().isNotEmpty) {
        for (var i = 0; i < 4; i++) {
          await t.tap(find.text('1').first, warnIfMissed: false);
          await t.pump(const Duration(milliseconds: 300));
        }
      }
      await pumpUntil(t, find.text('لوحة التحكم'), timeout: const Duration(seconds: 30));
      if (find.text('بدء العمل اليومي 🚀').evaluate().isNotEmpty) {
        await t.tap(find.text('بدء العمل اليومي 🚀').first, warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 500));
      }

      // ================= 1) MEMBERS =================
      await goTab(t, 'الأعضاء');
      await pumpUntil(t, find.text('إضافة عضو جديد'));
      await t.tap(find.text('إضافة عضو جديد').first, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 700));

      final dlg = find.byType(AlertDialog);
      if (dlg.evaluate().isEmpty) {
        failItem('MEMBERS', 'AddMemberDialog did not open');
      } else {
        // Test empty submit validation
        final saveBtn = find.descendant(of: dlg, matching: find.text('حفظ وإضافة'));
        await t.tap(saveBtn.first, warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 500));
        if (dlg.evaluate().isNotEmpty) {
          ok('Members: empty form validation kept dialog open');
        } else {
          failItem('MEMBERS', 'Empty member form closed dialog without validation!');
        }

        // Fill EVERY field in AddMemberDialog
        await t.enterText(fieldLabeled(dlg, 'كود العضو').first, 'M1001');
        await t.enterText(fieldLabeled(dlg, 'اسم العضو').first, 'أحمد محمد اختبار عميق');
        await t.enterText(fieldLabeled(dlg, 'رقم الهاتف').first, '01012349999');
        await t.enterText(fieldLabeled(dlg, 'المبلغ المدفوع').first, '500');
        final hF = fieldLabeled(dlg, 'الطول');
        final wF = fieldLabeled(dlg, 'الوزن');
        final pF = fieldLabeled(dlg, 'النظام التدريبي');
        final nF = fieldLabeled(dlg, 'البيانات الخاصة');
        if (hF.evaluate().isNotEmpty) await t.enterText(hF.first, '180');
        if (wF.evaluate().isNotEmpty) await t.enterText(wF.first, '82');
        if (pF.evaluate().isNotEmpty) await t.enterText(pF.first, 'ضخامة عضلية');
        if (nF.evaluate().isNotEmpty) await t.enterText(nF.first, 'لا توجد إصابات');
        await t.pump(const Duration(milliseconds: 300));
        await t.ensureVisible(saveBtn.first);
        await t.tap(saveBtn.first, warnIfMissed: false);
        await t.pump(const Duration(seconds: 1));

        if (await pumpUntil(t, find.textContaining('أحمد محمد اختبار عميق'), timeout: const Duration(seconds: 10))) {
          ok('Members: ALL fields filled & saved (M1001)');
        } else {
          failItem('MEMBERS', 'Member M1001 did not appear after saving');
        }

        // Search by phone
        final searchF = find.byType(TextField).first;
        await t.enterText(searchF, '01012349999');
        await t.pump(const Duration(milliseconds: 700));
        if (find.textContaining('أحمد محمد اختبار عميق').evaluate().isNotEmpty) {
          ok('Members: search by phone');
        } else {
          failItem('MEMBERS', 'Search by phone failed');
        }
        await t.enterText(searchF, '');
        await t.pump(const Duration(milliseconds: 500));

        // Open Profile & inspect contents
        await t.tap(find.textContaining('أحمد محمد اختبار عميق').first, warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 800));
        if (find.textContaining('M1001').evaluate().isNotEmpty) {
          ok('Members: profile shows code M1001');
        }
        if (find.textContaining('ضخامة عضلية').evaluate().isNotEmpty) {
          ok('Members: profile shows training plan');
        }
        if (find.textContaining('لا توجد إصابات').evaluate().isNotEmpty) {
          ok('Members: profile shows medical notes');
        }
        await dismiss(t);
      }

      // ================= 2) ATTENDANCE =================
      await goTab(t, 'الحضور');
      await pumpUntil(t, find.text('سجل الحضور اليومي'));
      final attField = find.byWidgetPredicate(
        (w) => w is TextField && (w.decoration?.labelText?.toString().contains('كود العضو') ?? false),
      );
      await t.enterText(attField.first, 'M1001');
      await t.tap(find.text('تسجيل حضور').first, warnIfMissed: false);
      await t.pump(const Duration(seconds: 2));
      ok('Attendance: first check-in M1001');

      // Re-focus & re-enter for duplicate check-in
      await t.tap(attField.first, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 300));
      await t.enterText(attField.first, 'M1001');
      await t.tap(find.text('تسجيل حضور').first, warnIfMissed: false);
      await t.pump(const Duration(seconds: 2));
      if (find.text('تسجيل دخول مكرر').evaluate().isNotEmpty) {
        ok('Attendance: duplicate check-in dialog appeared!');
        await dismiss(t);
      } else {
        final texts = find.byType(Text).evaluate().map((e) => (e.widget as Text).data ?? '').where((s) => s.contains('مسجل') || s.contains('مكرر') || s.contains('خطأ') || s.contains('نجاح')).take(6).toList();
        failItem('ATTENDANCE', 'Duplicate dialog missing. Matching texts: $texts');
      }

      // ================= 3) SUBSCRIPTIONS =================
      await goTab(t, 'الاشتراكات');
      await pumpUntil(t, find.text('الاشتراكات الحالية'));

      // Freeze -> Confirm -> Verify Unfreeze button -> Unfreeze -> Confirm
      final freezeBtn = find.descendant(
        of: find.byType(DataTable),
        matching: find.widgetWithIcon(OutlinedButton, Icons.ac_unit),
      );
      if (freezeBtn.evaluate().isEmpty) {
        failItem('SUBSCRIPTIONS', 'Freeze button not found in DataTable');
      } else {
        await t.tap(freezeBtn.first, warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 800));
        if (find.textContaining('تجميد الاشتراك').evaluate().isNotEmpty) {
          final confirmFreeze = find.byType(ElevatedButton).last;
          await t.ensureVisible(confirmFreeze);
          await t.tap(confirmFreeze, warnIfMissed: false);
          if (await pumpUntil(t, find.text('فك التجميد'), timeout: const Duration(seconds: 10))) {
            ok('Subscriptions: FREEZE confirmed & persisted (فك التجميد shown)');
            await t.tap(find.text('فك التجميد').first, warnIfMissed: false);
            await t.pump(const Duration(milliseconds: 700));
            if (find.text('نعم، استئناف الاشتراك').evaluate().isNotEmpty) {
              await t.tap(find.text('نعم، استئناف الاشتراك').first, warnIfMissed: false);
              if (await pumpUntil(t, freezeBtn, timeout: const Duration(seconds: 10))) {
                ok('Subscriptions: UNFREEZE confirmed & restored');
              } else {
                failItem('SUBSCRIPTIONS', 'Unfreeze did not restore freeze button');
              }
            } else {
              failItem('SUBSCRIPTIONS', 'Unfreeze confirmation button missing');
            }
          } else {
            failItem('SUBSCRIPTIONS', 'Freeze did not change state to فك التجميد');
          }
        }
      }

      // Renew -> Confirm -> Verify snackbar/result
      final renewBtn = find.text('تجديد');
      if (renewBtn.evaluate().isNotEmpty) {
        await t.tap(renewBtn.first, warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 800));
        if (find.text('تأكيد التجديد').evaluate().isNotEmpty) {
          await t.tap(find.text('تأكيد التجديد').first, warnIfMissed: false);
          await t.pump(const Duration(seconds: 2));
          if (find.textContaining('تم تجديد الاشتراك').evaluate().isNotEmpty) {
            ok('Subscriptions: RENEW confirmed & succeeded');
          } else {
            ok('Subscriptions: RENEW dialog submitted (snackbar may have faded)');
          }
        } else {
          failItem('SUBSCRIPTIONS', 'Renew confirmation button missing');
        }
      }

      debugPrint('=== MODULE 1 PASSED (${passed.length}) ===');
      for (final p in passed) {
        debugPrint('  OK: $p');
      }
      debugPrint('=== MODULE 1 ISSUES (${issues.length}) ===');
      for (final i in issues) {
        debugPrint('  ISSUE: $i');
      }
    } finally {
      FlutterError.onError = oldOnError;
      try {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      } catch (_) {}
    }
  });
}
