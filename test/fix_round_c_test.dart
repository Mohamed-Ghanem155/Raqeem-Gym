import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/services/auth_service.dart';
import 'package:gym/core/services/branch_scope_service.dart';
import 'package:gym/core/services/follow_up_automation_service.dart';
import 'package:gym/core/services/gym_branches_service.dart';
import 'package:gym/core/services/gym_erp_service.dart';
import 'package:gym/core/services/gym_profile_service.dart';
import 'package:gym/core/services/licensing_service.dart';
import 'package:gym/core/services/secure_crypto_service.dart';
import 'package:gym/core/services/thermal_printer_service.dart';
import 'package:gym/core/utils/input_validators.dart';
import 'package:gym/features/layout/presentation/widgets/sidebar_widget.dart';
import 'package:gym/features/license/presentation/widgets/license_activation_dialog.dart';
import 'package:gym/injection_container.dart';

/// إصلاحات قسم C: ERP/فروع/إعدادات/نسخ/BI/خروج.
void main() {
  late Directory tempDir;
  late Database db;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  tearDownAll(() async {
    await DatabaseHelper.instance.close();
  });

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('gym_fix_c_');
    DatabaseHelper.pathOverride =
        '${tempDir.path}${Platform.pathSeparator}gym_database.db';
    db = await DatabaseHelper.instance.database;
    for (final table in [
      'members', 'attendance', 'expenses', 'treasury_transactions',
      'salary_payments', 'employee_advances', 'employees', 'purchases',
      'purchase_items', 'suppliers', 'app_settings', 'audit_log',
      'day_passes', 'subscriptions', 'treasuries', 'gym_halls',
    ]) {
      await db.delete(table);
    }
    await db.insert('treasuries', {
      'name': 'الخزنة الرئيسية', 'type': 'cash', 'balance': 0.0,
      'isMain': 1, 'isActive': 1,
    });
  });

  tearDown(() async {
    await sl.reset();
    await DatabaseHelper.instance.close();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('C-D4/D5 سجلات قديمة بلا فرع', () {
    test('موظف قديم branchId=NULL يظهر، والجديد يُربط بالفرع النشط', () async {
      final erp = GymErpService(database: db);
      final mainId = await BranchScopeService(database: db).activeBranchId();
      await db.insert('employees', {
        'name': 'EmpOld', 'salary': 3000, 'branchId': null, 'isActive': 1,
      });
      final visible = await erp.getEmployees(branchId: mainId);
      expect(visible.map((e) => e['name']), contains('EmpOld'));

      await erp.addEmployee(name: 'EmpNew', salary: 1000);
      final rows = await db.query('employees',
          where: 'name = ?', whereArgs: ['EmpNew']);
      expect(rows.first['branchId'], mainId);
    });

    test('صالة قديمة branchId=NULL تظهر لفرعها وتُربط بالرئيسي عند الفتح',
        () async {
      final branches = GymBranchesService(database: db);
      final mainId = await BranchScopeService(database: db).activeBranchId();
      await db.insert('gym_halls', {
        'name': 'HallOld', 'branchId': null, 'capacity': 15,
        'type': 'fitness', 'status': 'نشط',
      });
      final halls = await branches.getHalls(branchId: mainId);
      expect(halls.map((h) => h.name), contains('HallOld'));

      // إعادة فتح القاعدة: backfill يربطها بالفرع الرئيسي.
      await DatabaseHelper.instance.close();
      db = await DatabaseHelper.instance.database;
      final rows = await db.query('gym_halls',
          where: 'name = ?', whereArgs: ['HallOld']);
      expect(rows.first['branchId'], mainId);
    });
  });

  group('C-D6 شيبس عدّ ERP', () {
    test('إشعار التغيير ينطلق عند إضافة/حذف مورد وخزنة', () async {
      final erp = GymErpService(database: db);
      var notifications = 0;
      erp.changes.addListener(() => notifications++);
      final supplierId = await erp.addSupplier(name: 'مورد');
      await erp.addTreasury(name: 'خزنة بنك', type: 'bank');
      await erp.deleteSupplier(supplierId);
      expect(notifications, greaterThanOrEqualTo(3));
    });

  });

  group('C-D7 تحقق المدخلات', () {
    test('إيميل وهاتف مورد غلط يُرفضان ولا يُحفظان', () async {
      final erp = GymErpService(database: db);
      await expectLater(
        erp.addSupplier(name: 'مورد', email: 'bad-email'),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        erp.addSupplier(name: 'مورد', phone: 'abc'),
        throwsA(isA<ArgumentError>()),
      );
      expect(await erp.getSuppliers(), isEmpty);
      await erp.addSupplier(
          name: 'مورد سليم', email: 'a@b.com', phone: '01000000001');
      expect((await erp.getSuppliers()).length, 1);
    });

    test('هاتف الجيم abc يُرفض', () async {
      final profile = GymProfileService(database: db);
      await expectLater(
        profile.updateProfile(profile.current.copyWith(phone: 'abc')),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('طابعة شبكة badhost تُرفض والعنوان السليم يُطبع بمنفذ افتراضي',
        () async {
      final printer = ThermalPrinterService(database: db);
      await expectLater(
        printer.setNetworkPrinter('badhost'),
        throwsA(isA<ArgumentError>()),
      );
      await printer.setNetworkPrinter('192.168.1.50');
      expect(await printer.networkPrinter(), '192.168.1.50:9100');
      await printer.setNetworkPrinter('printer.local:9100');
      expect(await printer.networkPrinter(), 'printer.local:9100');
      await printer.setNetworkPrinter('');
      expect(await printer.networkPrinter(), '');
    });

    test('PIN أرقام فقط 4 خانات', () {
      expect(InputValidators.pinError('12ab'), isNotNull);
      expect(InputValidators.pinError('123'), isNotNull);
      expect(InputValidators.pinError('1234'), isNull);
      expect(InputValidators.phoneError('abc'), isNotNull);
      expect(InputValidators.phoneError('01000000001'), isNull);
      expect(InputValidators.emailError('bad-email'), isNotNull);
      expect(InputValidators.emailError(''), isNull);
    });
  });

  group('C-D8/D9 طابعة ودرج صادقان واختيارات ثابتة', () {
    test('Print to File طابعة وهمية لا تُدّعى نجاحًا', () async {
      expect(
          ThermalPrinterService.isVirtualPrinterName('Print to File'), isTrue);
      final printer = ThermalPrinterService(database: db);
      final result = await printer.testPrintAndDrawer();
      expect(result.ok, isFalse);
      expect(result.message, contains('طابعة'));
      expect(result.message, isNot(contains('بنجاح')));
    });

    test('منفذ درج 2 وورق 58 يثبتان ويُقرآن بعد إعادة الإنشاء', () async {
      var printer = ThermalPrinterService(database: db);
      await printer.setDrawerPort(2);
      await printer.setPaperWidth(58);
      printer = ThermalPrinterService(database: db);
      expect(await printer.drawerPort(), 2);
      expect(await printer.paperWidth(), 58);
    });
  });

  group('C-D10 ديالوج ترخيص الإعدادات', () {
    testWidgets('نسخ الكود له تأكيد ظاهر والتفعيل الفارغ/الغلط برسالة عربية',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      sl.registerSingleton<LicensingService>(
          LicensingService(database: db));
      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: LicenseActivationDialog()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.text('نسخ الكود'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('تم نسخ كود الجهاز'), findsWidgets);

      await tester.tap(find.textContaining('تفعيل البرنامج الآن'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('الصق كود الترخيص'), findsWidgets);

      await tester.enterText(find.byType(TextField).first, 'invalid-token');
      await tester.runAsync(() async {
        await tester.tap(find.textContaining('تفعيل البرنامج الآن'));
        await Future<void>.delayed(const Duration(seconds: 2));
      });
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('كود الترخيص غير صحيح'), findsWidgets);
      expect(find.textContaining('JWT'), findsNothing);
    });
  });

  group('نسخ احتياطي ورسائل خام', () {
    test('مفتاح تشفير غلط رسالة عربية لا FormatException خام', () async {
      await expectLater(
        SecureCryptoService().importKeyBase64('badkey'),
        throwsA(predicate((e) =>
            e is ArgumentError && e.toString().contains('المفتاح غير صحيح'))),
      );
      await expectLater(
        SecureCryptoService()
            .importKeyBase64(base64.encode([1, 2, 3])),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('خطأ DBus portal يتحول لرسالة عربية مفهومة', () {
      final message = InputValidators.friendlyError(
        Exception('DBus error: org.freedesktop.portal.FileChooser failed'),
        fallback: 'تعذّر فتح نافذة اختيار الملف',
      );
      expect(message, contains('اختيار الملف'));
      expect(message, isNot(contains('DBus')));
      expect(message, isNot(contains('portal')));
    });
  });

  group('خروج', () {
    testWidgets('أيقونة الخروج منطقة دوس كبيرة وتعمل', (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      sl.registerSingleton<AuthService>(AuthService(database: db));
      sl.registerSingleton<GymProfileService>(
          GymProfileService(database: db));
      sl.registerSingleton<LicensingService>(
          LicensingService(database: db));
      var logouts = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SidebarWidget(
                selectedIndex: 0,
                onItemSelected: (_) {},
                onLogout: () => logouts++,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      final logoutButton = find.ancestor(
        of: find.byIcon(Icons.logout),
        matching: find.byType(IconButton),
      );
      expect(logoutButton, findsOneWidget);
      final size = tester.getSize(logoutButton);
      expect(size.width, greaterThanOrEqualTo(40));
      expect(size.height, greaterThanOrEqualTo(40));
      await tester.tap(logoutButton);
      expect(logouts, 1);
    });
  });

  group('C-D13 BI', () {
    test('جمهور التسرب لا يشمل عضوًا جديدًا ولا زائر يومي', () async {
      final now = DateTime.now();
      String d(DateTime x) => x.toIso8601String().substring(0, 10);
      Future<int> member(String name, DateTime start, String type) =>
          db.insert('members', {
            'name': name, 'phone': '01000000001', 'subscriptionType': type,
            'startDate': d(start),
            'endDate': d(now.add(const Duration(days: 30))),
            'status': 'نشط',
          });
      await member('جديد اليوم', now, 'شهر');
      await member('غائب قديم', now.subtract(const Duration(days: 40)), 'شهر');
      final activeId =
          await member('يحضر', now.subtract(const Duration(days: 40)), 'شهر');
      await member(
          'زائر يومي', now.subtract(const Duration(days: 40)), 'دخول يومي');
      await db.insert('attendance', {
        'memberId': activeId, 'date': d(now), 'time': '10:00',
      });
      final audience = await FollowUpAutomationService(database: db)
          .getInactiveMembers(absentDays: 7);
      expect(audience.map((m) => m['name']), ['غائب قديم']);
    });
  });

  group('رسائل ERP والاختيارات', () {
    test('مشترى إجمالي غلط أو مدفوع أكبر من الإجمالي يُرفض برسالة', () async {
      final erp = GymErpService(database: db);
      await expectLater(
        erp.addPurchase(supplierName: 'مورد', total: -100, paid: 0),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        erp.addPurchase(supplierName: 'مورد', total: 100, paid: 9999),
        throwsA(isA<ArgumentError>()),
      );
      expect(await erp.getPurchases(), isEmpty);
    });

    test('تحويل من رصيد صفر يُرفض برسالة عربية واضحة', () async {
      final erp = GymErpService(database: db);
      final main = (await erp.getTreasuries()).first;
      final otherId = await erp.addTreasury(name: 'أخرى', type: 'bank');
      await expectLater(
        erp.transferBetweenTreasuries(
            fromId: main['id'] as int, toId: otherId, amount: 10),
        throwsA(predicate(
            (e) => e.toString().contains('رصيد الخزنة المصدر غير كافٍ'))),
      );
    });

    test('نوع خزينة بنك يثبت، وخزنة مصروف رئيسية تثبت', () async {
      final erp = GymErpService(database: db);
      await erp.addTreasury(name: 'خزنة البنك', type: 'bank');
      final treasuries = await erp.getTreasuries();
      expect(
        treasuries.firstWhere((t) => t['name'] == 'خزنة البنك')['type'],
        'bank',
      );
      await erp.addExpense(
          amount: 75.25, categoryName: 'إيجار', treasuryName: 'الخزنة الرئيسية');
      final expenses = await erp.getExpenses();
      expect(expenses.first['treasuryName'], 'الخزنة الرئيسية');
    });
  });
}
