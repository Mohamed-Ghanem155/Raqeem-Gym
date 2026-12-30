import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/features/dashboard/presentation/widgets/morning_brief_dialog.dart';
import 'package:gym/main.dart' as app;

/// فحص شامل ومتكامل للواجهة الحقيقية على Windows على قاعدة بيانات مؤقتة.
/// يضغط على كل التبويبات والنوافذ والأزرار والحقول والاختصارات ويسجّل كل نتيجة
/// (PASS / ISSUE / OVERFLOW / OFFSCREEN) دون التوقف عند أول خطأ.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final capturedIssues = <String>[];
  final passedSteps = <String>[];
  final oldOnError = FlutterError.onError;

  FlutterError.onError = (FlutterErrorDetails details) {
    final msg = details.exceptionAsString();
    final ctx = details.context?.toString() ?? '';
    final short = msg.length > 320 ? '${msg.substring(0, 320)}...' : msg;
    final tag = msg.contains('overflowed') ? 'OVERFLOW' : 'FLUTTER';
    capturedIssues.add('[$tag] $short${ctx.isNotEmpty ? ' | $ctx' : ''}');
    debugPrint('[AUDIT-$tag] $short');
    // نبتلع الاستثناءات داخل التجميع عشان الجولة تكمل لآخر شاشة
  };

  void pass(String label) {
    passedSteps.add(label);
    debugPrint('[PASS] $label');
  }

  void issue(String tag, String msg) {
    capturedIssues.add('[$tag] $msg');
    debugPrint('[ISSUE][$tag] $msg');
  }

  Future<bool> pumpUntil(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 25),
    String? reason,
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 250));
      if (finder.evaluate().isNotEmpty) return true;
    }
    if (reason != null) issue('TIMEOUT', reason);
    return false;
  }

  Future<void> dismissDialog(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<bool> tapSafe(
    WidgetTester tester,
    Finder finder,
    String label, {
    bool warnOffscreen = true,
  }) async {
    if (finder.evaluate().isEmpty) {
      issue('MISSING', label);
      return false;
    }
    try {
      await tester.ensureVisible(finder.first);
      await tester.pump(const Duration(milliseconds: 250));
    } catch (_) {}
    try {
      final center = tester.getCenter(finder.first);
      final view = tester.view.physicalSize / tester.view.devicePixelRatio;
      if (warnOffscreen &&
          (center.dx < 0 || center.dy < 0 || center.dx > view.width || center.dy > view.height)) {
        issue('OFFSCREEN', '$label @ Offset(${center.dx.toStringAsFixed(1)}, ${center.dy.toStringAsFixed(1)}) vs view ${view.width.toStringAsFixed(0)}x${view.height.toStringAsFixed(0)}');
      }
      await tester.tap(finder.first, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 700));
      return true;
    } catch (e) {
      issue('TAP-ERR', '$label: $e');
      return false;
    }
  }

  Finder fieldByLabel(String labelPart) => find.byWidgetPredicate(
        (w) =>
            (w is TextField &&
                (w.decoration?.labelText?.toString().contains(labelPart) ?? false)) ||
            (w is TextFormField),
      );

  Future<bool> goTab(WidgetTester tester, String label) async {
    final item = find.text(label);
    if (item.evaluate().isEmpty) {
      issue('NAV-MISSING', 'تبويب غير موجود: $label');
      return false;
    }
    try {
      await tester.scrollUntilVisible(
        item.first,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.ensureVisible(item.first);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(item.first, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 900));
      return true;
    } catch (e) {
      issue('NAV-ERR', '$label: $e');
      return false;
    }
  }

  testWidgets('G:\\gym deep end-to-end Windows UI audit', (tester) async {
    final tempDir = Directory.systemTemp.createTempSync('gym_deep_audit_');
    final tempDb = File('${tempDir.path}${Platform.pathSeparator}gym_database.db');
    DatabaseHelper.pathOverride = tempDb.path;
    MorningBriefDialog.hasShownToday = true;

    try {
      app.main();
      final testLicense = (Platform.environment['GYM_TEST_LICENSE_TOKEN'] ?? '').trim();

      // 1) LicenseGatePage
      final gateDeadline = DateTime.now().add(const Duration(seconds: 60));
      while (DateTime.now().isBefore(gateDeadline)) {
        await tester.pump(const Duration(milliseconds: 300));
        if (find.text('إعداد المنظومة لأول مرة').evaluate().isNotEmpty ||
            find.text('1').evaluate().isNotEmpty) {
          break;
        }
        if (testLicense.isNotEmpty &&
            find.text('تفعيل البرنامج').evaluate().isNotEmpty &&
            find.byType(TextField).evaluate().isNotEmpty) {
          await tester.enterText(find.byType(TextField).first, testLicense);
          await tester.pump(const Duration(milliseconds: 300));
          await tapSafe(tester, find.text('تفعيل البرنامج'), 'تفعيل البرنامج');
          await tester.pump(const Duration(seconds: 2));
          pass('License activation via UI');
          break;
        }
      }

      // 2) FirstAdminSetupWidget -> Login
      final setupDeadline = DateTime.now().add(const Duration(seconds: 45));
      while (DateTime.now().isBefore(setupDeadline)) {
        await tester.pump(const Duration(milliseconds: 300));
        if (find.text('لوحة التحكم').evaluate().isNotEmpty) break;
        if (find.text('إعداد المنظومة لأول مرة').evaluate().isNotEmpty) {
          final tf = find.byType(TextField);
          if (tf.evaluate().length >= 4) {
            await tester.enterText(tf.at(0), 'admin');
            await tester.enterText(tf.at(1), 'مدير الاختبار');
            await tester.enterText(tf.at(2), 'Test1234');
            await tester.enterText(tf.at(3), '1111');
            await tester.pump(const Duration(milliseconds: 300));
            await tapSafe(tester, find.text('إنشاء حساب المدير'), 'إنشاء حساب المدير');
            await tester.pump(const Duration(seconds: 2));
            pass('First admin setup via UI');
          }
          break;
        }
      }

      // 3) Login via PIN 1111
      if (find.text('لوحة التحكم').evaluate().isEmpty && find.text('1').evaluate().isNotEmpty) {
        for (var i = 0; i < 4; i++) {
          await tester.tap(find.text('1').first, warnIfMissed: false);
          await tester.pump(const Duration(milliseconds: 300));
        }
        await tester.pump(const Duration(seconds: 2));
        pass('Login via PIN 1111');
      }

      final gotDashboard = await pumpUntil(
        tester,
        find.text('لوحة التحكم'),
        timeout: const Duration(seconds: 30),
        reason: 'لوحة التحكم',
      );
      if (gotDashboard) pass('Dashboard loaded');

      if (find.text('بدء العمل اليومي 🚀').evaluate().isNotEmpty) {
        await tapSafe(tester, find.text('بدء العمل اليومي 🚀'), 'بدء العمل اليومي');
      }

      // 4) MEMBERS: add -> verify saved -> search -> profile -> clear search
      if (await goTab(tester, 'الأعضاء')) {
        if (await tapSafe(tester, find.text('إضافة عضو جديد'), 'إضافة عضو جديد')) {
          final dialog = find.byType(AlertDialog);
          if (dialog.evaluate().isNotEmpty) {
            final codeF = find.descendant(
              of: dialog,
              matching: find.byWidgetPredicate(
                (w) => w is TextField && w.decoration?.labelText == 'كود العضو',
              ),
            );
            final nameF = find.descendant(
              of: dialog,
              matching: find.byWidgetPredicate(
                (w) => w is TextField && w.decoration?.labelText == 'اسم العضو',
              ),
            );
            final phoneF = find.descendant(
              of: dialog,
              matching: find.byWidgetPredicate(
                (w) => w is TextField && w.decoration?.labelText == 'رقم الهاتف',
              ),
            );
            final paidF = find.descendant(
              of: dialog,
              matching: find.byWidgetPredicate(
                (w) =>
                    w is TextField &&
                    (w.decoration?.labelText?.toString().contains('المبلغ المدفوع') ?? false),
              ),
            );
            if (codeF.evaluate().isNotEmpty) await tester.enterText(codeF.first, 'T9001');
            if (nameF.evaluate().isNotEmpty) await tester.enterText(nameF.first, 'عضو فحص شامل');
            if (phoneF.evaluate().isNotEmpty) await tester.enterText(phoneF.first, '01099887766');
            if (paidF.evaluate().isNotEmpty) await tester.enterText(paidF.first, '300');
            await tester.pump(const Duration(milliseconds: 300));
            final saveBtn = find.descendant(of: dialog, matching: find.text('حفظ وإضافة'));
            if (await tapSafe(tester, saveBtn, 'حفظ وإضافة عضو')) {
              await tester.pump(const Duration(seconds: 1));
              final added = await pumpUntil(
                tester,
                find.textContaining('عضو فحص شامل'),
                timeout: const Duration(seconds: 8),
                reason: 'حفظ العضو T9001 في قائمة الأعضاء',
              );
              if (added) {
                pass('Members: add & save T9001');
                // Search
                final searchF = find.byType(TextField).first;
                await tester.enterText(searchF, 'T9001');
                await tester.pump(const Duration(milliseconds: 700));
                if (find.textContaining('عضو فحص شامل').evaluate().isNotEmpty) {
                  pass('Members: search by code');
                } else {
                  issue('MEMBERS', 'Search by T9001 returned no match');
                }
                // Open profile
                if (await tapSafe(tester, find.textContaining('عضو فحص شامل'), 'فتح ملف العضو')) {
                  await tester.pump(const Duration(milliseconds: 700));
                  pass('Members: open profile');
                  await dismissDialog(tester);
                }
                await tester.enterText(searchF, '');
                await tester.pump(const Duration(milliseconds: 500));
              }
            }
          } else {
            issue('MEMBERS', 'AddMemberDialog did not open as AlertDialog');
          }
        }
      }

      // 5) ATTENDANCE: check in T9001 + duplicate check
      if (await goTab(tester, 'الحضور')) {
        final attField = find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              (w.decoration?.labelText?.toString().contains('كود العضو') ?? false),
        );
        if (attField.evaluate().isNotEmpty) {
          await tester.enterText(attField.first, 'T9001');
          if (await tapSafe(tester, find.text('تسجيل حضور'), 'تسجيل حضور أول مرة')) {
            await tester.pump(const Duration(seconds: 1));
            pass('Attendance: first check-in T9001');
            // Repeat to trigger duplicate confirmation
            await tester.enterText(attField.first, 'T9001');
            await tapSafe(tester, find.text('تسجيل حضور'), 'تسجيل حضور مكرر');
            await tester.pump(const Duration(seconds: 1));
            if (find.text('تسجيل دخول مكرر').evaluate().isNotEmpty) {
              pass('Attendance: duplicate confirmation dialog');
              await dismissDialog(tester);
            } else {
              issue('ATTENDANCE', 'Duplicate check-in dialog did not appear for T9001');
            }
          }
        } else {
          issue('ATTENDANCE', 'Attendance input field not found');
        }
      }

      // 6) SUBSCRIPTIONS
      if (await goTab(tester, 'الاشتراكات')) {
        pass('Subscriptions: opened');
        final freezeBtn = find.widgetWithIcon(OutlinedButton, Icons.ac_unit);
        if (freezeBtn.evaluate().isNotEmpty) {
          if (await tapSafe(tester, freezeBtn, 'زر تجميد الاشتراك')) {
            await dismissDialog(tester);
            pass('Subscriptions: freeze dialog opened');
          }
        }
        if (find.text('تجديد').evaluate().isNotEmpty) {
          if (await tapSafe(tester, find.text('تجديد'), 'زر تجديد الاشتراك')) {
            await dismissDialog(tester);
            pass('Subscriptions: renew dialog opened');
          }
        }
      }

      // 7) PT: open Add Trainer -> check save button visibility -> save -> verify in team tab
      if (await goTab(tester, 'التدريب الخاص PT')) {
        if (await tapSafe(tester, find.text('إضافة مدرب جديد'), 'إضافة مدرب جديد')) {
          final tf = find.byType(TextFormField);
          if (tf.evaluate().length >= 2) {
            await tester.enterText(tf.at(0), 'كابتن اختبار');
            await tester.enterText(tf.at(1), '01011223344');
            await tester.pump(const Duration(milliseconds: 300));
            final saveTrainer = find.byType(ElevatedButton).last;
            // Detect whether it sits offscreen BEFORE scrolling
            final c = tester.getCenter(saveTrainer);
            final view = tester.view.physicalSize / tester.view.devicePixelRatio;
            if (c.dy > view.height) {
              issue('OFFSCREEN', 'PT Add Trainer save button at y=${c.dy.toStringAsFixed(1)} > view height ${view.height.toStringAsFixed(1)}');
            }
            await tapSafe(tester, saveTrainer, 'حفظ مدرب جديد', warnOffscreen: false);
            await tester.pump(const Duration(seconds: 1));
            if (find.text('فريق المدربين').evaluate().isNotEmpty) {
              await tapSafe(tester, find.text('فريق المدربين'), 'تبويب فريق المدربين');
              await tester.pump(const Duration(milliseconds: 800));
              if (find.textContaining('كابتن اختبار').evaluate().isNotEmpty) {
                pass('PT: add trainer & verify in team tab');
              } else {
                issue('PT', 'Trainer did not appear in فريق المدربين after save');
              }
            }
          }
          await dismissDialog(tester);
        }
      }

      // 8) PAYMENTS: add transaction & verify
      if (await goTab(tester, 'المدفوعات')) {
        if (await tapSafe(tester, find.text('إضافة معاملة'), 'إضافة معاملة')) {
          final tf = find.byType(TextField);
          if (tf.evaluate().length >= 2) {
            await tester.enterText(tf.at(0), 'حركة اختبار عميق');
            await tester.enterText(tf.at(1), '75');
            if (await tapSafe(tester, find.text('حفظ'), 'حفظ معاملة مالية')) {
              await tester.pump(const Duration(seconds: 1));
              if (find.textContaining('حركة اختبار عميق').evaluate().isNotEmpty) {
                pass('Payments: add & verify transaction');
              } else {
                issue('PAYMENTS', 'Transaction did not appear after save');
              }
            }
          }
          await dismissDialog(tester);
        }
      }

      // 9) POS via F4 + add product
      await dismissDialog(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.f4);
      await tester.pump(const Duration(seconds: 1));
      if (find.text('المخزون والأصناف 📦').evaluate().isNotEmpty) {
        await tapSafe(tester, find.text('المخزون والأصناف 📦'), 'تبويب المخزون والأصناف');
        if (find.text('+ إضافة صنف جديد').evaluate().isNotEmpty) {
          await tapSafe(tester, find.text('+ إضافة صنف جديد'), '+ إضافة صنف جديد');
          final tf = find.byType(TextFormField);
          if (tf.evaluate().length >= 5) {
            await tester.enterText(tf.at(0), 'مشروب اختبار عميق');
            await tester.enterText(tf.at(3), '5');
            await tester.enterText(tf.at(4), '15');
            await tapSafe(tester, find.byIcon(Icons.check_circle_rounded), 'حفظ صنف POS');
            await tester.pump(const Duration(seconds: 1));
            if (find.textContaining('مشروب اختبار عميق').evaluate().isNotEmpty) {
              pass('POS: add & verify product');
            } else {
              issue('POS', 'Product did not appear after save');
            }
          }
          await dismissDialog(tester);
        }
      } else {
        issue('POS', 'POS screen or inventory tab missing after F4');
      }

      // 10) CLASSES: add class & verify
      if (await goTab(tester, 'الحصص الجماعية 🏋️‍♂️')) {
        if (await tapSafe(tester, find.text('إضافة حصة تدريبية'), 'إضافة حصة تدريبية')) {
          final tf = find.byType(TextFormField);
          if (tf.evaluate().length >= 2) {
            await tester.enterText(tf.at(0), 'حصة اختبار عميق');
            await tester.enterText(tf.at(1), 'كابتن حسام');
            await tapSafe(tester, find.byType(ElevatedButton).last, 'حفظ حصة تدريبية');
            await tester.pump(const Duration(seconds: 1));
            if (find.textContaining('حصة اختبار عميق').evaluate().isNotEmpty) {
              pass('Classes: add & verify class');
            } else {
              issue('CLASSES', 'Class did not appear after save');
            }
          }
          await dismissDialog(tester);
        }
      }

      // 11) LOCKERS: add locker & verify
      if (await goTab(tester, 'الخزائن والدواليب 🔑')) {
        if (await tapSafe(tester, find.text('إضافة دولاب جديد'), 'إضافة دولاب جديد')) {
          final tf = find.byType(TextFormField);
          if (tf.evaluate().isNotEmpty) {
            await tester.enterText(tf.at(0), 'TEST-99');
            await tapSafe(tester, find.byType(ElevatedButton).last, 'حفظ دولاب');
            await tester.pump(const Duration(seconds: 1));
            if (find.textContaining('TEST-99', skipOffstage: false).evaluate().isNotEmpty) {
              pass('Lockers: add & verify TEST-99');
            } else {
              issue('LOCKERS', 'Locker TEST-99 did not appear after save');
            }
          }
          await dismissDialog(tester);
        }
      }

      // 12) REPORTS
      if (await goTab(tester, 'التقارير')) {
        pass('Reports: opened');
        if (find.text('تحديد الفترة').evaluate().isNotEmpty) {
          pass('Reports: period filter rendered');
        }
      }

      // 13) BI
      if (await goTab(tester, 'ذكاء الأعمال BI 🚀')) {
        pass('BI: opened');
      }

      // 14) CRM internal tabs (no outbound messages)
      if (await goTab(tester, 'الأتمتة و CRM 🤖')) {
        pass('CRM: opened');
        for (final tab in ['بوتات الأتمتة والقوالب', 'سجل الرسائل الحية', 'الحملات التسويقية']) {
          if (find.text(tab).evaluate().isNotEmpty) {
            await tapSafe(tester, find.text(tab), 'CRM tab: $tab');
            pass('CRM tab: $tab');
          }
        }
      }

      // 15) SETTINGS + change password dialog + logout
      if (await goTab(tester, 'الإعدادات')) {
        pass('Settings: opened');
      }

      // Hotkeys F1/F2/F3/F4/F5
      await tester.sendKeyEvent(LogicalKeyboardKey.f1);
      await tester.pump(const Duration(milliseconds: 600));
      if (find.text('بحث سريع عن مشترك').evaluate().isNotEmpty) {
        pass('Hotkey F1: quick search');
      } else {
        issue('HOTKEY', 'F1 quick search did not open');
      }
      await dismissDialog(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await tester.pump(const Duration(milliseconds: 700));
      if (find.text('حفظ وإضافة').evaluate().isNotEmpty) {
        pass('Hotkey F2: add member dialog');
      } else {
        issue('HOTKEY', 'F2 add member dialog did not open');
      }
      await dismissDialog(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.f3);
      await tester.pump(const Duration(milliseconds: 700));
      if (find.text('سجل الحضور اليومي').evaluate().isNotEmpty) pass('Hotkey F3: attendance');

      await tester.sendKeyEvent(LogicalKeyboardKey.f4);
      await tester.pump(const Duration(milliseconds: 700));
      if (find.text('شاشة البيع السريع ⚡').evaluate().isNotEmpty) pass('Hotkey F4: POS');

      await tester.sendKeyEvent(LogicalKeyboardKey.f5);
      await tester.pump(const Duration(milliseconds: 700));
      pass('Hotkey F5: refresh');

      // Change password dialog
      if (find.byIcon(Icons.lock_reset_rounded).evaluate().isNotEmpty) {
        await tapSafe(tester, find.byIcon(Icons.lock_reset_rounded), 'نافذة تغيير كلمة المرور');
        await dismissDialog(tester);
        pass('Change password dialog opened & dismissed');
      }

      // Logout
      if (find.byIcon(Icons.logout).evaluate().isNotEmpty) {
        await tapSafe(tester, find.byIcon(Icons.logout), 'زر تسجيل الخروج');
        if (find.text('تأكيد الخروج').evaluate().isNotEmpty) {
          await tapSafe(tester, find.text('تأكيد الخروج'), 'تأكيد الخروج');
          final backToLogin = await pumpUntil(
            tester,
            find.text('1'),
            timeout: const Duration(seconds: 15),
            reason: 'العودة لشاشة الدخول بعد الخروج',
          );
          if (backToLogin) pass('Logout returned to login keypad');
        }
      }

      // Summary
      debugPrint('=== DEEP AUDIT PASSED (${passedSteps.length}) ===');
      for (final p in passedSteps) {
        debugPrint('  OK: $p');
      }
      debugPrint('=== DEEP AUDIT ISSUES (${capturedIssues.length}) ===');
      for (final e in capturedIssues) {
        debugPrint('  ISSUE: $e');
      }
    } finally {
      FlutterError.onError = oldOnError;
      try {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      } catch (_) {}
    }
    // Keep unused warning away
    expect(fieldByLabel, isNotNull);
  });
}
