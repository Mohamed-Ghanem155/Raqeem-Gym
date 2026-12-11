import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/services/auth_service.dart';

/// الـ PIN في النظام 4 أرقام بالضبط: يُنشأ بها، ويُرفض غيرها،
/// والدخول بها يعمل من أول مرة (شاشة الدخول تُرسل تلقائياً عند الرقم الرابع).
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
    tempDir = Directory.systemTemp.createTempSync('gym_pin4_');
    DatabaseHelper.pathOverride =
        '${tempDir.path}${Platform.pathSeparator}gym_database.db';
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

  test('PIN من 4 أرقام يُنشأ ويسجّل الدخول', () async {
    final auth = AuthService(database: db);
    await auth.createFirstAdmin(
      username: 'admin',
      displayName: 'Test Admin',
      password: 'Admin@12345',
      pin: '1111',
    );
    auth.logout();

    expect(await auth.loginWithPin('1111'), isTrue);
    auth.logout();
    expect(await auth.loginWithPin('2222'), isFalse);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('PIN غير 4 أرقام يُرفض عند الإنشاء', () async {
    final auth = AuthService(database: db);

    // 6 أرقام (الصيغة القديمة) و3 أرقام وحروف — كلها مرفوضة.
    for (final badPin in ['123456', '123', '12a4']) {
      await expectLater(
        auth.createFirstAdmin(
          username: 'admin',
          displayName: 'Test Admin',
          password: 'Admin@12345',
          pin: badPin,
        ),
        throwsA(anything),
      );
    }
    expect(await auth.hasAnyUsers(), isFalse);

    // وبعد الرفض ما زال إنشاء المدير بـ PIN صحيح ممكناً.
    await auth.createFirstAdmin(
      username: 'admin',
      displayName: 'Test Admin',
      password: 'Admin@12345',
      pin: '1111',
    );
    expect(await auth.hasAnyUsers(), isTrue);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('تفرّد PIN يتحقق بصيغة 4 أرقام فقط', () async {
    final auth = AuthService(database: db);
    await auth.createFirstAdmin(
      username: 'admin',
      displayName: 'Test Admin',
      password: 'Admin@12345',
      pin: '1111',
    );
    auth.logout();

    expect(await auth.isPinAvailable('1111'), isFalse);
    expect(await auth.isPinAvailable('2222'), isTrue);
    expect(await auth.isPinAvailable('123456'), isFalse);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
