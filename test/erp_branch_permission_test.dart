import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/services/branch_scope_service.dart';
import 'package:gym/core/services/gym_erp_service.dart';
import 'package:gym/core/services/permission_service.dart';
import 'package:gym/features/members/data/datasources/members_local_data_source.dart';

/// اختبارات التوسعة الجديدة: عزل الفروع، إنفاذ الصلاحيات، واتساق الخزينة.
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
    tempDir = Directory.systemTemp.createTempSync('gym_erp_');
    DatabaseHelper.pathOverride =
        '${tempDir.path}${Platform.pathSeparator}gym_database.db';
    db = await DatabaseHelper.instance.database;
    for (final table in [
      'members', 'payments', 'attendance', 'shifts', 'pos_orders',
      'expenses', 'treasury_transactions', 'salary_payments',
      'employee_advances', 'employees', 'purchases', 'purchase_items',
      'suppliers', 'role_permissions', 'app_settings', 'audit_log',
      'day_passes', 'subscriptions',
    ]) {
      await db.delete(table);
    }
  });

  tearDown(() async {
    await DatabaseHelper.instance.close();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('الفرع النشط', () {
    test('يعود للفرع الرئيسي ثم يحترم التحديث الصريح', () async {
      final scope = BranchScopeService(database: db);
      final branches = await scope.branches();
      expect(branches, isNotEmpty);

      final mainId = await scope.activeBranchId();
      expect(mainId, isNotNull);

      final secondId = await db.insert('gym_branches', {
        'name': 'فرع ثانٍ للاختبار',
        'isMain': 0,
        'status': 'نشط',
      });
      await scope.setActiveBranch(secondId);
      expect(await scope.activeBranchId(), secondId);
    });
  });

  group('الصلاحيات', () {
    test('الافتراضي: المدير يملك ERP والكاشير لا يملك', () async {
      final permissions = PermissionService(database: db);
      expect(await permissions.has('erp', role: 'admin'), isTrue);
      expect(await permissions.has('erp', role: 'receptionist'), isFalse);
      expect(await permissions.has('pos', role: 'receptionist'), isTrue);
    });

    test('صفrole_permissions يتجاوز الافتراضي', () async {
      await db.insert('role_permissions', {
        'role': 'receptionist',
        'permission': 'erp',
        'allowed': 1,
      });
      final permissions = PermissionService(database: db);
      expect(await permissions.has('erp', role: 'receptionist'), isTrue);
    });
  });

  group('اتساق الخزينة', () {
    test('صرف الراتب ينشئ قيد مصروف ويخصم رصيد الخزنة الرئيسية', () async {
      final erp = GymErpService(database: db);
      final employeeId = await erp.addEmployee(
        name: 'موظف اختبار',
        salary: 1000,
      );
      final main = await db.query('treasuries', where: 'isMain = 1');
      final treasuryId = (main.first['id'] as num).toInt();
      await db.update(
        'treasuries',
        {'balance': 5000.0},
        where: 'id = ?',
        whereArgs: [treasuryId],
      );

      await erp.paySalary(employeeId: employeeId, amount: 1000, period: '2026-11');

      final salaryRows = await db.query('salary_payments');
      expect(salaryRows.length, 1);

      final expensePayments = await db.query(
        'payments',
        where: "type = 'مصروف'",
      );
      expect(expensePayments.length, 1);
      expect((expensePayments.first['amount'] as num).toDouble(), 1000.0);

      final tx = await db.query(
        'treasury_transactions',
        where: "type = 'salary'",
      );
      expect(tx.length, 1);

      final after = await db.query(
        'treasuries',
        where: 'id = ?',
        whereArgs: [treasuryId],
      );
      expect((after.first['balance'] as num).toDouble(), 4000.0);
    });

    test('التحويل يرفض الرصيد غير الكافي', () async {
      final erp = GymErpService(database: db);
      final a = await erp.addTreasury(name: 'خزنة أ');
      final b = await erp.addTreasury(name: 'خزنة ب');
      expect(
        () => erp.transferBetweenTreasuries(fromId: a, toId: b, amount: 50),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('تذكرة اليوم من ERP', () {
    test('الإصدار ينشئ عضواً وحضوراً ودفعة وسجلاً ذرّياً', () async {
      final erp = GymErpService(database: db);
      final id = await erp.addDayPass(
        memberName: 'زائر ERP',
        price: 75,
        paymentMethod: 'فيزا',
      );
      expect(id, greaterThan(0));

      final members = await db.query(
        'members',
        where: 'name = ?',
        whereArgs: ['زائر ERP'],
      );
      expect(members.length, 1);

      final attendance = await db.query('attendance');
      expect(attendance.length, 1);

      final payments = await db.query('payments');
      expect(payments.length, 1);
      expect(payments.first['paymentMethod'], 'فيزا');

      final passes = await db.query('day_passes');
      expect(passes.length, 1);
    });
  });

  group('عزل بيانات الأعضاء', () {
    test('getMembers يعرض أعضاء الفرع النشط فقط', () async {
      final scope = BranchScopeService(database: db);
      final branches = await scope.branches();
      final first = (branches.first['id'] as num).toInt();
      final second = branches.length > 1
          ? (branches.last['id'] as num).toInt()
          : await db.insert('gym_branches', {
              'name': 'فرع ثانٍ',
              'isMain': 0,
              'status': 'نشط',
            });
      await scope.setActiveBranch(first);

      final source = MembersLocalDataSourceImpl(database: db);
      await db.insert('members', {
        'name': 'عضو الفرع الأول',
        'subscriptionType': 'شهري',
        'startDate': '2026-11-01',
        'endDate': '2026-12-01',
        'status': 'نشط',
        'branchId': first,
      });
      await db.insert('members', {
        'name': 'عضو الفرع الآخر',
        'subscriptionType': 'شهري',
        'startDate': '2026-11-01',
        'endDate': '2026-12-01',
        'status': 'نشط',
        'branchId': second,
      });

      final members = await source.getMembers();
      expect(members.length, 1);
      expect(members.first.name, 'عضو الفرع الأول');
    });
  });
}
