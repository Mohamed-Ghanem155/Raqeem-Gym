import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/services/follow_up_automation_service.dart';
import 'package:gym/core/services/morning_brief_gate.dart';
import 'package:gym/core/utils/arabic_date_input.dart';
import 'package:gym/core/services/shift_service.dart';
import 'package:gym/features/members/data/datasources/members_local_data_source.dart';
import 'package:gym/features/members/data/models/member_model.dart';
import 'package:gym/features/shifts/domain/entities/shift.dart';

/// نقل الدفاتر الورقية + شاشة بدء العمل اليومي مرة واحدة.
void main() {
  group('شاشة بدء العمل اليومي: مرة واحدة في اليوم', () {
    test(
      'أول مرة تظهر، إعادة تشغيل نفس اليوم لا تظهر، يوم جديد تظهر',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final day1 = DateTime(2026, 12, 31, 8);
        expect(
          await MorningBriefGate.claimShowForToday(now: day1, prefs: prefs),
          isTrue,
        );
        // محاكاة إغلاق وإعادة فتح التطبيق مرات كثيرة في نفس اليوم.
        for (var i = 0; i < 500; i++) {
          expect(
            await MorningBriefGate.claimShowForToday(
              now: DateTime(2026, 12, 31, 23, 59),
              prefs: prefs,
            ),
            isFalse,
          );
        }
        expect(
          await MorningBriefGate.claimShowForToday(
            now: DateTime(2027, 1, 1, 0, 1),
            prefs: prefs,
          ),
          isTrue,
        );
      },
    );

    test('رجوع ساعة الجهاز للخلف لا يعيد إظهارها', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      expect(
        await MorningBriefGate.claimShowForToday(
          now: DateTime(2026, 12, 31, 10),
          prefs: prefs,
        ),
        isTrue,
      );
      expect(
        await MorningBriefGate.claimShowForToday(
          now: DateTime(2026, 12, 30, 10),
          prefs: prefs,
        ),
        isFalse,
      );
      // واليوم التالي لآخر عرض يظهر طبيعيًا.
      expect(
        await MorningBriefGate.claimShowForToday(
          now: DateTime(2027, 1, 1, 10),
          prefs: prefs,
        ),
        isTrue,
      );
    });
  });

  group('نقل الدفاتر الورقية', () {
    late Directory tempDir;
    late Database db;

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('gym_ledger_');
      DatabaseHelper.pathOverride =
          '${tempDir.path}${Platform.pathSeparator}gym_database.db';
      db = await DatabaseHelper.instance.database;
      await db.delete('payments');
      await db.delete('subscriptions');
      await db.delete('members');
      await db.delete('shifts');
      await db.delete('audit_log');
    });

    tearDown(() async {
      await DatabaseHelper.instance.close();
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    test('سجلان من دفتر بتاريخين ووقتين مختلفين يظهران بتاريخيهما', () async {
      final ds = MembersLocalDataSourceImpl(database: db);
      await ds.addMember(
        const MemberModel(
          name: 'عضو دفتر أول',
          phone: '01000000021',
          subscriptionType: 'شهر',
          startDate: '2025-03-05',
          endDate: '2025-04-04',
          status: 'منتهي',
          initialPrice: 250,
          entrySource: 'ledger',
          originalDateTime: '2025-03-05T18:30:00.000',
        ),
      );
      await ds.addMember(
        const MemberModel(
          name: 'عضو دفتر ثانٍ',
          phone: '01000000022',
          subscriptionType: '3 شهور',
          startDate: '2025-11-20',
          endDate: '2026-02-18',
          status: 'منتهي',
          initialPrice: 700,
          entrySource: 'ledger',
          originalDateTime: '2025-11-20T09:15:00.000',
        ),
      );

      final payments = await db.query('payments', orderBy: 'id ASC');
      expect(payments.length, 2);
      expect(payments[0]['date'], '2025-03-05T18:30:00.000');
      expect(payments[1]['date'], '2025-11-20T09:15:00.000');
      expect(payments[0]['entrySource'], 'ledger');
      expect(payments[1]['entrySource'], 'ledger');
      // وقت الإدخال الفعلي منفصل وليس التاريخ الأصلي.
      expect(payments[0]['createdAt'], isNot('2025-03-05T18:30:00.000'));

      final subs = await db.query('subscriptions', orderBy: 'id ASC');
      expect(subs[0]['startDate'], '2025-03-05');
      expect(subs[0]['endDate'], '2025-04-04');
      expect(subs[1]['startDate'], '2025-11-20');
      expect(subs[1]['endDate'], '2026-02-18');

      // التمييز في البيانات نفسها: مصدر دفتر + وقت إدخال فعلي منفصل.
      // (سجل التدقيق يُكتب على الجهاز حيث مخزن الأسرار متاح؛ بيئة
      // الاختبار بلا منصة أسرار فلا يُفرض هنا.)
      final members = await db.query('members', orderBy: 'id ASC');
      expect(members[0]['entrySource'], 'ledger');
      expect(members[1]['entrySource'], 'ledger');
      expect(members[0]['enteredAt'], isNotNull);
      expect(members[0]['enteredAt'], isNot('2025-03-05T18:30:00.000'));
    });

    test('اشتراك منقول: انتهاء من الأصلي ومدفوع ومتبقي منفصلان', () async {
      final added = await MembersLocalDataSourceImpl(database: db).addMember(
        const MemberModel(
          name: 'عضو دفتر بمتبقي',
          phone: '01000000023',
          subscriptionType: 'شهر',
          startDate: '2025-06-01',
          endDate: '2025-07-01',
          status: 'منتهي',
          initialPrice: 200,
          subscriptionPrice: 300,
          entrySource: 'ledger',
          originalDateTime: '2025-06-01T17:45:00.000',
        ),
      );
      expect(added.id, isNotNull);
      final sub = (await db.query('subscriptions')).first;
      expect(sub['startDate'], '2025-06-01');
      expect(sub['endDate'], '2025-07-01');
      expect((sub['price'] as num).toDouble(), 300);
      final pay = (await db.query('payments')).first;
      expect((pay['amount'] as num).toDouble(), 200);
      expect(pay['date'], '2025-06-01T17:45:00.000');
      expect(pay['entrySource'], 'ledger');
    });

    test('مدفوع منقول من دفتر لا يغير درج ولا وردية اليوم', () async {
      final shiftService = ShiftService(db);
      final shift = await shiftService.openShift(
        cashierName: 'كاشير',
        openingCash: 100,
      );
      // عضو حي اليوم دفع نقدًا.
      final today = DateTime.now();
      String d(DateTime x) =>
          '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
      await MembersLocalDataSourceImpl(database: db).addMember(
        MemberModel(
          name: 'عضو اليوم',
          phone: '01000000024',
          subscriptionType: 'شهر',
          startDate: d(today),
          endDate: d(today.add(const Duration(days: 30))),
          status: 'نشط',
          initialPrice: 50,
        ),
      );
      // اسم منقول من دفتر بمبلغ كبير أُدخل الآن.
      await MembersLocalDataSourceImpl(database: db).addMember(
        const MemberModel(
          name: 'عضو دفتر قديم',
          phone: '01000000025',
          subscriptionType: 'شهر',
          startDate: '2025-01-10',
          endDate: '2025-02-09',
          status: 'منتهي',
          initialPrice: 999,
          entrySource: 'ledger',
          originalDateTime: '2025-01-10T19:00:00.000',
        ),
      );

      final stats = await shiftService.calculateShiftFinancials(
        Shift(
          id: shift.id,
          cashierName: shift.cashierName,
          openedAt: shift.openedAt,
          openingCash: shift.openingCash,
          status: 'open',
        ),
      );
      expect(stats['cashRevenue'], 50);
      expect(stats['expectedCash'], 150);
    });

    test('تاريخ دفتر في المستقبل مرفوض', () async {
      final future = DateTime.now().add(const Duration(days: 1));
      expect(
        () => MembersLocalDataSourceImpl(database: db).addMember(
          MemberModel(
            name: 'مستقبلي',
            phone: '01000000026',
            subscriptionType: 'شهر',
            startDate: future.toIso8601String().substring(0, 10),
            endDate: future
                .add(const Duration(days: 30))
                .toIso8601String()
                .substring(0, 10),
            status: 'نشط',
            initialPrice: 10,
            entrySource: 'ledger',
            originalDateTime: future.toIso8601String(),
          ),
        ),
        throwsA(anything),
      );
    });
    test(
      'بدء 23 والدفع النهاردة: الفلوس في النهاردة والدرج، الانتهاء من 23',
      () async {
        final shiftService = ShiftService(db);
        final shift = await shiftService.openShift(
          cashierName: 'كاشير',
          openingCash: 100,
        );
        final now = DateTime.now();
        final start = now.subtract(const Duration(days: 8));
        String d(DateTime x) =>
            '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
        await MembersLocalDataSourceImpl(database: db).addMember(
          MemberModel(
            name: 'دفع النهاردة',
            phone: '01000000027',
            subscriptionType: 'شهر',
            startDate: d(start),
            endDate: d(start.add(const Duration(days: 30))),
            status: 'نشط',
            initialPrice: 300,
            subscriptionPrice: 300,
            entrySource: 'ledger',
            originalDateTime: start.toIso8601String(),
            paymentDateTime: now.toIso8601String(),
          ),
        );
        final pay = (await db.query('payments')).first;
        expect((pay['date'] as String).substring(0, 10), d(now));
        final sub = (await db.query('subscriptions')).first;
        expect(sub['startDate'], d(start));
        expect(sub['endDate'], d(start.add(const Duration(days: 30))));
        final stats = await shiftService.calculateShiftFinancials(
          Shift(
            id: shift.id,
            cashierName: shift.cashierName,
            openedAt: shift.openedAt,
            openingCash: shift.openingCash,
            status: 'open',
          ),
        );
        expect(stats['cashRevenue'], 300);
        expect(stats['expectedCash'], 400);
      },
    );

    test(
      'بدء قديم ودفع قديم: لا يدخل درج اليوم، وغير النقدي لا يدخل الدرج',
      () async {
        final shiftService = ShiftService(db);
        final shift = await shiftService.openShift(
          cashierName: 'كاشير',
          openingCash: 100,
        );
        final now = DateTime.now();
        String d(DateTime x) =>
            '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
        // دفع قديم فعلًا.
        await MembersLocalDataSourceImpl(database: db).addMember(
          MemberModel(
            name: 'دفع قديم',
            phone: '01000000028',
            subscriptionType: 'شهر',
            startDate: d(now.subtract(const Duration(days: 8))),
            endDate: d(now.add(const Duration(days: 22))),
            status: 'نشط',
            initialPrice: 300,
            entrySource: 'ledger',
            originalDateTime: now
                .subtract(const Duration(days: 8))
                .toIso8601String(),
            paymentDateTime: now
                .subtract(const Duration(days: 8))
                .toIso8601String(),
          ),
        );
        // دفع النهاردة لكن إنستاباي: إيراد اليوم، مش نقدية درج.
        await MembersLocalDataSourceImpl(database: db).addMember(
          MemberModel(
            name: 'دفع إنستاباي',
            phone: '01000000029',
            subscriptionType: 'شهر',
            startDate: d(now.subtract(const Duration(days: 8))),
            endDate: d(now.add(const Duration(days: 22))),
            status: 'نشط',
            initialPrice: 200,
            paymentMethod: 'إنستاباي',
            entrySource: 'ledger',
            originalDateTime: now
                .subtract(const Duration(days: 8))
                .toIso8601String(),
            paymentDateTime: now.toIso8601String(),
          ),
        );
        final stats = await shiftService.calculateShiftFinancials(
          Shift(
            id: shift.id,
            cashierName: shift.cashierName,
            openedAt: shift.openedAt,
            openingCash: shift.openingCash,
            status: 'open',
          ),
        );
        expect(stats['cashRevenue'], 0);
        expect(stats['expectedCash'], 100);
        expect(stats['cardRevenue'], 200);
        expect(stats['totalRevenue'], 200);
      },
    );

    test('تاريخ دفع في المستقبل مرفوض', () async {
      final future = DateTime.now().add(const Duration(days: 1));
      expect(
        () => MembersLocalDataSourceImpl(database: db).addMember(
          MemberModel(
            name: 'دفع مستقبلي',
            phone: '01000000030',
            subscriptionType: 'شهر',
            startDate: '2025-01-10',
            endDate: '2025-02-09',
            status: 'منتهي',
            initialPrice: 10,
            entrySource: 'ledger',
            originalDateTime: '2025-01-10T19:00:00.000',
            paymentDateTime: future.toIso8601String(),
          ),
        ),
        throwsA(anything),
      );
    });
    test('تنبيه قرب الانتهاء على أساس الاشتراك لا الدفع', () async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final start = today.subtract(const Duration(days: 25));
      final end = today.add(const Duration(days: 5));
      String d(DateTime x) =>
          '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
      await MembersLocalDataSourceImpl(database: db).addMember(
        MemberModel(
          name: 'قرب ينتهي',
          phone: '01000000031',
          subscriptionType: 'شهر',
          startDate: d(start),
          endDate: d(end),
          status: 'نشط',
          initialPrice: 200,
          entrySource: 'ledger',
          originalDateTime: start.toIso8601String(),
          paymentDateTime: now.toIso8601String(),
        ),
      );
      final member = (await db.query('members')).first;
      expect(member['startDate'], d(start));
      expect(member['endDate'], d(end));
      expect(member['status'], 'نشط');
      final expiring = await FollowUpAutomationService(
        database: db,
      ).getExpiringMembers(days: 7);
      expect(expiring.length, 1);
      expect(expiring.first['endDate'], d(end));
      expect(expiring.first['remainingDays'], 5);
    });
  });
  group('إدخال التاريخ يدويًا', () {
    test('أرقام إنجليزية وعربية مقبولة', () {
      expect(parseManualDate('2026-12-23'), DateTime(2026, 12, 23));
      expect(parseManualDate('23/12/2026'), DateTime(2026, 12, 23));
      expect(parseManualDate('٢٠٢٦-١٢-٢٣'), DateTime(2026, 12, 23));
      expect(parseManualDate('٢٣/١٢/٢٠٢٦'), DateTime(2026, 12, 23));
      expect(parseManualDate('2026-02-31'), isNull);
      expect(parseManualDate('كلام'), isNull);
    });
  });
}
