import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/services/auth_service.dart';
import 'package:gym/core/services/clock_integrity_service.dart';

Future<void> _seedAdmin(AuthService auth) async {
  if (await auth.hasAnyUsers()) return;
  await auth.createFirstAdmin(
    username: 'admin',
    displayName: 'Test Admin',
    password: 'Admin@12345',
    pin: '123456',
  );
  auth.logout();
}

/// اختبارات سلامة ساعة النظام ومنع تجاوز القيود الزمنية.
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
    tempDir = Directory.systemTemp.createTempSync('gym_clock_');
    DatabaseHelper.pathOverride = '${tempDir.path}${Platform.pathSeparator}gym_database.db';
    db = await DatabaseHelper.instance.database;
    await db.delete('users');
    await db.delete('login_attempts');
    await db.delete('app_settings');
    await db.delete('audit_log');
  });

  tearDown(() async {
    await DatabaseHelper.instance.close();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('سلامة ساعة النظام', () {
    test('أول تشغيل يعتمد الوقت الحالي', () async {
      final clock = ClockIntegrityService(database: db);
      await clock.init();

      final report = await clock.checkClock();
      expect(report.anomalyDetected, isFalse);
      expect(clock.lastTrustedTime, isNotNull);
    });

    test('الوقت الموثوق لا يتراجع أبداً', () async {
      final clock = ClockIntegrityService(database: db);
      await clock.init();
      await clock.checkClock();

      final trusted = clock.lastTrustedTime!;
      final future = trusted.add(const Duration(days: 5));

      // محاكاة رجوع الساعة: نضبط وقتاً موثوقاً في المستقبل
      await db.insert(
        'app_settings',
        {'key': ClockIntegrityService.lastTrustedKey, 'value': future.toIso8601String()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      final clock2 = ClockIntegrityService(database: db);
      await clock2.init();
      expect(clock2.lastTrustedTime, future);
      expect(clock2.trustedNow.isBefore(future), isFalse,
          reason: 'الوقت الموثوق يجب أن يبقى في المستقبل إذا كانت الساعة قد رُجعت');
    });

    test('الرجوع يُرصد ويُسجَّل في سجل التدقيق', () async {
      final clock = ClockIntegrityService(database: db);
      await clock.init();

      // نضع وقتاً موثوقاً بعد الساعة الحالية بثلاثة أيام
      final future = DateTime.now().add(const Duration(days: 3));
      await db.insert(
        'app_settings',
        {'key': ClockIntegrityService.lastTrustedKey, 'value': future.toIso8601String()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      final clock2 = ClockIntegrityService(database: db);
      await clock2.init();
      final report = await clock2.checkClock();

      expect(report.anomalyDetected, isTrue);
      expect(report.anomaly, ClockAnomaly.backward);

      final logs = await db.query('audit_log');
      expect(logs.length, 1);
      expect(logs.first['action'], 'رجاع ساعة النظام');
    });

    test('القفزة الأمامية تُرصد', () async {
      final clock = ClockIntegrityService(database: db);
      await clock.init();

      final past = DateTime.now().subtract(const Duration(days: 10));
      await db.insert(
        'app_settings',
        {'key': ClockIntegrityService.lastTrustedKey, 'value': past.toIso8601String()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      final clock2 = ClockIntegrityService(database: db);
      await clock2.init();
      final report = await clock2.checkClock();

      expect(report.anomalyDetected, isTrue);
      expect(report.anomaly, ClockAnomaly.forward);
    });
  });

  // مهلة موسّعة: كل اختبار يزرع مديراً + 5-6 عمليات دخول، وكل عملية
  // تحقق PBKDF2-120k؛ تحت حمل التشغيل المتوازي تتجاوز المهلة الافتراضية 30 ثانية.
  group('استحالة تجاوز قفل الدخول برجاع الساعة', () {
    test('محاولات الدخول الفاشلة تبقى محفوظة بعد إعادة تشغيل التطبيق', () async {
      final auth = AuthService(database: db);
      await _seedAdmin(auth);

      for (var i = 0; i < 5; i++) {
        expect(await auth.login(username: 'admin', password: 'wrong'), isFalse);
      }

      // محاكاة إعادة تشغيل التطبيق: كائن AuthService جديد على نفس القاعدة
      final auth2 = AuthService(database: db);
      expect(await auth2.lockRemaining('user:admin'), isNotNull,
          reason: 'العدّاد يجب أن يبقى بعد إعادة التشغيل');
      expect(await auth2.login(username: 'admin', password: 'Admin@12345'), isFalse);
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('رجاع الساعة لا يُلغي القفل', () async {
      // نضبط الوقت الموثوق في المستقبل (أي أن ساعة الجهاز متأخرة عنه)
      final future = DateTime.now().add(const Duration(hours: 1));
      await db.insert(
        'app_settings',
        {'key': ClockIntegrityService.lastTrustedKey, 'value': future.toIso8601String()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      final clock = ClockIntegrityService(database: db);
      await clock.init();
      expect(clock.trustedNow, future, reason: 'الوقت الموثوق يتقدّم على ساعة الجهاز');

      final auth = AuthService(database: db)..clockIntegrity = clock;
      await _seedAdmin(auth);

      for (var i = 0; i < 5; i++) {
        expect(await auth.login(username: 'admin', password: 'wrong'), isFalse);
      }

      expect(await auth.lockRemaining('user:admin'), isNotNull,
          reason: 'القفل يبقى فعّالاً رغم تأخر ساعة الجهاز');
      expect(await auth.login(username: 'admin', password: 'Admin@12345'), isFalse,
          reason: 'كلمة المرور الصحيحة لا تعمل أثناء القفل');
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('القفزة الأمامية تُعيد القفل بمدة أطول (تصعيد متدرّج)', () async {
      final clock = ClockIntegrityService(database: db);
      await clock.init();

      final auth = AuthService(database: db)..clockIntegrity = clock;
      await _seedAdmin(auth);

      for (var i = 0; i < 5; i++) {
        expect(await auth.login(username: 'admin', password: 'wrong'), isFalse);
      }

      final rows = await db.query('login_attempts', where: 'identifier = ?', whereArgs: ['user:admin']);
      final firstLock = DateTime.parse(rows.first['lockedUntil'] as String);
      final firstDuration = firstLock.difference(clock.trustedNow);

      // القفزة الأمامية: نضع الوقت الموثوق بعد قفل واحد
      await db.insert(
        'app_settings',
        {
          'key': ClockIntegrityService.lastTrustedKey,
          'value': firstLock.add(const Duration(hours: 1)).toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      final clock2 = ClockIntegrityService(database: db);
      await clock2.init();
      final auth2 = AuthService(database: db)..clockIntegrity = clock2;

      // القفل انتهى (بفضل القفزة) — لكن محاولة فاشلة جديدة يجب أن تُعيد القفل بمدة أطول
      expect(await auth2.login(username: 'admin', password: 'wrong'), isFalse);

      final rows2 = await db.query('login_attempts', where: 'identifier = ?', whereArgs: ['user:admin']);
      final secondLock = DateTime.parse(rows2.first['lockedUntil'] as String);
      final secondDuration = secondLock.difference(clock2.trustedNow);

      expect(secondDuration, greaterThan(firstDuration),
          reason: 'القفل يجب أن يتصاعد (5 دقائق ← 10 دقائق) ولا يُلغى بالقفزة');
      expect((rows2.first['lockLevel'] as num).toInt(), greaterThanOrEqualTo(1));
    }, timeout: const Timeout(Duration(minutes: 3)));
  });
}
