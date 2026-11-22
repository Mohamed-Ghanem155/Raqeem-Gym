import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/services/day_pass_service.dart';
import 'package:gym/features/members/data/datasources/members_local_data_source.dart';
import 'package:gym/features/members/data/models/member_model.dart';

/// اختبارات انحدار لتذكرة الدخول اليومي وسجل تدقيق تعديل الأعضاء.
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
    tempDir = Directory.systemTemp.createTempSync('gym_daypass_');
    DatabaseHelper.pathOverride = '${tempDir.path}${Platform.pathSeparator}gym_database.db';
    db = await DatabaseHelper.instance.database;
    await db.delete('attendance');
    await db.delete('payments');
    await db.delete('subscriptions');
    await db.delete('members');
    await db.delete('audit_log');
  });

  tearDown(() async {
    await DatabaseHelper.instance.close();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('تذكرة الدخول اليومي', () {
    test('تُصدر التذكرة وكل حركاتها ذرّياً (عضو + اشتراك + دفعة + حضور)', () async {
      final service = DayPassService(database: db);

      final result = await service.issueDayPass(
        visitorName: 'زائر',
        phone: '01000000099',
        price: 100.0,
      );

      final memberId = result['memberId'] as int;
      expect(memberId, greaterThan(0));
      expect(result['passCode'], isNotEmpty);

      final members = await db.query('members');
      final subs = await db.query('subscriptions');
      final payments = await db.query('payments');
      final attendance = await db.query('attendance');

      expect(members.length, 1);
      expect(subs.length, 1);
      expect(payments.length, 1);
      expect(attendance.length, 1);
      expect((payments.first['amount'] as num).toDouble(), 100.0);
      expect(subs.first['memberId'], memberId);
      expect(attendance.first['memberId'], memberId);
    });

    test('أكواد التذاكر فريدة حتى عند الإصدار المتتالي السريع', () async {
      final service = DayPassService(database: db);

      final codes = <String>[];
      for (var i = 0; i < 25; i++) {
        final r = await service.issueDayPass(visitorName: 'زائر $i', price: 50.0);
        codes.add(r['passCode'] as String);
      }

      expect(codes.toSet().length, 25, reason: 'لا يجوز تكرار كود التذكرة');
      final rows = await db.query('members');
      expect(rows.length, 25);
    });

    test('رقم هاتف عضو قائم لا يُنشئ عضواً مكرراً', () async {
      final service = DayPassService(database: db);

      final existingId = await db.insert('members', {
        'code': 'M-100',
        'name': 'مشترك قائم',
        'phone': '01000000123',
        'subscriptionType': 'شهر',
        'startDate': '2026-01-01',
        'endDate': '2026-12-31',
        'status': 'نشط',
      });

      final result = await service.issueDayPass(
        visitorName: 'مشترك قائم',
        phone: '01000000123',
        price: 100.0,
      );

      expect(result['memberId'], existingId, reason: 'يُستخدم سجل العضو القائم');
      expect(result['isExistingMember'], isTrue);

      final members = await db.query('members');
      expect(members.length, 1, reason: 'لا يجوز تكرار العضو بنفس رقم الهاتف');

      final subs = await db.query('subscriptions');
      expect(subs.length, 1);
      expect(subs.first['memberId'], existingId);
      expect(subs.first['type'], 'دخول يومي');
    });

    test('فشل أي خطوة يُلغي كل عمليات التذكرة (ذرّية كاملة)', () async {
      final service = DayPassService(database: db);

      // إجبار فشل خطوة الدفع (إخفاء جدول المدفوعات مؤقتاً)
      await db.execute('ALTER TABLE payments RENAME TO payments_tmp');

      var failed = false;
      try {
        await service.issueDayPass(
          visitorName: 'زائر',
          phone: '01000000999',
          price: 100.0,
        );
      } catch (_) {
        failed = true;
      } finally {
        await db.execute('ALTER TABLE payments_tmp RENAME TO payments');
      }

      expect(failed, isTrue, reason: 'فشل تسجيل الدفع يجب أن يُفشل العملية');

      final members = await db.query('members');
      final subs = await db.query('subscriptions');
      final payments = await db.query('payments');
      final attendance = await db.query('attendance');

      expect(members.length, 0, reason: 'لا يجب بقاء عضو معلّق (rollback)');
      expect(subs.length, 0);
      expect(payments.length, 0);
      expect(attendance.length, 0);
    });
  });

  group('سجل تدقيق تعديل الأعضاء', () {
    test('تسجيل تعديل العضو يكتب حركة تدقيق بتفاصيل التغيير', () async {
      final repo = MembersLocalDataSourceImpl(database: db);
      final memberId = await db.insert('members', {
        'name': 'عضو قبل التعديل',
        'phone': '01000000001',
        'subscriptionType': 'شهر',
        'startDate': '2026-01-01',
        'endDate': '2026-12-31',
        'status': 'نشط',
        'notes': '',
      });

      await repo.updateMember(MemberModel(
        id: memberId,
        name: 'عضو بعد التعديل',
        phone: '01000000002',
        subscriptionType: '3 شهور',
        startDate: '2026-01-01',
        endDate: '2027-03-31',
        status: 'نشط',
      ));

      final logs = await db.query('audit_log');
      expect(logs.length, 1);
      expect(logs.first['action'], 'تعديل بيانات عضو');
      final details = '${logs.first['details']}';
      expect(details, contains('عضو بعد التعديل'));
      expect(details, contains('01000000002'));
      expect(details, contains('3 شهور'));
    });
  });
}
