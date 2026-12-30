import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/services/locker_service.dart';
import 'package:gym/core/services/shift_service.dart';
import 'package:gym/features/reports/data/datasources/reports_local_data_source.dart';
import 'package:gym/features/shifts/domain/entities/shift.dart';

/// عيب 5: تأمين اللوكر أمانة قابلة للرد، مش إيراد.
/// الإيجار بس هو الإيراد، والتأمين يبان «أمانة» وردّه مش مصروف.
void main() {
  late Directory tempDir;
  late Database db;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('gym_deposit_');
    DatabaseHelper.pathOverride =
        '${tempDir.path}${Platform.pathSeparator}gym_database.db';
    db = await DatabaseHelper.instance.database;
    await db.delete('payments');
    await db.delete('lockers');
  });

  tearDown(() async {
    await DatabaseHelper.instance.close();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<double> sumByType(String type) async {
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(amount),0) AS total FROM payments WHERE type = ?',
      [type],
    );
    return (rows.first['total'] as num).toDouble();
  }

  Future<int> addLocker(String number) => db.insert('lockers', {
        'lockerNumber': number,
        'section': 'صالة رجال',
        'status': 'available',
      });

  test('إيجار 100 + تأمين 50: الإيراد 100 بس والتأمين أمانة 50', () async {
    final lockerId = await addLocker('D1');
    await LockerService(database: db).rentLocker(
      lockerId: lockerId,
      lockerNumber: 'D1',
      memberName: 'عضو',
      memberPhone: '01000000001',
      startDate: DateTime.now(),
      endDate: DateTime.now().add(const Duration(days: 30)),
      rentalFee: 100.25,
      depositFee: 50.50,
    );

    expect(await sumByType('إيراد'), 100.25,
        reason: 'التأمين لا يدخل الإيراد');
    expect(await sumByType('أمانة'), 50.50,
        reason: 'التأمين يبان أمانة مستقلة');

    final today = DateTime.now().toIso8601String().substring(0, 10);
    final report =
        await ReportsLocalDataSourceImpl(database: db)
            .getReportsSummary(today, today);
    expect(report.totalIncome, 100.25);
    expect(report.totalExpenses, 0.0);
  });

  test('رد التأمين مش مصروف، والأمانة ترجع صفر', () async {
    final lockerId = await addLocker('D2');
    final service = LockerService(database: db);
    await service.rentLocker(
      lockerId: lockerId,
      lockerNumber: 'D2',
      memberName: 'عضو',
      memberPhone: '01000000002',
      startDate: DateTime.now(),
      endDate: DateTime.now().add(const Duration(days: 30)),
      rentalFee: 100,
      depositFee: 50,
    );
    await service.releaseLocker(
      lockerId: lockerId,
      lockerNumber: 'D2',
      refundDeposit: true,
      depositAmount: 50,
      memberName: 'عضو',
    );

    expect(await sumByType('إيراد'), 100.0);
    expect(await sumByType('مصروف'), 0.0,
        reason: 'رد الأمانة مش مصروف');
    expect(await sumByType('أمانة'), 0.0,
        reason: 'الأمانة دخلت 50 وخرجت 50');
  });

  test('تأمين قديم اتسجل إيراد قبل الإصلاح: ردّه يفضل مصروف عشان العمر كله يظبط',
      () async {
    // محاكاة سجل قديم: إيجار+تأمين في سطر إيراد واحد (150)
    final lockerId = await addLocker('D3');
    await db.update(
      'lockers',
      {'status': 'rented', 'rentalFee': 100.0, 'depositFee': 50.0},
      where: 'id = ?',
      whereArgs: [lockerId],
    );
    await db.insert('payments', {
      'description': 'إيجار دولاب #D3 - عضو (إيجار: 100.0 + تأمين: 50.0)',
      'amount': 150.0,
      'date': DateTime.now().toIso8601String().substring(0, 10),
      'createdAt': DateTime.now().toIso8601String(),
      'paymentMethod': 'نقدي',
      'type': 'إيراد',
    });

    await LockerService(database: db).releaseLocker(
      lockerId: lockerId,
      lockerNumber: 'D3',
      refundDeposit: true,
      depositAmount: 50,
      memberName: 'عضو',
    );

    // 150 إيراد قديم - 50 مصروف رد = 100 صافي عمر الإيجار، من غير إعادة كتابة التاريخ
    expect(await sumByType('إيراد'), 150.0);
    expect(await sumByType('مصروف'), 50.0);
    expect(await sumByType('أمانة'), 0.0);
  });

  test('الدرج: تأمين نقدي يدخل الدرج فعلياً بس مش إيراد، ومصروف انستاباي ما يخصمش',
      () async {
    final now = DateTime.now();
    final today = now.toIso8601String().substring(0, 10);
    Future<void> pay(String type, double amount, String method) =>
        db.insert('payments', {
          'description': 'تيست',
          'amount': amount,
          'date': today,
          'createdAt': now.toIso8601String(),
          'paymentMethod': method,
          'type': type,
        });

    await pay('إيراد', 100, 'نقدي');
    await pay('أمانة', 50, 'نقدي');
    await pay('مصروف', 40, 'انستاباي');

    final shift = Shift(
      cashierName: 'كاشير',
      openedAt: now.subtract(const Duration(hours: 1)).toIso8601String(),
      openingCash: 100,
    );
    final fin = await ShiftService(db).calculateShiftFinancials(shift);

    expect(fin['totalRevenue'], 100.0, reason: 'الأمانة مش إيراد وردية');
    expect(fin['cashDeposits'], 50.0);
    expect(fin['expectedCash'], 250.0,
        reason: '100 عهدة + 100 نقدي + 50 تأمين نقدي، ومصروف الانستاباي برّه الدرج');
  });
}
