import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/services/admin_recovery_service.dart';
import 'package:gym/core/services/audit_log_service.dart';
import 'package:gym/core/services/auth_service.dart';
import 'package:gym/core/services/licensing_service.dart';

class _FakeLicensingService extends LicensingService {
  _FakeLicensingService({required super.database});

  bool vendorTokenValid = true;
  String vendorJti = '123e4567-e89b-42d3-a456-426614174000';

  @override
  Future<String> getMachineId() async => 'TEST-PC-0001';

  @override
  String? verifyPasswordResetToken(
    String token,
    String currentMachineId, {
    DateTime? now,
  }) {
    if (!vendorTokenValid || currentMachineId != 'TEST-PC-0001') return null;
    return vendorJti;
  }
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;
  late AuthService auth;
  late _FakeLicensingService licensing;
  late InMemoryAdminRecoveryStorage storage;
  late AdminRecoveryService recovery;

  setUp(() async {
    db = await databaseFactory.openDatabase(inMemoryDatabasePath);
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT NOT NULL UNIQUE,
        displayName TEXT NOT NULL,
        passwordHash TEXT NOT NULL,
        salt TEXT,
        pin TEXT,
        role TEXT NOT NULL,
        isActive INTEGER NOT NULL DEFAULT 1,
        mustChangePassword INTEGER NOT NULL DEFAULT 0,
        createdAt TEXT NOT NULL,
        lastLoginAt TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE login_attempts (
        identifier TEXT PRIMARY KEY,
        failCount INTEGER NOT NULL DEFAULT 0,
        lockLevel INTEGER NOT NULL DEFAULT 0,
        lockedUntil TEXT,
        updatedAt TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE audit_log (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        createdAt TEXT,
        username TEXT,
        action TEXT,
        entityType TEXT,
        entityId TEXT,
        details TEXT,
        beforeValue TEXT,
        afterValue TEXT,
        prevHash TEXT,
        rowHash TEXT,
        hashVersion INTEGER
      )
    ''');
    await db.execute(
      'CREATE TABLE app_settings (key TEXT PRIMARY KEY, value TEXT)',
    );
    await db.execute(
      'CREATE TABLE app_license (id INTEGER PRIMARY KEY, licenseToken TEXT, activatedAt TEXT)',
    );

    auth = AuthService(database: db);
    licensing = _FakeLicensingService(database: db);
    storage = InMemoryAdminRecoveryStorage();
    recovery = AdminRecoveryService(
      authService: auth,
      licensingService: licensing,
      auditLogService: AuditLogService(database: db),
      storage: storage,
      failureDelay: Duration.zero,
    );

    await auth.createFirstAdmin(
      username: 'admin',
      displayName: 'Test Admin',
      password: 'Initial@123',
      pin: '1234',
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<String> generateCode() {
    return recovery.generateAndStoreCode(username: 'admin', regenerated: false);
  }

  test('صيغة الكود وتطبيعه وتجميعه', () {
    final code = AdminRecoveryService.generateRecoveryCode();
    expect(code, hasLength(16));
    expect(AdminRecoveryService.isWellFormedRecoveryCode(code), isTrue);
    expect(
      AdminRecoveryService.formatRecoveryCode(code),
      matches(RegExp(r'^[A-Z2-9]{4}(-[A-Z2-9]{4}){3}$')),
    );
    expect(
      AdminRecoveryService.normalizeRecoveryCode(
        AdminRecoveryService.formatRecoveryCode(code).toLowerCase(),
      ),
      code,
    );
    expect(AdminRecoveryService.isWellFormedRecoveryCode('ABCD-0123'), isFalse);
  });

  test('إنشاء الكود يحفظ الهاش فقط ويسجل الحدث', () async {
    final code = await generateCode();

    expect(await recovery.hasRecoveryCode(), isTrue);
    expect(await recovery.recoveryCodeSetAt(), isNotNull);
    final storedHash = storage.values[AdminRecoveryService.hashStorageKey];
    expect(storedHash, startsWith(r'pbkdf2$'));
    expect(
      storedHash,
      isNot(contains(AdminRecoveryService.normalizeRecoveryCode(code))),
    );

    final logs = await db.query('audit_log');
    expect(
      logs.map((row) => row['action']),
      contains('recovery_code_generated'),
    );
    expect(logs.toString(), isNot(contains(code)));
  });

  test(
    'الاسترداد بالكود يغيّر كلمة المرور ويدوّر الكود دون دخول تلقائي',
    () async {
      final oldCode = await generateCode();
      auth.logout();

      await expectLater(
        recovery.recoverWithRecoveryCode(
          username: 'admin',
          recoveryCode: 'AAAA-AAAA-AAAA-AAAA',
          newPassword: 'Recovered@123',
        ),
        throwsA(isA<AdminRecoveryException>()),
      );

      final newCode = await recovery.recoverWithRecoveryCode(
        username: 'ADMIN',
        recoveryCode: oldCode.toLowerCase(),
        newPassword: 'Recovered@123',
      );

      expect(newCode, isNot(oldCode));
      expect(auth.currentUser, isNull);
      expect(
        await auth.login(username: 'admin', password: 'Initial@123'),
        isFalse,
      );
      expect(
        await auth.login(username: 'admin', password: 'Recovered@123'),
        isTrue,
      );
      auth.logout();

      // الكود القديم مات.
      await expectLater(
        recovery.recoverWithRecoveryCode(
          username: 'admin',
          recoveryCode: oldCode,
          newPassword: 'Another@123',
        ),
        throwsA(isA<AdminRecoveryException>()),
      );

      // والكود الجديد يعمل.
      final thirdCode = await recovery.recoverWithRecoveryCode(
        username: 'admin',
        recoveryCode: newCode,
        newPassword: 'Another@123',
      );
      expect(thirdCode, isNot(newCode));
      expect(
        await auth.login(username: 'admin', password: 'Another@123'),
        isTrue,
      );

      final actions = (await db.query('audit_log')).map((row) => row['action']);
      expect(actions, contains('recovery_attempt_failed'));
      expect(actions, contains('admin_password_recovered'));
      expect(actions, contains('recovery_code_regenerated'));
    },
  );

  test('الاسترداد يعيد تفعيل مدير معطّل بهاش قديم', () async {
    final code = await generateCode();
    auth.logout();
    await db.update(
      'users',
      {'isActive': 0, 'passwordHash': 'legacy-hash', 'salt': ''},
      where: 'username = ?',
      whereArgs: ['admin'],
    );

    await recovery.recoverWithRecoveryCode(
      username: 'admin',
      recoveryCode: code,
      newPassword: 'Recovered@123',
    );

    final row = (await db.query('users')).single;
    expect(row['isActive'], 1);
    expect(row['passwordHash'], startsWith(r'pbkdf2$'));
    expect(
      await auth.login(username: 'admin', password: 'Recovered@123'),
      isTrue,
    );
  });

  test('قفل الاسترداد منفصل عن قفل الدخول', () async {
    final code = await generateCode();
    auth.logout();

    for (var i = 0; i < 5; i++) {
      await expectLater(
        recovery.recoverWithRecoveryCode(
          username: 'admin',
          recoveryCode: 'AAAA-AAAA-AAAA-AAAA',
          newPassword: 'Recovered@123',
        ),
        throwsA(isA<AdminRecoveryException>()),
      );
    }

    expect(await auth.recoveryLockRemaining('admin'), isNotNull);
    await expectLater(
      recovery.recoverWithRecoveryCode(
        username: 'admin',
        recoveryCode: code,
        newPassword: 'Recovered@123',
      ),
      throwsA(
        isA<AdminRecoveryException>().having(
          (e) => e.isLockedOut,
          'isLockedOut',
          isTrue,
        ),
      ),
    );

    // كلمة المرور الصحيحة ما زالت تعمل؛ العدّادان منفصلان.
    expect(
      await auth.login(username: 'admin', password: 'Initial@123'),
      isTrue,
    );
  });

  test('خطأ سياسة كلمة المرور لا يستهلك محاولة استرداد', () async {
    final code = await generateCode();
    auth.logout();

    await expectLater(
      recovery.recoverWithRecoveryCode(
        username: 'admin',
        recoveryCode: code,
        newPassword: 'short',
      ),
      throwsA(
        isA<AdminRecoveryException>().having(
          (e) => e.isValidationError,
          'isValidationError',
          isTrue,
        ),
      ),
    );
    expect(await db.query('login_attempts'), isEmpty);

    await recovery.recoverWithRecoveryCode(
      username: 'admin',
      recoveryCode: code,
      newPassword: 'Recovered@123',
    );
    expect(
      await auth.login(username: 'admin', password: 'Recovered@123'),
      isTrue,
    );
  });

  test('كود المورّد يعمل مرة واحدة فقط ويحفظ بصمة jti لا قيمته', () async {
    await generateCode();
    auth.logout();

    final newCode = await recovery.recoverWithVendorCode(
      username: 'admin',
      vendorCode: 'signed-vendor-token',
      newPassword: 'Recovered@123',
    );
    expect(newCode, isNotEmpty);
    expect(auth.currentUser, isNull);
    expect(
      await auth.login(username: 'admin', password: 'Recovered@123'),
      isTrue,
    );
    auth.logout();

    await expectLater(
      recovery.recoverWithVendorCode(
        username: 'admin',
        vendorCode: 'signed-vendor-token',
        newPassword: 'Another@123',
      ),
      throwsA(isA<AdminRecoveryException>()),
    );

    final usedRaw =
        storage.values[AdminRecoveryService.usedJtiHashesStorageKey] ?? '';
    expect(usedRaw, isNot(contains(licensing.vendorJti)));
    expect(usedRaw, isNotEmpty);
  });

  test('كود مورّد غير صالح يُرفض برسالة عامة ويُحسب محاولة', () async {
    await generateCode();
    auth.logout();
    licensing.vendorTokenValid = false;

    await expectLater(
      recovery.recoverWithVendorCode(
        username: 'admin',
        vendorCode: 'not-a-valid-token',
        newPassword: 'Recovered@123',
      ),
      throwsA(
        isA<AdminRecoveryException>().having(
          (e) => e.message,
          'message',
          AdminRecoveryService.vendorFailureMessage,
        ),
      ),
    );

    final attempts = await db.query(
      'login_attempts',
      where: 'identifier = ?',
      whereArgs: ['recovery:admin'],
    );
    expect(attempts.single['failCount'], 1);
  });

  test('لا استرداد لحساب غير مدير حتى مع كود صحيح', () async {
    final code = await generateCode();
    await db.insert('users', {
      'username': 'reception',
      'displayName': 'Reception',
      'passwordHash': 'unused',
      'salt': '',
      'pin': '4321',
      'role': 'receptionist',
      'isActive': 1,
      'mustChangePassword': 0,
      'createdAt': DateTime.now().toIso8601String(),
    });
    auth.logout();

    await expectLater(
      recovery.recoverWithRecoveryCode(
        username: 'reception',
        recoveryCode: code,
        newPassword: 'Recovered@123',
      ),
      throwsA(isA<AdminRecoveryException>()),
    );
  });
}
