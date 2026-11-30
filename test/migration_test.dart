import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/services/fitness_class_service.dart';

/// يختبر ترحيل قاعدة بيانات قديمة (المخطط v4) إلى المخطط الجديد v5.
/// هذا يضمن أن البيانات الموجودة عند المستخدم لن تتعطل بعد التحديث.
void main() {
  late Directory tempDir;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  tearDownAll(() async {
    await DatabaseHelper.instance.close();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('ترحيل قاعدة بيانات قديمة (v4) يعمل ويصلح البيانات', () async {
    tempDir = Directory.systemTemp.createTempSync('gym_migrate_');
    final dbPath = '${tempDir.path}${Platform.pathSeparator}old_gym_database.db';

    // ---- بناء قاعدة بيانات بالمخطط القديم (v4) كما في الإصدار السابق ----
    final oldDb = await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 4,
        onCreate: (db, version) async {
          await db.execute('''
CREATE TABLE members (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  code TEXT UNIQUE,
  name TEXT NOT NULL,
  phone TEXT,
  height REAL,
  weight REAL,
  trainingProgram TEXT,
  notes TEXT,
  subscriptionType TEXT NOT NULL,
  startDate TEXT NOT NULL,
  endDate TEXT NOT NULL,
  status TEXT NOT NULL
)
''');
          await db.execute('''
CREATE TABLE subscriptions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  memberId INTEGER NOT NULL,
  type TEXT NOT NULL,
  startDate TEXT NOT NULL,
  endDate TEXT NOT NULL,
  price REAL NOT NULL,
  status TEXT NOT NULL,
  FOREIGN KEY (memberId) REFERENCES members(id) ON DELETE CASCADE
)
''');
          await db.execute('''
CREATE TABLE attendance (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  memberId INTEGER NOT NULL,
  date TEXT NOT NULL,
  time TEXT NOT NULL,
  FOREIGN KEY (memberId) REFERENCES members(id) ON DELETE CASCADE
)
''');
          await db.execute('''
CREATE TABLE payments (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  memberId INTEGER,
  description TEXT NOT NULL,
  amount REAL NOT NULL,
  date TEXT NOT NULL,
  type TEXT NOT NULL
)
''');
          // المخطط القديم للحصص: dayOfWeek رقم + maxCapacity
          await db.execute('''
CREATE TABLE fitness_classes (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  title TEXT NOT NULL,
  trainerId INTEGER,
  trainerName TEXT,
  dayOfWeek INTEGER NOT NULL,
  startTime TEXT NOT NULL,
  endTime TEXT NOT NULL,
  room TEXT,
  maxCapacity INTEGER NOT NULL DEFAULT 20,
  pricePerSession REAL DEFAULT 0.0,
  isActive INTEGER NOT NULL DEFAULT 1
)
''');
          await db.execute('''
CREATE TABLE class_bookings (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  classId INTEGER NOT NULL,
  memberId INTEGER NOT NULL,
  memberName TEXT NOT NULL,
  memberPhone TEXT,
  bookingDate TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'confirmed',
  FOREIGN KEY (classId) REFERENCES fitness_classes(id) ON DELETE CASCADE,
  FOREIGN KEY (memberId) REFERENCES members(id) ON DELETE CASCADE
)
''');
          await db.execute('''
CREATE TABLE lockers (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  lockerNumber TEXT UNIQUE NOT NULL,
  section TEXT NOT NULL DEFAULT 'رجال',
  status TEXT NOT NULL DEFAULT 'available',
  currentMemberId INTEGER,
  currentMemberName TEXT,
  currentMemberPhone TEXT,
  rentalStartDate TEXT,
  rentalEndDate TEXT,
  rentalFee REAL DEFAULT 0.0,
  depositFee REAL DEFAULT 0.0,
  notes TEXT
)
''');
          await db.execute('''
CREATE TABLE users (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  username TEXT UNIQUE NOT NULL,
  displayName TEXT NOT NULL,
  passwordHash TEXT NOT NULL,
  pin TEXT,
  role TEXT NOT NULL DEFAULT 'receptionist',
  phone TEXT,
  isActive INTEGER NOT NULL DEFAULT 1,
  createdAt TEXT NOT NULL,
  lastLoginAt TEXT
)
''');
          await db.execute('''
CREATE TABLE trainers (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  phone TEXT,
  specialty TEXT,
  commissionRate REAL DEFAULT 0,
  notes TEXT,
  status TEXT NOT NULL DEFAULT 'نشط'
)
''');

          // بيانات قديمة
          await db.insert('members', {
            'name': 'عضو قديم',
            'subscriptionType': 'شهر',
            'startDate': '2024-01-01',
            'endDate': '2024-06-01',
            'status': 'نشط',
          });
          await db.insert('fitness_classes', {
            'title': 'حصة قديمة',
            'trainerName': 'كابتن قديم',
            'dayOfWeek': 1, // السبت في النظام القديم
            'startTime': '18:00',
            'endTime': '19:00',
            'room': 'صالة 1',
            'maxCapacity': 15,
            'pricePerSession': 50.0,
            'isActive': 1,
          });
          await db.insert('lockers', {
            'lockerNumber': '101',
            'section': 'رجال',
            'status': 'available',
            'rentalFee': 100.0,
            'depositFee': 50.0,
          });
          await db.insert('lockers', {
            'lockerNumber': '201',
            'section': 'سيدات',
            'status': 'available',
            'rentalFee': 100.0,
            'depositFee': 50.0,
          });
          await db.insert('trainers', {
            'name': 'كابتن عمولة',
            'specialty': 'لياقة',
            'commissionRate': 20.0, // نسبة مئوية في النظام القديم
          });
          await db.insert('users', {
            'username': 'admin',
            'displayName': 'مدير',
            'passwordHash': 'e6f2c2b6b0dd3a4f0c1a3e8b5f1a5a4b0b0d1b1f4a4b6a1e9c5d2f3a4b5c6d7e',
            'pin': '1111',
            'role': 'admin',
            'isActive': 1,
            'createdAt': '2024-01-01T00:00:00.000',
          });
        },
      ),
    );

    // بيانات فحص
    final oldClasses = await oldDb.query('fitness_classes');
    expect(oldClasses.length, 1);
    await oldDb.close();

    // ---- فتح القاعدة القديمة عبر DatabaseHelper (يطبّق الترحيل) ----
    DatabaseHelper.pathOverride = dbPath;
    final db = await DatabaseHelper.instance.database;

    // الأعمدة الجديدة أُضيفت
    final paymentsCols = await db.rawQuery('PRAGMA table_info(payments)');
    final paymentColNames = paymentsCols.map((c) => c['name']).toSet();
    expect(paymentColNames, containsAll(['createdAt', 'paymentMethod']));

    final memberCols = await db.rawQuery('PRAGMA table_info(members)');
    final memberColNames = memberCols.map((c) => c['name']).toSet();
    expect(memberColNames, containsAll(['freezeDays', 'frozenUntil']));

    final userCols = await db.rawQuery('PRAGMA table_info(users)');
    final userColNames = userCols.map((c) => c['name']).toSet();
    expect(userColNames, containsAll(['salt', 'mustChangePassword']));

    final classCols = await db.rawQuery('PRAGMA table_info(fitness_classes)');
    final classColNames = classCols.map((c) => c['name']).toSet();
    expect(classColNames, containsAll(['instructor', 'capacity', 'colorHex', 'notes']));

    // أيام الأسبوع حوّلت من رقم إلى نص
    final migrated = await db.query('fitness_classes');
    expect(migrated.first['dayOfWeek'], 'السبت');
    expect(migrated.first['instructor'], 'كابتن قديم');
    expect(migrated.first['capacity'], 15);

    // أقسام الخزائن وحّدت
    final lockers = await db.query('lockers', orderBy: 'lockerNumber ASC');
    expect(lockers[0]['section'], 'صالة رجال');
    expect(lockers[1]['section'], 'صالة سيدات');

    // نسبة عمولة المدرب وحّدت (0.20 بدل 20)
    final trainers = await db.query('trainers');
    expect((trainers.first['commissionRate'] as num).toDouble(), closeTo(0.20, 0.001));

    // خدمة الحصص تقرأ القاعدة المرحَّلة بدون أخطاء
    final service = FitnessClassService(database: db);
    final classes = await service.getClasses();
    expect(classes.length, 1);
    expect(classes.first.title, 'حصة قديمة');
    expect(classes.first.dayOfWeek, 'السبت');
    expect(classes.first.capacity, 15);
    expect(classes.first.instructor, 'كابتن قديم');

    // ولا يمكن تكرار الترحيل (idempotent)
    await DatabaseHelper.instance.close();
    final db2 = await DatabaseHelper.instance.database;
    final classes2 = await FitnessClassService(database: db2).getClasses();
    expect(classes2.length, 1);
    expect(classes2.first.dayOfWeek, 'السبت');
  });

  test('ترحيل قاعدة بيانات v1 قديمة جدًا إلى v5 لا يفقد الأعضاء والمدفوعات', () async {
    await DatabaseHelper.instance.close();
    tempDir = Directory.systemTemp.createTempSync('gym_migrate_v1_');
    final dbPath = '${tempDir.path}${Platform.pathSeparator}v1_gym_database.db';

    final oldDb = await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
CREATE TABLE members (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  subscriptionType TEXT NOT NULL,
  startDate TEXT NOT NULL,
  endDate TEXT NOT NULL,
  status TEXT NOT NULL
)
''');
          await db.execute('''
CREATE TABLE attendance (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  memberId INTEGER NOT NULL,
  date TEXT NOT NULL,
  time TEXT NOT NULL
)
''');
          await db.execute('''
CREATE TABLE payments (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  description TEXT NOT NULL,
  amount REAL NOT NULL,
  date TEXT NOT NULL,
  type TEXT NOT NULL
)
''');
          await db.insert('members', {
            'name': 'عضو من الإصدار الأول',
            'subscriptionType': 'شهر',
            'startDate': '2023-01-01',
            'endDate': '2023-02-01',
            'status': 'نشط',
          });
          await db.insert('payments', {
            'description': 'دفعة قديمة',
            'amount': 250.0,
            'date': '2023-01-01',
            'type': 'نقدي',
          });
        },
      ),
    );
    await oldDb.close();

    DatabaseHelper.pathOverride = dbPath;
    final db = await DatabaseHelper.instance.database;

    final members = await db.query('members');
    expect(members, hasLength(1));
    expect(members.first['name'], 'عضو من الإصدار الأول');

    final subscriptions = await db.query('subscriptions');
    expect(subscriptions, hasLength(1));
    expect(subscriptions.first['type'], 'شهر');

    final paymentCols =
        (await db.rawQuery('PRAGMA table_info(payments)')).map((c) => c['name']).toSet();
    expect(paymentCols, containsAll(['memberId', 'createdAt', 'paymentMethod']));

    final memberCols =
        (await db.rawQuery('PRAGMA table_info(members)')).map((c) => c['name']).toSet();
    expect(memberCols, containsAll(['code', 'height', 'weight', 'notes', 'freezeDays']));

    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name IN "
      "('audit_log','app_settings','login_attempts','role_permissions','users')",
    );
    expect(tables.length, 5);

    // idempotent: إعادة الفتح لا تكرّر الاشتراكات ولا تضيف أعمدة مرتين
    await DatabaseHelper.instance.close();
    final db2 = await DatabaseHelper.instance.database;
    expect(await db2.query('subscriptions'), hasLength(1));
  });
}
