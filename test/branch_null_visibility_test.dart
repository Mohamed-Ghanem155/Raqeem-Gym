import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/services/branch_scope_service.dart';
import 'package:gym/core/services/gym_erp_service.dart';
import 'package:gym/features/payments/data/datasources/payments_local_data_source.dart';

/// Regression: records saved without branchId (NULL) must stay visible
/// in the active branch lists instead of disappearing (A-D21, C-D1..D3).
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
    tempDir = Directory.systemTemp.createTempSync('gym_branch_null_');
    DatabaseHelper.pathOverride =
        '${tempDir.path}${Platform.pathSeparator}gym_database.db';
    db = await DatabaseHelper.instance.database;
    for (final table in [
      'payments', 'expenses', 'purchases', 'purchase_items',
      'stock_movements', 'suppliers', 'audit_log', 'day_passes',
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

  test('payment without branchId is visible in payments list', () async {
    await db.insert('payments', {
      'amount': 2701.50,
      'type': 'إيراد',
      'description': 'اشتراكات',
      'date': '2026-12-31',
    });
    final payments =
        await PaymentsLocalDataSourceImpl(database: db).getPayments();
    expect(payments.length, 1);
    expect(payments.first.amount, 2701.50);
  });

  test('ERP expense/purchase/stock without branchId are visible', () async {
    final erp = GymErpService(database: db);
    final branchId =
        await BranchScopeService(database: db).activeBranchId();
    expect(branchId, isNotNull);

    await erp.addExpense(amount: 75.25, categoryName: 'اختبار');
    await erp.addPurchase(supplierName: 'مورد اختبار', total: 200, paid: 150);
    await erp.recordStockMovement(productId: 999, type: 'adjust', qtyIn: 3);

    expect((await erp.getExpenses(branchId: branchId)).length, 1);
    expect((await erp.getPurchases(branchId: branchId)).length, 1);
    expect((await erp.getStockMovements(branchId: branchId)).length, 1);
  });
}
