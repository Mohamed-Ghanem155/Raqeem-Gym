import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/services/audit_log_service.dart';

/// يغطي بند Before/After في خارطة طريق التقرير: القيم تُحفظ داخل نفس
/// الصف الموقّع، وتظل سلسلة الهاش سليمة بعد إضافتها.
void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;
  late AuditLogService audit;

  setUp(() async {
    db = await databaseFactory.openDatabase(inMemoryDatabasePath);
    await db.execute('''
CREATE TABLE audit_log (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  createdAt TEXT NOT NULL,
  username TEXT,
  action TEXT NOT NULL,
  entityType TEXT,
  entityId TEXT,
  details TEXT,
  rowHash TEXT,
  prevHash TEXT,
  hashVersion INTEGER,
  beforeValue TEXT,
  afterValue TEXT
)
''');
    audit = AuditLogService(database: db);
  });

  tearDown(() async {
    await db.close();
  });

  test('تسجيل قبل/بعد مع الحفاظ على سلسلة الهاش', () async {
    await audit.log(
      action: 'erp_permission_set',
      entityType: 'role_permissions',
      entityId: 'receptionist/erp',
      details: 'allowed',
      username: 'admin',
      beforeValue: 'denied',
      afterValue: 'allowed',
    );

    final rows = await db.query('audit_log');
    expect(rows, hasLength(1));
    expect(rows.first['beforeValue'], 'denied');
    expect(rows.first['afterValue'], 'allowed');
    expect(rows.first['rowHash'], isNotNull);
    expect(await audit.verifyChain(), isTrue);
  });

  test('الصفوف القديمة بلا قيم قبل/بعد تظل سليمة', () async {
    await db.insert('audit_log', {
      'createdAt': '2026-01-01T00:00:00.000',
      'action': 'تسجيل دخول',
      'details': 'admin',
    });
    expect(await audit.verifyChain(), isTrue);

    await audit.log(action: 'تعديل مستخدم', beforeValue: 'admin', afterValue: 'admin');
    expect(await audit.verifyChain(), isTrue);
  });
}
