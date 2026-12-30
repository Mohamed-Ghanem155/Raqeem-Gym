import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/services/day_pass_service.dart';
import 'package:gym/core/services/locker_service.dart';
import 'package:gym/core/services/shift_service.dart';
import 'package:gym/features/members/data/datasources/members_local_data_source.dart';
import 'package:gym/features/members/data/models/member_model.dart';
import 'package:gym/features/pt/data/datasources/pt_local_data_source.dart';
import 'package:gym/features/pt/data/models/pt_subscription_model.dart';
import 'package:gym/features/shifts/domain/entities/shift.dart';
import 'package:gym/features/subscriptions/data/datasources/subscriptions_local_data_source.dart';

/// عيب 3: الإيرادات التلقائية لازم تتسجل بطريقة الدفع الحقيقية،
/// مش «نقدي» دايماً، عشان الدرج ما يطلعش عجز وهمي عند التقفيل.
void main() {
  late Directory tempDir;
  late Database db;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('gym_paymethod_');
    DatabaseHelper.pathOverride =
        '${tempDir.path}${Platform.pathSeparator}gym_database.db';
    db = await DatabaseHelper.instance.database;
    await db.delete('payments');
    await db.delete('subscriptions');
    await db.delete('pt_subscriptions');
    await db.delete('lockers');
    await db.delete('members');
    await db.delete('trainers');
    await db.delete('attendance');
  });

  tearDown(() async {
    await DatabaseHelper.instance.close();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<Map<String, Object?>> onlyPayment() async {
    final rows = await db.query('payments', orderBy: 'id ASC');
    expect(rows.length, 1);
    return rows.first;
  }

  test('اشتراك عضو جديد بانستاباي يتسجل انستاباي لحد القرش', () async {
    await MembersLocalDataSourceImpl(database: db).addMember(
      const MemberModel(
        name: 'عضو جديد',
        phone: '01000000011',
        subscriptionType: 'شهر',
        startDate: '2026-12-31',
        endDate: '2027-01-30',
        status: 'نشط',
        initialPrice: 300.50,
        paymentMethod: 'انستاباي',
      ),
    );
    final p = await onlyPayment();
    expect(p['paymentMethod'], 'انستاباي');
    expect((p['amount'] as num).toDouble(), 300.50);
    expect(p['type'], 'إيراد');
  });

  test('تجديد اشتراك بمحفظة يتسجل محفظة', () async {
    final memberId = await db.insert('members', {
      'code': 'M-1',
      'name': 'عضو',
      'subscriptionType': 'شهر',
      'startDate': '2026-12-01',
      'endDate': '2026-12-31',
      'status': 'نشط',
    });
    await SubscriptionsLocalDataSourceImpl(database: db).renewSubscription(
      memberId,
      'شهر',
      300,
      '2027-01-30',
      paymentMethod: 'محفظة',
    );
    final p = await onlyPayment();
    expect(p['paymentMethod'], 'محفظة');
    expect((p['amount'] as num).toDouble(), 300.0);
  });

  test('اشتراك PT بانستاباي يتسجل انستاباي', () async {
    final memberId = await db.insert('members', {
      'code': 'M-2',
      'name': 'عضو',
      'subscriptionType': 'شهر',
      'startDate': '2026-12-01',
      'endDate': '2027-01-01',
      'status': 'نشط',
    });
    final trainerId = await db.insert('trainers', {'name': 'كابتن'});
    await PtLocalDataSourceImpl(database: db).addPtSubscription(
      PtSubscriptionModel(
        memberId: memberId,
        memberName: 'عضو',
        trainerId: trainerId,
        trainerName: 'كابتن',
        packageType: '10 حصص',
        totalSessions: 10,
        price: 850.75,
        startDate: '2026-12-31',
        endDate: '2027-01-31',
        paymentMethod: 'انستاباي',
      ),
    );
    final p = await onlyPayment();
    expect(p['paymentMethod'], 'انستاباي');
    expect((p['amount'] as num).toDouble(), 850.75);
  });

  test('إيجار وتجديد لوكر بطريقة الدفع الحقيقية', () async {
    final lockerId = await db.insert('lockers', {
      'lockerNumber': 'P1',
      'section': 'صالة رجال',
      'status': 'available',
    });
    final service = LockerService(database: db);
    await service.rentLocker(
      lockerId: lockerId,
      lockerNumber: 'P1',
      memberName: 'عضو',
      memberPhone: '01000000012',
      startDate: DateTime.now(),
      endDate: DateTime.now().add(const Duration(days: 30)),
      rentalFee: 150,
      depositFee: 50,
      paymentMethod: 'انستاباي',
    );
    var rows = await db.query('payments', orderBy: 'id ASC');
    expect(rows.length, 2, reason: 'إيجار إيراد + تأمين أمانة');
    expect(rows.every((r) => r['paymentMethod'] == 'انستاباي'), isTrue);

    await db.delete('payments');
    await service.renewLocker(
      lockerId: lockerId,
      lockerNumber: 'P1',
      newEndDate: DateTime.now().add(const Duration(days: 60)),
      renewalFee: 150,
      paymentMethod: 'محفظة',
    );
    final p = await onlyPayment();
    expect(p['paymentMethod'], 'محفظة');
  });

  test('تذكرة يوم بمحفظة تتسجل محفظة', () async {
    await DayPassService(database: db).issueDayPass(
      visitorName: 'زائر',
      price: 50,
      paymentMethod: 'محفظة',
    );
    final p = await onlyPayment();
    expect(p['paymentMethod'], 'محفظة');
  });

  test('الوردية: الانستاباي برّه الدرج ويبان منفصل، النقدي بس يدخل', () async {
    final now = DateTime.now();
    final today = now.toIso8601String().substring(0, 10);
    Future<void> pay(double amount, String method) => db.insert('payments', {
          'description': 'تيست',
          'amount': amount,
          'date': today,
          'createdAt': now.toIso8601String(),
          'paymentMethod': method,
          'type': 'إيراد',
        });
    await pay(300, 'انستاباي');
    await pay(200.25, 'نقدي');

    final shift = Shift(
      cashierName: 'كاشير',
      openedAt: now.subtract(const Duration(hours: 1)).toIso8601String(),
      openingCash: 100,
    );
    final fin = await ShiftService(db).calculateShiftFinancials(shift);
    expect(fin['totalRevenue'], 500.25);
    expect(fin['cashRevenue'], 200.25);
    expect(fin['cardRevenue'], 300.0, reason: 'غير النقدي يبان منفصل');
    expect(fin['expectedCash'], 300.25,
        reason: '100 عهدة + 200.25 نقدي بس — مفيش عجز وهمي 300');
  });
}
