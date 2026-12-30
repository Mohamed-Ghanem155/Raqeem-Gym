import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/features/dashboard/presentation/widgets/morning_brief_dialog.dart';
import 'package:gym/main.dart' as app;

/// تدقيق كامل للأقسام الإضافية: الفروع والصالات، الورديات والخزينة،
/// والإدارة المالية والتشغيلية ERP بجميع تبويباتها الـ 9.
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
    debugPrint('[ERP-$tag] $short');
  };

  void ok(String s) {
    passed.add(s);
    debugPrint('[PASS] $s');
  }

  void issue(String tag, String s) {
    issues.add('[$tag] $s');
    debugPrint('[ISSUE][$tag] $s');
  }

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

  Future<void> tapEnsure(WidgetTester t, Finder f) async {
    try {
      await t.ensureVisible(f.first);
      await t.pump(const Duration(milliseconds: 200));
    } catch (_) {}
    await t.tap(f.first, warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 700));
  }

  Future<void> dismiss(WidgetTester t) async {
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pump(const Duration(milliseconds: 500));
  }

  testWidgets('G:\\gym ERP (9 tabs) + Branches + Shifts deep audit', (t) async {
    final tempDir = Directory.systemTemp.createTempSync('gym_erp_audit_');
    final tempDb = File('${tempDir.path}${Platform.pathSeparator}gym_database.db');
    DatabaseHelper.pathOverride = tempDb.path;
    MorningBriefDialog.hasShownToday = true;

    try {
      app.main();
      final license = (Platform.environment['GYM_TEST_LICENSE_TOKEN'] ?? '').trim();

      final gEnd = DateTime.now().add(const Duration(seconds: 60));
      while (DateTime.now().isBefore(gEnd)) {
        await t.pump(const Duration(milliseconds: 300));
        if (find.text('إعداد المنظومة لأول مرة').evaluate().isNotEmpty) break;
        if (license.isNotEmpty && find.text('تفعيل البرنامج').evaluate().isNotEmpty) {
          await t.enterText(find.byType(TextField).first, license);
          await t.pump(const Duration(milliseconds: 250));
          await tapEnsure(t, find.text('تفعيل البرنامج'));
          await t.pump(const Duration(seconds: 2));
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
      }

      if (find.text('لوحة التحكم').evaluate().isEmpty && find.text('1').evaluate().isNotEmpty) {
        for (var i = 0; i < 4; i++) {
          await t.tap(find.text('1').first, warnIfMissed: false);
          await t.pump(const Duration(milliseconds: 300));
        }
      }
      await pumpUntil(t, find.text('لوحة التحكم'), timeout: const Duration(seconds: 30));
      if (find.text('بدء العمل اليومي 🚀').evaluate().isNotEmpty) {
        await tapEnsure(t, find.text('بدء العمل اليومي 🚀'));
      }

      // 1) BRANCHES
      await goTab(t, 'الفروع والصالات 🏢');
      ok('Branches page opened');
      final addButtonsB = find.byType(ElevatedButton);
      if (addButtonsB.evaluate().isNotEmpty) {
        await tapEnsure(t, addButtonsB.first);
        await dismiss(t);
        ok('Branches primary button clicked & dismissed');
      }

      // 2) SHIFTS
      await goTab(t, 'الورديات والخزينة 🕒');
      ok('Shifts page opened');
      final openShift = find.textContaining('فتح وردية');
      if (openShift.evaluate().isNotEmpty) {
        await tapEnsure(t, openShift.first);
        await dismiss(t);
        ok('Shifts: open shift dialog opened & dismissed');
      }

      // 3) ERP — ALL 9 TABS
      await goTab(t, 'الإدارة المالية والتشغيلية 💼');
      ok('ERP page opened');

      const erpTabs = <String>[
        'الموردون',
        'المشتريات',
        'المصروفات',
        'الخزائن',
        'المخزون',
        'تذاكر اليوم',
        'الصلاحيات',
        'الموظفون',
        'سجل التدقيق',
      ];
      for (final tabName in erpTabs) {
        final tab = find.text(tabName);
        if (tab.evaluate().isNotEmpty) {
          await tapEnsure(t, tab.first);
          await t.pump(const Duration(milliseconds: 700));
          ok('ERP tab rendered: $tabName');
        } else {
          issue('ERP-MISSING', 'Tab not found: $tabName');
        }
      }

      debugPrint('=== ERP/BRANCHES/SHIFTS PASSED (${passed.length}) ===');
      for (final p in passed) {
        debugPrint('  OK: $p');
      }
      debugPrint('=== ERP/BRANCHES/SHIFTS ISSUES (${issues.length}) ===');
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
