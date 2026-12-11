import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/services/auth_service.dart';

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

/// اختبارات الحماية من التخمين (Brute-force) + سجل التدقيق.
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
    tempDir = Directory.systemTemp.createTempSync('gym_bruteforce_');
    DatabaseHelper.pathOverride = '${tempDir.path}${Platform.pathSeparator}gym_database.db';
    db = await DatabaseHelper.instance.database;
    await db.delete('users');
    await db.delete('audit_log');
  });

  tearDown(() async {
    await DatabaseHelper.instance.close();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  // مهلة موسّعة لكل اختبارات الملف: زرع مدير + عمليات دخول متعددة،
  // وكل تحقق PBKDF2-120k؛ تحت حمل التشغيل المتوازي تتجاوز المهلة الافتراضية 30 ثانية.
  test('يُقفل الدخول بعد 5 محاولات فاشلة', () async {
    final auth = AuthService(database: db);
    await _seedAdmin(auth);

    // 4 محاولات فاشلة → ما زال الدخول متاحاً
    for (var i = 0; i < 4; i++) {
      expect(await auth.login(username: 'admin', password: 'wrong'), isFalse);
    }
    expect(await auth.lockRemaining('user:admin'), isNull);

    // المحاولة الخامسة → القفل
    expect(await auth.login(username: 'admin', password: 'wrong'), isFalse);
    expect(await auth.lockRemaining('user:admin'), isNotNull);
    expect(auth.lastLoginError, contains('إيقاف الدخول مؤقتاً'));

    // حتى كلمة المرور الصحيحة لا تعمل أثناء القفل
    expect(await auth.login(username: 'admin', password: 'Admin@12345'), isFalse);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('الدخول الصحيح يصفّر العدّاد', () async {
    final auth = AuthService(database: db);
    await _seedAdmin(auth);

    expect(await auth.login(username: 'admin', password: 'wrong'), isFalse);
    expect(await auth.login(username: 'admin', password: 'wrong'), isFalse);
    expect(auth.lastLoginError, contains('المحاولات المتبقية'));

    expect(await auth.login(username: 'admin', password: 'Admin@12345'), isTrue);
    expect(auth.lastLoginError, isNull);
    expect(await auth.lockRemaining('user:admin'), isNull);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('قفل الـ PIN على مستوى الجهاز ومنفصل عن قفل اسم المستخدم', () async {
    final auth = AuthService(database: db);
    await _seedAdmin(auth);

    // العدّاد مربوط بالجهاز (pin:device) لا بقيمة PIN مُخمَّنة، وإلا استطاع
    // المهاجم تجربة كل الأرقام بلا قفل.
    for (var i = 0; i < 5; i++) {
      expect(await auth.loginWithPin('0000'), isFalse);
    }
    expect(await auth.lockRemaining('pin:device'), isNotNull);
    // حتى PIN الصحيح لا يفتح أثناء القفل.
    expect(await auth.loginWithPin('123456'), isFalse);
    // اسم المستخدم لا يزال متاحاً (القفلان منفصلان).
    expect(await auth.login(username: 'admin', password: 'Admin@12345'), isTrue);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('تسجيل الدخول والخروج يُسجَّلان في سجل التدقيق', () async {
    final auth = AuthService(database: db);
    await _seedAdmin(auth);

    expect(await auth.login(username: 'admin', password: 'Admin@12345'), isTrue);
    auth.logout();

    final logs = await db.query('audit_log', orderBy: 'id ASC');
    final actions = logs.map((l) => l['action']).toList();
    expect(actions, contains('تسجيل دخول'));
    expect(actions, contains('تسجيل خروج'));
  }, timeout: const Timeout(Duration(minutes: 3)));
}
