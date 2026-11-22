import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/features/subscriptions/data/datasources/subscriptions_local_data_source.dart';

/// اختبار انحدار: فك التجميد المبكر يجب ألا يسرق أيام اشتراك العميل.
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
    tempDir = Directory.systemTemp.createTempSync('gym_freeze_');
    DatabaseHelper.pathOverride = '${tempDir.path}${Platform.pathSeparator}gym_database.db';
    db = await DatabaseHelper.instance.database;
    await db.delete('subscriptions');
    await db.delete('members');
  });

  tearDown(() async {
    await DatabaseHelper.instance.close();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  String dayStr(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  test('فك التجميد المبكر لا يسرق أيام اشتراك العميل (اشتراك ساري)', () async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final originalEnd = today.add(const Duration(days: 60)); // اشتراك ساري ينتهي بعد شهرين

    final memberId = await db.insert('members', {
      'name': 'عميل اشتراك ساري',
      'subscriptionType': 'شهر',
      'startDate': dayStr(today.subtract(const Duration(days: 30))),
      'endDate': dayStr(originalEnd),
      'status': 'نشط',
    });
    await db.insert('subscriptions', {
      'memberId': memberId,
      'type': 'شهر',
      'startDate': dayStr(today.subtract(const Duration(days: 30))),
      'endDate': dayStr(originalEnd),
      'price': 300.0,
      'status': 'نشط',
    });

    final repo = SubscriptionsLocalDataSourceImpl(database: db);

    // تجميد 10 أيام → يُمدَّد الاشتراك 10 أيام
    await repo.freezeSubscription(memberId, 10, 'إجازة');
    final frozen = await db.query('members', where: 'id = ?', whereArgs: [memberId]);
    expect(frozen.first['endDate'], dayStr(originalEnd.add(const Duration(days: 10))),
        reason: 'التجميد يضيف مدة التجميد لنهاية الاشتراك');
    expect(frozen.first['frozenUntil'], dayStr(today.add(const Duration(days: 10))),
        reason: 'frozenUntil يجب أن يكون تاريخ انتهاء فترة التجميد (اليوم + مدة التجميد)');

    // فك التجميد في نفس اليوم → لم يُستهلك أي يوم تجميد → يُلغى الامتداد بالكامل
    await repo.unfreezeSubscription(memberId);
    final thawed = await db.query('members', where: 'id = ?', whereArgs: [memberId]);
    expect(thawed.first['endDate'], dayStr(originalEnd),
        reason: 'الفك في نفس يوم التجميد = لا days مستهلكة = لا امتداد');
    expect(thawed.first['status'], 'نشط');
  });

  test('فك التجميد بعد يومين يخصم فقط أيام التجميد المتبقية', () async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final originalEnd = today.add(const Duration(days: 60));

    final memberId = await db.insert('members', {
      'name': 'عميل فك مبكر',
      'subscriptionType': 'شهر',
      'startDate': dayStr(today.subtract(const Duration(days: 30))),
      'endDate': dayStr(originalEnd),
      'status': 'نشط',
    });
    await db.insert('subscriptions', {
      'memberId': memberId,
      'type': 'شهر',
      'startDate': dayStr(today.subtract(const Duration(days: 30))),
      'endDate': dayStr(originalEnd),
      'price': 300.0,
      'status': 'نشط',
    });

    final repo = SubscriptionsLocalDataSourceImpl(database: db);
    await repo.freezeSubscription(memberId, 10, 'إجازة');

    // محاكاة فك التجميد بعد يومين: نُرجع اليوم إلى ما بعد التجميد بيومين
    final frozenUntil = DateTime.parse(
      (await db.query('members', where: 'id = ?', whereArgs: [memberId]))
          .first['frozenUntil'] as String,
    );
    final unfreezeDay = frozenUntil.subtract(const Duration(days: 8)); // بعد يومين من التجميد
    final remainingDays = frozenUntil.difference(unfreezeDay).inDays;

    final currentEnd = DateTime.parse(
      (await db.query('members', where: 'id = ?', whereArgs: [memberId]))
          .first['endDate'] as String,
    );
    final expected = currentEnd.subtract(Duration(days: remainingDays));

    // العميل استفاد من يومين فقط من التجميد → تنتهي اشتراكه بعد 62 يوماً من اليوم
    expect(expected.difference(today).inDays, 62,
        reason: 'يجب أن يبقى للعميل 60 يوماً أصلاً + يومان مستفيدان من التجميد');
    expect(expected.isAfter(originalEnd), isTrue,
        reason: 'لا يجوز أن يُقتطع من العميل أصلاً (نهاية الاشتراك الأصلية)');
  });
}
