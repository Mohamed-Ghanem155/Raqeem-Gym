import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/services/follow_up_automation_service.dart';
import 'package:gym/core/services/gym_profile_service.dart';
import 'package:gym/core/services/shift_service.dart';
import 'package:gym/features/bi/data/datasources/bi_local_data_source.dart';
import 'package:gym/features/dashboard/data/datasources/dashboard_local_data_source.dart';
import 'package:gym/injection_container.dart';

/// اختبارات لمؤشرات التقارير والوردية والتنبيهات.
void main() {
  late Directory tempDir;
  late Database db;

  String today() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  Future<int> insertMember(String name) async {
    return await db.insert('members', {
      'name': name,
      'subscriptionType': 'شهر',
      'startDate': today(),
      'endDate': today(),
      'status': 'نشط',
    });
  }

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = Directory.systemTemp.createTempSync('gym_metrics_');
    DatabaseHelper.pathOverride = '${tempDir.path}${Platform.pathSeparator}gym_database.db';
  });

  setUp(() async {
    db = await DatabaseHelper.instance.database;
    if (!sl.isRegistered<GymProfileService>()) {
      sl.registerLazySingleton<GymProfileService>(() => GymProfileService(database: db));
    }
    for (final t in [
      'payments',
      'subscriptions',
      'attendance',
      'members',
      'trainers',
      'pt_subscriptions'
    ]) {
      await db.delete(t);
    }
  });

  group('مؤشرات الداشبورد', () {
    test('لا تحسب تذاكر الدخول اليومي كأعضاء جدد', () async {
      await insertMember('عضو شهري');
      await db.insert('members', {
        'name': 'زائر يومي',
        'subscriptionType': 'دخول يومي',
        'startDate': today(),
        'endDate': today(),
        'status': 'نشط',
      });

      final source = DashboardLocalDataSourceImpl(database: db);
      final stats = await source.getDashboardStats();

      expect(stats.newMembersThisMonth, 1, reason: 'زائر الدخول اليومي ليس عضواً جديداً');
    });
  });

  group('الوردية والخزينة', () {
    test('الوردية تحتسب الدفعات بعد فتحها فقط وتقسم النقد عن الكارت', () async {
      final service = ShiftService(db);

      // دفعة نقدية قبل فتح الوردية (لا تُحتسب)
      await db.insert('payments', {
        'description': 'قبل الوردية',
        'amount': 100.0,
        'date': today(),
        'createdAt': DateTime.now().subtract(const Duration(hours: 3)).toIso8601String(),
        'paymentMethod': 'نقدي',
        'type': 'إيراد',
      });

      final shift = await service.openShift(cashierName: 'كاشير', openingCash: 50.0);

      // دفعة نقدية بعد فتح الوردية
      await db.insert('payments', {
        'description': 'نقدي بعد الوردية',
        'amount': 200.0,
        'date': today(),
        'createdAt': DateTime.now().add(const Duration(minutes: 1)).toIso8601String(),
        'paymentMethod': 'نقدي',
        'type': 'إيراد',
      });

      // دفعة كارت بعد فتح الوردية (لا تدخل الدرج)
      await db.insert('payments', {
        'description': 'كارت',
        'amount': 300.0,
        'date': today(),
        'createdAt': DateTime.now().add(const Duration(minutes: 2)).toIso8601String(),
        'paymentMethod': 'فيزا',
        'type': 'إيراد',
      });

      final fin = await service.calculateShiftFinancials(shift);
      expect(fin['totalRevenue'], 500.0, reason: 'كل الإيرادات بعد الفتح');
      expect(fin['cashRevenue'], 200.0);
      expect(fin['cardRevenue'], 300.0);
      expect(fin['expectedCash'], 250.0, reason: 'الدرج = عهدة 50 + نقدي 200');

      await service.closeShift(shiftId: shift.id!, closingCashCounted: 250.0);
    });
  });

  group('مؤشرات BI', () {
    test('عمولة المدرب تُحسب بنسبة 20% (وليس 0.2%)', () async {
      final trainerId = await db.insert('trainers', {
        'name': 'كابتن',
        'specialty': 'لياقة',
        'commissionRate': 0.20,
      });
      await db.insert('pt_subscriptions', {
        'memberId': await insertMember('عضو PT'),
        'trainerId': trainerId,
        'packageType': '12 حصة',
        'totalSessions': 12,
        'completedSessions': 0,
        'price': 1000.0,
        'startDate': today(),
        'endDate': today(),
        'status': 'نشط',
      });

      final source = BiLocalDataSourceImpl(database: db);
      final data = await source.getBiDashboardData();

      expect(data.trainerPerformances.length, 1);
      final perf = data.trainerPerformances.first;
      expect(perf.totalPtRevenue, 1000.0);
      expect(perf.netTrainerEarning, closeTo(200.0, 0.01), reason: '20% من 1000 = 200');
      expect(perf.gymProfitFromTrainer, closeTo(800.0, 0.01));
    });

    test('MRR يحسب أحدث اشتراك نشط فقط لكل عضو (لا احتساب مزدوج)', () async {
      final memberId = await insertMember('عضو MRR');
      await db.insert('subscriptions', {
        'memberId': memberId,
        'type': 'شهر',
        'startDate': '2024-01-01',
        'endDate': '2024-02-01',
        'price': 300.0,
        'status': 'نشط',
      });
      await db.insert('subscriptions', {
        'memberId': memberId,
        'type': 'شهر',
        'startDate': today(),
        'endDate': today(),
        'price': 300.0,
        'status': 'نشط',
      });

      final source = BiLocalDataSourceImpl(database: db);
      final data = await source.getBiDashboardData();
      expect(data.metrics.mrr, closeTo(300.0, 0.01), reason: 'اشتراك واحد نشط فقط');
    });
  });

  group('مركز المتابعة', () {
    test('عدّاد المنتهين لا يحسب الأعضاء المجددين', () async {
      final memberId = await insertMember('عضو مجدد');
      await db.insert('subscriptions', {
        'memberId': memberId,
        'type': 'شهر',
        'startDate': '2024-01-01',
        'endDate': today(),
        'price': 300.0,
        'status': 'منتهي',
      });
      await db.insert('subscriptions', {
        'memberId': memberId,
        'type': 'شهر',
        'startDate': today(),
        'endDate': today(),
        'price': 300.0,
        'status': 'نشط',
      });

      final source = FollowUpAutomationService(database: db);
      final counters = await source.getAutomationCounters();
      expect(counters['expired'], 0, reason: 'العضو المجدد ليس منتهياً');
    });
  });
}
