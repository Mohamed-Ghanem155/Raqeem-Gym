import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/models/app_user.dart';
import 'package:gym/core/services/auth_service.dart';

/// Regression لفحص الصفحات 2026-12-29:
/// سياسة كلمة المرور واحدة (8 أحرف على الأقل) في إنشاء المستخدم
/// وتعديله وتغيير كلمة المرور الذاتي، لا 6 في حوار و8 في آخر.
void main() {
  late Directory tempDir;
  late Database db;
  late AuthService auth;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  tearDownAll(() async {
    await DatabaseHelper.instance.close();
  });

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('gym_pages_check_');
    DatabaseHelper.pathOverride =
        '${tempDir.path}${Platform.pathSeparator}gym_database.db';
    db = await DatabaseHelper.instance.database;
    await db.delete('users');
    await db.delete('audit_log');
    auth = AuthService(database: db);
    await auth.createFirstAdmin(
      username: 'admin',
      displayName: 'مدير الاختبار',
      password: 'Admin@12345',
      pin: '1234',
    );
  });

  tearDown(() async {
    await DatabaseHelper.instance.close();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('إنشاء مستخدم بكلمة مرور أقل من 8 أحرف مرفوض', () async {
    final user = AppUser(
      username: 'cashier',
      displayName: 'كاشير الاختبار',
      role: UserRole.receptionist,
      pin: '5678',
      createdAt: DateTime.now().toIso8601String(),
    );

    await expectLater(
      auth.createUser(user, '1234567'),
      throwsA(isA<Exception>()),
    );
    expect(await auth.getAllUsers(), hasLength(1));
  });

  test('تعديل وتغيير كلمة المرور بأقل من 8 أحرف مرفوضان', () async {
    final admin = auth.currentUser!;

    await expectLater(
      auth.updateUser(admin, newPassword: '1234567'),
      throwsA(isA<Exception>()),
    );
    await expectLater(
      auth.changeOwnPassword(admin.id!, '1234567'),
      throwsA(isA<Exception>()),
    );

    // كلمة المرور الأصلية ما زالت تعمل بعد الرفض.
    auth.logout();
    expect(
      await auth.login(username: 'admin', password: 'Admin@12345'),
      isTrue,
    );
  });
}
