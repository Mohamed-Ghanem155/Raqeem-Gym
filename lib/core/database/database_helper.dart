import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'dart:io' show Platform, File;
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import '../services/secure_crypto_service.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  /// اسم ملف قاعدة البيانات الرئيسي داخل مجلد المستندات.
  static const String dbFileName = 'gym_database.db';

  /// بادئة ملف الاستعادة المعلّق (يُطبَّق عند إعادة تشغيل التطبيق).
  static const String pendingRestoreSuffix = '.restore_pending';

  /// مسار مخصص لقاعدة البيانات (يُستخدم في الاختبارات الآلية).
  static String? pathOverride;

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) return _database!;
    _database = await _initDB(dbFileName);
    return _database!;
  }

  /// يغلق الاتصال الحالي بقاعدة البيانات (يُستخدم قبل الاستعادة/إعادة التشغيل).
  Future<void> close() async {
    try {
      if (_database != null && _database!.isOpen) {
        await _database!.close();
      }
    } catch (_) {
      // ignore
    }
    _database = null;
  }

  /// مسار ملف قاعدة البيانات على القرص.
  Future<String> getDatabasePath() async {
    final dbPath = await getApplicationDocumentsDirectory();
    return join(dbPath.path, dbFileName);
  }

  /// مفتاح SQLCipher: نفس مفتاح AES المستخدم للنسخ الاحتياطية، مخزّن في مخزن الأسرار.
  static Future<String> databasePassword() async {
    final crypto = SecureCryptoService();
    final key = await crypto.exportKeyBase64();
    return key.replaceAll("'", "''");
  }

  OpenDatabaseOptions _options({
    required String password,
    OnDatabaseCreateFn? onCreate,
    OnDatabaseVersionChangeFn? onUpgrade,
    bool readOnly = false,
  }) {
    return OpenDatabaseOptions(
      version: 5,
      readOnly: readOnly,
      onCreate: onCreate,
      onUpgrade: onUpgrade,
      onConfigure: (db) async {
        // أول أمر على الاتصال — إلزامي مع SQLCipher.
        await db.execute("PRAGMA key = '$password'");
      },
    );
  }

  /// فتح قاعدة للقراءة فقط بنفس المفتاح (يستخدمه فاحص النسخ الاحتياطية).
  Future<Database> openReadOnlyEncrypted(String path) async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    if (pathOverride != null) {
      return databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
      );
    }
    return databaseFactory.openDatabase(
      path,
      options: _options(
        password: await databasePassword(),
        readOnly: true,
      ),
    );
  }

  /// ترحيل قاعدة قديمة غير مشفرة إلى SQLCipher دون فقدان البيانات.
  Future<bool> _migratePlainDatabaseIfNeeded(
      String path, String password) async {
    final file = File(path);
    if (!await file.exists()) return false;

    Database? probe;
    try {
      probe = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
      );
      final tables = await probe.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' LIMIT 1",
      );
      if (tables.isEmpty) return false; // قاعدة فارغة أو مشفرة
    } catch (_) {
      return false; // مشفرة بالفعل — لا ترحيل
    } finally {
      try {
        await probe?.close();
      } catch (_) {}
    }

    final migratingPath = '$path.migrating';
    Database? encrypted;
    try {
      // نقطة تفتيش قبل نسخ الملف لتجنب WAL غير مكتمل.
      final plain = await databaseFactory.openDatabase(path);
      await plain.execute('PRAGMA wal_checkpoint(TRUNCATE)');
      await plain.close();

      final migratingFile = File(migratingPath);
      if (await migratingFile.exists()) await migratingFile.delete();

      encrypted = await databaseFactory.openDatabase(
        migratingPath,
        options: _options(password: password),
      );
      final escapedPath = path.replaceAll("'", "''");
      await encrypted.execute("ATTACH DATABASE '$escapedPath' AS plain KEY ''");
      await encrypted.rawQuery("SELECT sqlcipher_export('main','plain')");
      await encrypted.execute('DETACH DATABASE plain');
      await encrypted.close();
      encrypted = null;

      await file.delete();
      for (final suffix in ['-wal', '-shm']) {
        final side = File('$path$suffix');
        if (await side.exists()) await side.delete();
      }
      await File(migratingPath).rename(path);
      debugPrint('[DatabaseHelper] Plain database migrated to SQLCipher.');
      return true;
    } catch (e, stack) {
      debugPrint('[DatabaseHelper] SQLCipher migration failed: $e\n$stack');
      try {
        await encrypted?.close();
      } catch (_) {}
      final partial = File(migratingPath);
      if (await partial.exists()) {
        try {
          await partial.delete();
        } catch (_) {}
      }
      return false; // نكمل بملف عادي — ما نكسرش النظام
    }
  }

  /// هل الخطأ يعني أن ملف القاعدة موجود لكنه غير قابل للفتح بالمفتاح
  /// الحالي (SQLCipher بمفتاح مختلف/ضائع، أو ملف تالف)؟
  static bool isUnreadableDatabaseError(Object error) {
    final text = error.toString().toLowerCase();
    return text.contains('file is not a database') ||
        text.contains('sqlite_error 26') ||
        text.contains('sqliteexception(26)');
  }

  /// عزل قاعدة غير قابلة للفتح بإعادة تسميتها بتاريخ واضح — لا حذف أبدًا.
  ///
  /// بيانات العميل الأولى على macOS شُفّرت بمفتاح ذاكرة ضائع؛ الملف نفسه
  /// هو الدليل الوحيد المتبقي وقد يُسترجع إن ظهر المفتاح، فلا نمسحه ولا
  /// نكتب فوقه. بعد العزل يبدأ التطبيق بقاعدة جديدة بالمفتاح المحفوظ
  /// دائمًا في مخزن أسرار النظام. يُرجع مسار الملف المعزول أو null إن لم
  /// يوجد ملف أصلًا.
  static Future<String?> quarantineUnreadableDatabase(
    String path, {
    DateTime? now,
  }) async {
    final file = File(path);
    if (!await file.exists()) return null;
    final stamp = (now ?? DateTime.now())
        .toIso8601String()
        .replaceAll(':', '-')
        .replaceAll('.', '-');
    var quarantinedPath = '$path.unreadable-$stamp';
    var counter = 1;
    while (await File(quarantinedPath).exists()) {
      counter++;
      quarantinedPath = '$path.unreadable-$stamp-$counter';
    }
    await file.rename(quarantinedPath);
    for (final suffix in ['-wal', '-shm']) {
      final side = File('$path$suffix');
      if (await side.exists()) {
        await side.rename('$quarantinedPath$suffix');
      }
    }
    debugPrint(
      '[DatabaseHelper] Unreadable database quarantined (not deleted): '
      '$quarantinedPath',
    );
    return quarantinedPath;
  }

  Future<Database> _initDB(String filePath) async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    String path;
    final override = pathOverride;
    if (override != null) {
      path = override;
    } else {
      final dbPath = await getApplicationDocumentsDirectory();
      path = join(dbPath.path, filePath);
    }

    // تطبيق أي نسخة استعادة معلّقة قبل فتح القاعدة (يمنع الكتابة فوق ملف مستعاد).
    await _applyPendingRestore(path);

    if (override == null) {
      // المفتاح يُحفظ دائمًا ويُتحقق منه قبل لمس ملف القاعدة؛ إن تعذّر
      // الحفظ يفشل البدء برسالة واضحة ولا تُنشأ قاعدة يتيمة.
      final password = await databasePassword();
      await _migratePlainDatabaseIfNeeded(path, password);
      Database database;
      try {
        database = await databaseFactory.openDatabase(
          path,
          options: _options(
            password: password,
            onCreate: _createDB,
            onUpgrade: _onUpgrade,
          ),
        );
        // إثبات أن الملف قابل للقراءة بالمفتاح الحالي فعلًا؛ الفتح الكسول
        // قد ينجح شكليًا ثم يفشل عند أول قراءة (sqlite_error 26).
        await database.rawQuery('PRAGMA user_version');
      } catch (e) {
        if (!isUnreadableDatabaseError(e)) rethrow;
        // قاعدة موجودة لا تُفتح بالمفتاح المحفوظ (مفتاح سابق ضائع أو تلف):
        // نعزلها بإعادة تسمية مؤرخة بلا حذف، ونبدأ قاعدة جديدة صراحة.
        final quarantined = await quarantineUnreadableDatabase(path);
        if (quarantined == null) rethrow;
        database = await databaseFactory.openDatabase(
          path,
          options: _options(
            password: password,
            onCreate: _createDB,
            onUpgrade: _onUpgrade,
          ),
        );
      }
      await database.execute('PRAGMA foreign_keys = ON');
      await _ensureAllTables(database);
      await _migrateSchema(database);
      return database;
    }

    // وضع الاختبار: قاعدة عادية بدون تشفير حتى ما تنكسرش الاختبارات.
    final database = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 5,
        onCreate: _createDB,
        onUpgrade: _onUpgrade,
      ),
    );
    await database.execute('PRAGMA foreign_keys = ON');
    await _ensureAllTables(database);
    await _migrateSchema(database);
    return database;
  }

  /// إنشاء/تحديث كل الجداولgpio المتابعة (idempotent).
  Future<void> _ensureAllTables(Database db) async {
    await _ensurePtTables(db);
    await _ensureGymProfileTable(db);
    await _ensureLicenseTable(db);
    await _ensureAppSettingsTable(db);
    await _ensureAuditLogTable(db);
    await _ensureLoginAttemptsTable(db);
    await _ensurePrintQueueTable(db);
    await _ensurePosTables(db);
    await _ensureUsersTable(db);
    await _ensureMeasurementsTable(db);
    await _ensureShiftsTable(db);
    await _ensureLockersTable(db);
    await _ensureClassesTables(db);
    await _ensureCrmTables(db);
    await _ensureGymBranchesAndHalls(db);
    await _ensureErpTables(db);
  }

  Future<void> _ensurePrintQueueTable(Database db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS print_queue (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  jobName TEXT NOT NULL,
  linesJson TEXT NOT NULL,
  kickDrawer INTEGER NOT NULL DEFAULT 0,
  attempts INTEGER NOT NULL DEFAULT 0,
  createdAt TEXT NOT NULL
)
''');
  }

  /// يطبّق نسخة استعادة معلّقة (إن وُجدت) على ملف قاعدة البيانات قبل فتحه.
  Future<void> _applyPendingRestore(String dbPath) async {
    final pending = File('$dbPath$pendingRestoreSuffix');
    if (!await pending.exists()) return;
    try {
      final target = File(dbPath);
      if (await target.exists()) {
        final safety = File(
          '$dbPath.pre_restore_${DateTime.now().millisecondsSinceEpoch}.bak',
        );
        await target.copy(safety.path);
      }
      await pending.copy(dbPath);
      await pending.delete();
      debugPrint('[DatabaseHelper] Pending restore applied successfully.');
    } catch (e) {
      debugPrint('[DatabaseHelper] Failed to apply pending restore: $e');
      if (await pending.exists()) {
        try {
          await pending.rename('$dbPath.restore_failed');
        } catch (_) {}
      }
    }
  }

  Future _createDB(Database db, int version) async {
    const idType = 'INTEGER PRIMARY KEY AUTOINCREMENT';
    const textType = 'TEXT NOT NULL';
    const textNullType = 'TEXT';
    const integerType = 'INTEGER NOT NULL';
    const doubleType = 'REAL NOT NULL';
    const doubleNullType = 'REAL';

    await db.execute('''
CREATE TABLE members (
  id $idType,
  code $textNullType UNIQUE,
  name $textType,
  phone $textNullType,
  height $doubleNullType,
  weight $doubleNullType,
  trainingProgram $textNullType,
  notes $textNullType,
  subscriptionType $textType,
  startDate $textType,
  endDate $textType,
  status $textType
)
''');

    await db.execute('''
CREATE TABLE subscriptions (
  id $idType,
  memberId $integerType,
  type $textType,
  startDate $textType,
  endDate $textType,
  price $doubleType,
  status $textType,
  FOREIGN KEY (memberId) REFERENCES members(id) ON DELETE CASCADE
)
''');

    await db.execute('''
CREATE TABLE attendance (
  id $idType,
  memberId $integerType,
  date $textType,
  time $textType,
  shiftId INTEGER,
  FOREIGN KEY (memberId) REFERENCES members(id) ON DELETE CASCADE
)
''');

    await db.execute('''
CREATE TABLE payments (
  id $idType,
  memberId INTEGER,
  description $textType,
  amount $doubleType,
  date $textType,
  type $textType
)
''');

    await _ensurePtTables(db);
  }

  Future _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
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

      final members = await db.query('members');
      for (var member in members) {
        await db.insert('subscriptions', {
          'memberId': member['id'],
          'type': member['subscriptionType'],
          'startDate': member['startDate'],
          'endDate': member['endDate'],
          'price': 0.0,
          'status': member['status'],
        });
      }

      await db.execute('ALTER TABLE payments ADD COLUMN memberId INTEGER');
    }

    if (oldVersion < 3) {
      // SQLite لا يسمح بإضافة عمود UNIQUE عبر ALTER TABLE. نضيف العمود ثم
      // نفرّد القيم بمؤشر مستقل (NULL مسموح له أكثر من صف في SQLite).
      await _addColumnIfMissing(db, 'members', 'code', 'TEXT');
      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_members_code ON members(code)',
      );
      await db.execute('ALTER TABLE members ADD COLUMN height REAL');
      await db.execute('ALTER TABLE members ADD COLUMN weight REAL');
      await db.execute('ALTER TABLE members ADD COLUMN trainingProgram TEXT');
      await db.execute('ALTER TABLE members ADD COLUMN notes TEXT');
    }

    if (oldVersion < 4) {
      await _ensurePtTables(db);
    }

    if (oldVersion < 5) {
      // ضمان وجود كل الجداول أولاً، ثم الترحيل (قد تكون جداول جديدة غير موجودة بعد)
      await _ensureAllTables(db);
      await _migrateSchema(db);
    }
  }

  /// إعدادات عامة للتطبيق (مفتاح/قيمة) تُستخدم لحالة النسخة التجريبية للترخيص.
  Future<void> _ensureAppSettingsTable(Database db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS app_settings (
  key TEXT PRIMARY KEY,
  value TEXT
)
''');
  }

  /// سجل تدقيق للعمليات الحساسة (حذف/تعديل/استعادة).
  Future<void> _ensureAuditLogTable(Database db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS audit_log (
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
    await _addColumnIfMissing(db, 'audit_log', 'rowHash', 'TEXT');
    await _addColumnIfMissing(db, 'audit_log', 'prevHash', 'TEXT');
    await _addColumnIfMissing(db, 'audit_log', 'hashVersion', 'INTEGER');
    await _addColumnIfMissing(db, 'audit_log', 'beforeValue', 'TEXT');
    await _addColumnIfMissing(db, 'audit_log', 'afterValue', 'TEXT');
  }

  /// محاولات الدخول الفاشلة — تُحفظ بشكل دائم حتى لا يُصفّر العدّاد
  /// بإعادة تشغيل التطبيق أو بتغيير ساعة النظام.
  Future<void> _ensureLoginAttemptsTable(Database db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS login_attempts (
  identifier TEXT PRIMARY KEY,
  failCount INTEGER NOT NULL DEFAULT 0,
  lockLevel INTEGER NOT NULL DEFAULT 0,
  lockedUntil TEXT,
  updatedAt TEXT
)
''');
  }

  /// أعمدة إضافية لأعمدة موجودة، تُنفَّذ فقط إذا لم تكن موجودة (idempotent).
  Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    final cols = await db.rawQuery('PRAGMA table_info($table)');
    if (cols.isEmpty) {
      // الجدول غير موجود أصلاً — لا يمكن إضافة عمود إليه
      return;
    }
    final exists = cols.any((c) => (c['name'] as String?) == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    }
  }

  /// ترحيل موحّد للمخطط: يضيف الأعمدة الناقصة ويصحّح القيم المتعارضة.
  /// يُنفَّذ في كل إقلاع ويضمن أن قواعد البيانات القديمة تطابق الكود الحالي.
  Future<void> _migrateSchema(Database db) async {
    // --- المدفوعات: وقت تسجيل دقيق + طريقة الدفع ---
    await _addColumnIfMissing(db, 'payments', 'createdAt', 'TEXT');
    await _addColumnIfMissing(
      db,
      'payments',
      'paymentMethod',
      "TEXT DEFAULT 'نقدي'",
    );

    // --- نقل الدفاتر الورقية: مصدر الإدخال ووقت الإدخال الفعلي ---
    // entrySource: 'live' عمل يومي، 'ledger' منقول من دفتر بتاريخ أصلي.
    // التاريخ الأصلي يبقى في أعمدة التاريخ نفسها، ووقت الإدخال الفعلي
    // منفصل (enteredAt / payments.createdAt) حتى لا يُزوَّر أيٌّ منهما.
    await _addColumnIfMissing(db, 'members', 'entrySource', "TEXT DEFAULT 'live'");
    await _addColumnIfMissing(db, 'members', 'enteredAt', 'TEXT');
    await _addColumnIfMissing(db, 'subscriptions', 'entrySource', "TEXT DEFAULT 'live'");
    await _addColumnIfMissing(db, 'subscriptions', 'enteredAt', 'TEXT');
    await _addColumnIfMissing(db, 'payments', 'entrySource', "TEXT DEFAULT 'live'");

    // --- الأعضاء: بيانات التجميد (لاحتساب الأيام المتبقية بدقة) ---
    await _addColumnIfMissing(db, 'members', 'freezeDays', 'INTEGER DEFAULT 0');
    await _addColumnIfMissing(db, 'members', 'frozenUntil', 'TEXT');

    // --- المستخدمون: salt لكل مستخدم + إجبار تغيير كلمة المرور الافتراضية ---
    await _addColumnIfMissing(db, 'users', 'salt', 'TEXT');
    await _addColumnIfMissing(
      db,
      'users',
      'mustChangePassword',
      'INTEGER DEFAULT 0',
    );

    // --- طلبات POS: دعم الإلغاء/المرتجع ---
    await _addColumnIfMissing(
      db,
      'pos_orders',
      'status',
      "TEXT DEFAULT 'completed'",
    );
    await _addColumnIfMissing(db, 'pos_orders', 'voidedAt', 'TEXT');
    await _addColumnIfMissing(db, 'pos_orders', 'voidReason', 'TEXT');

    // --- الحصص الجماعية: توحيد الأعمدة المستخدمة في الكود ---
    await _addColumnIfMissing(db, 'fitness_classes', 'instructor', 'TEXT');
    await _addColumnIfMissing(db, 'fitness_classes', 'capacity', 'INTEGER');
    await _addColumnIfMissing(
      db,
      'fitness_classes',
      'colorHex',
      "TEXT DEFAULT '#FF7643'",
    );
    await _addColumnIfMissing(db, 'fitness_classes', 'notes', 'TEXT');
    await _addColumnIfMissing(
      db,
      'fitness_classes',
      'pricePerSession',
      'REAL DEFAULT 0.0',
    );
    await _addColumnIfMissing(
      db,
      'fitness_classes',
      'isActive',
      'INTEGER NOT NULL DEFAULT 1',
    );

    // توحيد أسماء الأيام: من رقم (1=السبت) إلى نص عربي
    await db.rawUpdate('''
      UPDATE fitness_classes
      SET dayOfWeek = CASE CAST(dayOfWeek AS INTEGER)
        WHEN 1 THEN 'السبت'
        WHEN 2 THEN 'الأحد'
        WHEN 3 THEN 'الاثنين'
        WHEN 4 THEN 'الثلاثاء'
        WHEN 5 THEN 'الأربعاء'
        WHEN 6 THEN 'الخميس'
        WHEN 7 THEN 'الجمعة'
        ELSE dayOfWeek
      END
      WHERE typeof(dayOfWeek) = 'integer'
    ''');

    // نقل المدرب والسعة القديمة إلى الأعمدة الموحّدة
    await db.rawUpdate(
      "UPDATE fitness_classes SET instructor = trainerName WHERE (instructor IS NULL OR instructor = '') AND trainerName IS NOT NULL",
    );
    await db.rawUpdate(
      'UPDATE fitness_classes SET capacity = maxCapacity WHERE capacity IS NULL OR capacity = 0',
    );
    // توحيد كتابة أسماء الأيام (الإثنين → الاثنين)
    await db.rawUpdate(
      "UPDATE fitness_classes SET dayOfWeek = 'الاثنين' WHERE dayOfWeek = 'الإثنين'",
    );

    // --- الخزائن: توحيد أسماء الأقسام مع الواجهة ---
    await db.rawUpdate(
      "UPDATE lockers SET section = 'صالة رجال' WHERE section = 'رجال' OR section = 'A'",
    );
    await db.rawUpdate(
      "UPDATE lockers SET section = 'صالة سيدات' WHERE section = 'سيدات' OR section = 'B'",
    );

    // --- بوت انتهاء الاشتراك (على من تجاوز endDate) ---
    await _addColumnIfMissing(
      db,
      'crm_settings',
      'autoExpiredEnabled',
      'INTEGER DEFAULT 1',
    );

    // --- قوالب رسائل انتهاء الاشتراك ---
    await _addColumnIfMissing(
      db,
      'crm_settings',
      'expiredMessageTemplate',
      'TEXT',
    );

    // --- ربط سجلات الحضور بالوردية (لتمييز تكرار الدخول في نفس الوردية) ---
    await _addColumnIfMissing(db, 'attendance', 'shiftId', 'INTEGER');

    // --- سجل الرسائل: عمودا القناة والمعرّف من المزوّد ---
    await _addColumnIfMissing(db, 'crm_message_logs', 'sendMethod', 'TEXT');
    await _addColumnIfMissing(
      db,
      'crm_message_logs',
      'providerMessageId',
      'TEXT',
    );

    // --- واتساب كلاود API (أعمدة إعدادات CRM) ---
    await _addColumnIfMissing(
      db,
      'crm_settings',
      'waProvider',
      "TEXT DEFAULT 'wa_me'",
    );
    await _addColumnIfMissing(
      db,
      'crm_settings',
      'waMetaPhoneNumberId',
      "TEXT DEFAULT ''",
    );
    await _addColumnIfMissing(
      db,
      'crm_settings',
      'waMetaAccessToken',
      "TEXT DEFAULT ''",
    );
    await _addColumnIfMissing(
      db,
      'crm_settings',
      'waMetaApiVersion',
      "TEXT DEFAULT 'v21.0'",
    );
    await _addColumnIfMissing(
      db,
      'crm_settings',
      'waAutoSendEnabled',
      'INTEGER DEFAULT 0',
    );
    await _addColumnIfMissing(
      db,
      'crm_settings',
      'waAutoSendDailyLimit',
      'INTEGER DEFAULT 100',
    );

    // --- تعبئة paymentMethod للسجلات القديمة ---
    await db.rawUpdate(
      "UPDATE payments SET paymentMethod = 'نقدي' WHERE paymentMethod IS NULL OR paymentMethod = ''",
    );

    // --- توحيد نسب عمولة المدربين (تُخزَّن ككسر: 0.20 = 20%) ---
    await db.rawUpdate(
      'UPDATE trainers SET commissionRate = commissionRate / 100.0 WHERE commissionRate > 1',
    );

    // --- الورديات: رقم هاتف الكاشير (يُضاف للقواعد القديمة بدون أي خسارة بيانات) ---
    await _addColumnIfMissing(db, 'shifts', 'cashierPhone', 'TEXT');

    // --- توسعة ERP: ربط السجلات بالفروع ونقاط الولاء وحدود الدين ---
    await _addColumnIfMissing(db, 'members', 'branchId', 'INTEGER');
    await _addColumnIfMissing(
      db,
      'members',
      'loyaltyPoints',
      'INTEGER DEFAULT 0',
    );
    await _addColumnIfMissing(
      db,
      'members',
      'creditLimit',
      'REAL DEFAULT 0',
    );
    await _addColumnIfMissing(db, 'payments', 'branchId', 'INTEGER');
    await _addColumnIfMissing(db, 'attendance', 'branchId', 'INTEGER');
    await _addColumnIfMissing(db, 'pos_orders', 'branchId', 'INTEGER');
    await _addColumnIfMissing(db, 'pos_products', 'branchId', 'INTEGER');
    await _addColumnIfMissing(
      db,
      'pos_orders',
      'remainingAmount',
      'REAL NOT NULL DEFAULT 0',
    );
    await _addColumnIfMissing(db, 'shifts', 'branchId', 'INTEGER');
    await _addColumnIfMissing(db, 'fitness_classes', 'hallId', 'INTEGER');

    // --- backfill: كل سجل قديم ينتمي للفرع الرئيسي (حتى يعمل العزل فوراً) ---
    for (final table in [
      'members',
      'payments',
      'attendance',
      'pos_orders',
      'pos_products',
      'shifts',
      'expenses',
      'purchases',
      'stock_movements',
      'employees',
      'treasuries',
      'day_passes',
      'gym_halls',
    ]) {
      try {
        await db.execute(
          'UPDATE $table SET branchId = (SELECT id FROM gym_branches WHERE isMain = 1 LIMIT 1) '
          'WHERE branchId IS NULL',
        );
      } catch (_) {
        // جدول أو عمود غير متاح في نسخة قديمة — يُتجاهل بأمان.
      }
    }

    // --- فهارس الجداول الجديدة (أداء الاستعلامات مع نمو البيانات) ---
    for (final sql in [
      'CREATE INDEX IF NOT EXISTS idx_expenses_branch ON expenses(branchId)',
      'CREATE INDEX IF NOT EXISTS idx_expenses_date ON expenses(expenseDate)',
      'CREATE INDEX IF NOT EXISTS idx_purchases_supplier ON purchases(supplierId)',
      'CREATE INDEX IF NOT EXISTS idx_purchase_items_purchase ON purchase_items(purchaseId)',
      'CREATE INDEX IF NOT EXISTS idx_stock_movements_product ON stock_movements(productId)',
      'CREATE INDEX IF NOT EXISTS idx_stock_movements_branch ON stock_movements(branchId)',
      'CREATE INDEX IF NOT EXISTS idx_treasury_tx_treasury ON treasury_transactions(treasuryId)',
      'CREATE INDEX IF NOT EXISTS idx_payments_branch ON payments(branchId)',
      'CREATE INDEX IF NOT EXISTS idx_members_branch ON members(branchId)',
      'CREATE INDEX IF NOT EXISTS idx_attendance_branch ON attendance(branchId)',
      'CREATE INDEX IF NOT EXISTS idx_pos_orders_branch ON pos_orders(branchId)',
      'CREATE INDEX IF NOT EXISTS idx_salary_payments_employee ON salary_payments(employeeId)',
      'CREATE INDEX IF NOT EXISTS idx_advances_employee ON employee_advances(employeeId)',
    ]) {
      try {
        await db.execute(sql);
      } catch (_) {}
    }
  }

  Future<void> _ensurePtTables(Database db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS trainers (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  phone TEXT,
  specialty TEXT,
  commissionRate REAL DEFAULT 0,
  notes TEXT,
  status TEXT NOT NULL DEFAULT 'نشط',
  workingDays TEXT,
  shiftStart TEXT,
  shiftEnd TEXT
)
''');

    await _addColumnIfMissing(db, 'trainers', 'workingDays', 'TEXT');
    await _addColumnIfMissing(db, 'trainers', 'shiftStart', 'TEXT');
    await _addColumnIfMissing(db, 'trainers', 'shiftEnd', 'TEXT');

    await db.execute('''
CREATE TABLE IF NOT EXISTS pt_packages (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  sessionsCount INTEGER NOT NULL,
  price REAL NOT NULL,
  validityDays INTEGER NOT NULL DEFAULT 30,
  trainerCommission REAL DEFAULT 0,
  isSingleSession INTEGER NOT NULL DEFAULT 0,
  notes TEXT,
  status TEXT NOT NULL DEFAULT 'نشط'
)
''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS pt_subscriptions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  memberId INTEGER NOT NULL,
  trainerId INTEGER NOT NULL,
  packageType TEXT NOT NULL,
  totalSessions INTEGER NOT NULL,
  completedSessions INTEGER NOT NULL DEFAULT 0,
  price REAL NOT NULL,
  startDate TEXT NOT NULL,
  endDate TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'نشط',
  notes TEXT,
  FOREIGN KEY (memberId) REFERENCES members(id) ON DELETE CASCADE,
  FOREIGN KEY (trainerId) REFERENCES trainers(id) ON DELETE CASCADE
)
''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS pt_sessions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  ptSubscriptionId INTEGER NOT NULL,
  memberId INTEGER NOT NULL,
  trainerId INTEGER NOT NULL,
  date TEXT NOT NULL,
  time TEXT NOT NULL,
  notes TEXT,
  FOREIGN KEY (ptSubscriptionId) REFERENCES pt_subscriptions(id) ON DELETE CASCADE
)
''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS trainer_payouts (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  trainerId INTEGER NOT NULL,
  amount REAL NOT NULL,
  sessionsCount INTEGER NOT NULL DEFAULT 0,
  date TEXT NOT NULL,
  time TEXT NOT NULL,
  notes TEXT,
  paymentMethod TEXT DEFAULT 'نقدي',
  status TEXT NOT NULL DEFAULT 'تم الدفع',
  FOREIGN KEY (trainerId) REFERENCES trainers(id) ON DELETE CASCADE
)
''');

    // بذار الباقات الافتراضية إذا كان جدول الباقات فارغاً
    final pkgCountRes = await db.rawQuery('SELECT COUNT(*) as count FROM pt_packages');
    final pkgCount = (pkgCountRes.first['count'] as num?)?.toInt() ?? 0;
    if (pkgCount == 0) {
      final defaultPackages = [
        {'name': 'حصة فردية (بالسيشن)', 'sessionsCount': 1, 'price': 100.0, 'validityDays': 7, 'trainerCommission': 40.0, 'isSingleSession': 1, 'notes': 'حصة تدريب خاص واحدة يتم تحصيلها بالسيشن'},
        {'name': 'باقة 8 حصص (شهرية)', 'sessionsCount': 8, 'price': 600.0, 'validityDays': 30, 'trainerCommission': 200.0, 'isSingleSession': 0, 'notes': 'باقة تدريب خاص شهرية - حصتين أسبوعياً'},
        {'name': 'باقة 12 حصة (شهرية)', 'sessionsCount': 12, 'price': 850.0, 'validityDays': 35, 'trainerCommission': 300.0, 'isSingleSession': 0, 'notes': 'باقة تدريب خاص شهرية - 3 حصص أسبوعياً'},
        {'name': 'باقة 16 حصة (مكثفة)', 'sessionsCount': 16, 'price': 1100.0, 'validityDays': 45, 'trainerCommission': 400.0, 'isSingleSession': 0, 'notes': 'باقة مكثفة 4 حصص أسبوعياً'},
        {'name': 'باقة 24 حصة (شاملة)', 'sessionsCount': 24, 'price': 1500.0, 'validityDays': 60, 'trainerCommission': 600.0, 'isSingleSession': 0, 'notes': 'باقة تدريب شاملة لمدة شهرين'},
      ];
      for (final pkg in defaultPackages) {
        await db.insert('pt_packages', pkg);
      }
    }
  }

  Future<void> _ensureGymProfileTable(Database db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS gym_profile (
  id INTEGER PRIMARY KEY,
  gymName TEXT NOT NULL,
  phone TEXT,
  address TEXT,
  slogan TEXT,
  currency TEXT DEFAULT 'ج.م'
)
''');

    final res = await db.rawQuery('SELECT COUNT(*) as count FROM gym_profile');
    final count = (res.first['count'] as num?)?.toInt() ?? 0;
    if (count == 0) {
      await db.insert('gym_profile', {
        'id': 1,
        'gymName': 'Raqeem Gym',
        'phone': '01000000000',
        'address': 'الفرع الرئيسي',
        'slogan': 'صحتك ولياقتك أولويتنا 💪',
        'currency': 'ج.م',
      });
    }
  }

  Future<void> _ensureLicenseTable(Database db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS app_license (
  id INTEGER PRIMARY KEY,
  licenseToken TEXT NOT NULL,
  activatedAt TEXT NOT NULL
)
''');
  }

  Future<void> _ensurePosTables(Database db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS pos_products (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  barcode TEXT UNIQUE,
  name TEXT NOT NULL,
  category TEXT NOT NULL,
  costPrice REAL NOT NULL DEFAULT 0.0,
  sellingPrice REAL NOT NULL DEFAULT 0.0,
  stockQuantity INTEGER NOT NULL DEFAULT 0,
  minStockAlert INTEGER NOT NULL DEFAULT 5,
  unit TEXT NOT NULL DEFAULT 'قطعة',
  createdAt TEXT NOT NULL
)
''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS pos_orders (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  orderNumber TEXT NOT NULL UNIQUE,
  memberId INTEGER,
  customerName TEXT NOT NULL,
  totalAmount REAL NOT NULL,
  totalCost REAL NOT NULL DEFAULT 0.0,
  discount REAL NOT NULL DEFAULT 0.0,
  paidAmount REAL NOT NULL,
  paymentMethod TEXT NOT NULL DEFAULT 'نقدي',
  date TEXT NOT NULL,
  time TEXT NOT NULL,
  notes TEXT,
  FOREIGN KEY (memberId) REFERENCES members(id) ON DELETE SET NULL
)
''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS pos_order_items (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  orderId INTEGER NOT NULL,
  productId INTEGER NOT NULL,
  productName TEXT NOT NULL,
  quantity INTEGER NOT NULL,
  unitPrice REAL NOT NULL,
  unitCost REAL NOT NULL DEFAULT 0.0,
  subtotal REAL NOT NULL,
  FOREIGN KEY (orderId) REFERENCES pos_orders(id) ON DELETE CASCADE
)
''');

  }

  Future<void> _ensureUsersTable(Database db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS users (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  username TEXT UNIQUE NOT NULL,
  displayName TEXT NOT NULL,
  passwordHash TEXT NOT NULL,
  salt TEXT,
  pin TEXT,
  role TEXT NOT NULL DEFAULT 'receptionist',
  phone TEXT,
  isActive INTEGER NOT NULL DEFAULT 1,
  mustChangePassword INTEGER NOT NULL DEFAULT 0,
  createdAt TEXT NOT NULL,
  lastLoginAt TEXT
)
''');
  }

  Future<void> _ensureMeasurementsTable(Database db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS body_measurements (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  memberId INTEGER NOT NULL,
  date TEXT NOT NULL,
  weight REAL NOT NULL,
  height REAL,
  bodyFatPercentage REAL,
  muscleMass REAL,
  waterPercentage REAL,
  chest REAL,
  waist REAL,
  arms REAL,
  thighs REAL,
  bmi REAL,
  bmr REAL,
  notes TEXT,
  FOREIGN KEY (memberId) REFERENCES members(id) ON DELETE CASCADE
)
''');
  }

  Future<void> _ensureShiftsTable(Database db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS shifts (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  cashierId INTEGER,
  cashierName TEXT NOT NULL,
  cashierPhone TEXT,
  openedAt TEXT NOT NULL,
  closedAt TEXT,
  openingCash REAL NOT NULL DEFAULT 0.0,
  closingCashCounted REAL,
  expectedCash REAL,
  difference REAL DEFAULT 0.0,
  totalCard REAL DEFAULT 0.0,
  totalWallet REAL DEFAULT 0.0,
  totalRevenue REAL DEFAULT 0.0,
  totalExpenses REAL DEFAULT 0.0,
  notes TEXT,
  status TEXT NOT NULL DEFAULT 'open'
)
''');
  }

  Future<void> _ensureLockersTable(Database db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS lockers (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  lockerNumber TEXT UNIQUE NOT NULL,
  section TEXT NOT NULL DEFAULT 'صالة رجال',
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

    // Seed initial lockers if empty
    final lockerRes = await db.rawQuery(
      'SELECT COUNT(*) as count FROM lockers',
    );
    final count = (lockerRes.first['count'] as num?)?.toInt() ?? 0;
    if (count == 0) {
      for (int i = 101; i <= 112; i++) {
        await db.insert('lockers', {
          'lockerNumber': '$i',
          'section': 'صالة رجال',
          'status': 'available',
          'rentalFee': 100.0,
          'depositFee': 50.0,
        });
      }
      for (int i = 201; i <= 208; i++) {
        await db.insert('lockers', {
          'lockerNumber': '$i',
          'section': 'صالة سيدات',
          'status': 'available',
          'rentalFee': 100.0,
          'depositFee': 50.0,
        });
      }
    }
  }

  Future<void> _ensureClassesTables(Database db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS fitness_classes (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  title TEXT NOT NULL,
  trainerId INTEGER,
  trainerName TEXT,
  instructor TEXT,
  dayOfWeek TEXT NOT NULL,
  startTime TEXT NOT NULL,
  endTime TEXT NOT NULL,
  room TEXT,
  maxCapacity INTEGER NOT NULL DEFAULT 20,
  capacity INTEGER NOT NULL DEFAULT 20,
  colorHex TEXT DEFAULT '#FF7643',
  notes TEXT,
  pricePerSession REAL DEFAULT 0.0,
  isActive INTEGER NOT NULL DEFAULT 1
)
''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS class_bookings (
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

    // Seed starter classes if empty
    final classRes = await db.rawQuery(
      'SELECT COUNT(*) as count FROM fitness_classes',
    );
    final classCount = (classRes.first['count'] as num?)?.toInt() ?? 0;
    if (classCount == 0) {
      final starterClasses = [
        {
          'title': 'كروس فيت لياقة وقوة (Crossfit WOD)',
          'trainerName': 'كابتن أحمد سامي',
          'instructor': 'كابتن أحمد سامي',
          'dayOfWeek': 'السبت',
          'startTime': '18:00',
          'endTime': '19:00',
          'room': 'صالة الوظيفي (Zone A)',
          'maxCapacity': 15,
          'capacity': 15,
          'pricePerSession': 50.0,
          'isActive': 1,
        },
        {
          'title': 'سبينينج حرق دهون (Spinning Cardio)',
          'trainerName': 'كابتن محمود رضا',
          'instructor': 'كابتن محمود رضا',
          'dayOfWeek': 'الاثنين',
          'startTime': '19:30',
          'endTime': '20:30',
          'room': 'قاعة الدراجات (Spinning Studio)',
          'maxCapacity': 20,
          'capacity': 20,
          'pricePerSession': 40.0,
          'isActive': 1,
        },
        {
          'title': 'ملاكمة ولياقة بدنية (Boxing & Agility)',
          'trainerName': 'كابتن أحمد سامي',
          'instructor': 'كابتن أحمد سامي',
          'dayOfWeek': 'الأربعاء',
          'startTime': '20:00',
          'endTime': '21:00',
          'room': 'حلبة التدريب (Combat Arena)',
          'maxCapacity': 12,
          'capacity': 12,
          'pricePerSession': 60.0,
          'isActive': 1,
        },
      ];

      for (var c in starterClasses) {
        await db.insert('fitness_classes', c);
      }
    }
  }

  Future<void> _ensureCrmTables(Database db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS crm_settings (
  id INTEGER PRIMARY KEY,
  isEnabled INTEGER DEFAULT 1,
  whatsappConnected INTEGER DEFAULT 0,
  connectedPhoneNumber TEXT,
  autoWelcomeEnabled INTEGER DEFAULT 1,
  welcomeMessageTemplate TEXT,
  autoRenewalReminderEnabled INTEGER DEFAULT 1,
  autoExpiredEnabled INTEGER DEFAULT 1,
  renewalDaysBefore INTEGER DEFAULT 3,
  renewalMessageTemplate TEXT,
  expiredMessageTemplate TEXT,
  autoReceiptEnabled INTEGER DEFAULT 1,
  receiptMessageTemplate TEXT,
  autoInBodyEnabled INTEGER DEFAULT 1,
  inBodyMessageTemplate TEXT,
  autoWinBackEnabled INTEGER DEFAULT 1,
  winBackDays INTEGER DEFAULT 7,
  winBackMessageTemplate TEXT,
  ownerDailyReportEnabled INTEGER DEFAULT 1,
  ownerPhoneNumber TEXT,
  antiBanDelaySeconds INTEGER DEFAULT 4,
  isTrialActive INTEGER DEFAULT 1,
  trialStartedAt TEXT,
  crmLicenseKey TEXT,
  waProvider TEXT DEFAULT 'wa_me',
  waMetaPhoneNumberId TEXT DEFAULT '',
  waMetaAccessToken TEXT DEFAULT '',
  waMetaApiVersion TEXT DEFAULT 'v21.0',
  waAutoSendEnabled INTEGER DEFAULT 0,
  waAutoSendDailyLimit INTEGER DEFAULT 100
);
''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS crm_message_logs (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  recipientName TEXT NOT NULL,
  recipientPhone TEXT NOT NULL,
  messageType TEXT NOT NULL,
  messageText TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'sent',
  sentAt TEXT NOT NULL,
  errorMessage TEXT,
  sendMethod TEXT,
  providerMessageId TEXT
);
''');

    final crmRes = await db.rawQuery(
      'SELECT COUNT(*) as count FROM crm_settings',
    );
    final count = (crmRes.first['count'] as num?)?.toInt() ?? 0;
    if (count == 0) {
      await db.insert('crm_settings', {
        'id': 1,
        'isEnabled': 1,
        'whatsappConnected': 0,
        'connectedPhoneNumber': '01000000000',
        'autoWelcomeEnabled': 1,
        'welcomeMessageTemplate':
            'أهلاً بك كابتن {اسم_العضو} في عائلة {اسم_الجيم}! 🏋️\nسعداء بانضمامك معنا. كود اشتراكك هو: {كود_العضو}.\nلأي استفسار يمكنك التواصل معنا دائماً عبر هذا الرقم.',
        'autoRenewalReminderEnabled': 1,
        'autoExpiredEnabled': 1,
        'renewalDaysBefore': 3,
        'renewalMessageTemplate':
            'مرحباً كابتن {اسم_العضو} 🌹\nنود تذكيرك بأن اشتراكك في {اسم_الجيم} سينتهي خلال {الأيام_المتبقية} أيام (بتاريخ {تاريخ_الانتهاء}).\nبادر بالتجديد للحفاظ على استمرارية لياقتك وعروض التجديد الحصرية! 💪',
        'expiredMessageTemplate':
            'مرحباً كابتن {اسم_العضو} 🌹\nنود تنبيهك بأن اشتراكك في {اسم_الجيم} **انتهى** بتاريخ {تاريخ_الانتهاء}.\nمنتظرينك لتجديد الاشتراك ومواصلة رحلتك معنا! 💪\nللتواصل: {هاتف_الجيم}',
        'autoReceiptEnabled': 1,
        'receiptMessageTemplate':
            'إيصال دفع رسمي من {اسم_الجيم} 🧾\nعزيزي كابتن {اسم_العضو}، تم استلام مبلغ {المبلغ} {العملة} بنجاح مقابل: {نوع_المعاملة}.\nشكراً لثقتكم بنا! 🏋️',
        'autoInBodyEnabled': 1,
        'inBodyMessageTemplate':
            'تقرير InBody والتحول البدني من {اسم_الجيم} 📊\nكابتن {اسم_العضو}، تم تسجيل قياساتك الجديدة بنجاح:\n• الوزن: {الوزن} كجم\n• مؤشر كتلة الجسم BMI: {مؤشر_BMI}\n• معدل الحرق الأساسي BMR: {معدل_الحرق} سعرة\nعاش يا كابتن واستمر في التقدم نحو هدفك! 🎯',
        'autoWinBackEnabled': 1,
        'winBackDays': 7,
        'winBackMessageTemplate':
            'وحشتنا في الجيم يا كابتن {اسم_العضو}! 🏋️\nلاحظنا غيابك من {أيام_الغياب} أيام، وعضلاتك بتناديك! ننتظرك اليوم في {اسم_الجيم} لتمرين حماسي وكسر الروتين 💪',
        'ownerDailyReportEnabled': 1,
        'ownerPhoneNumber': '',
        'antiBanDelaySeconds': 4,
        'isTrialActive': 1,
        'trialStartedAt': DateTime.now().toIso8601String(),
        'crmLicenseKey': '',
        'waProvider': 'wa_me',
        'waMetaPhoneNumberId': '',
        'waMetaAccessToken': '',
        'waMetaApiVersion': 'v21.0',
        'waAutoSendEnabled': 0,
        'waAutoSendDailyLimit': 100,
      });
    }

    try {
      await db.execute('''
UPDATE crm_settings SET 
  welcomeMessageTemplate = REPLACE(welcomeMessageTemplate, '\\n', CHAR(10)),
  renewalMessageTemplate = REPLACE(renewalMessageTemplate, '\\n', CHAR(10)),
  receiptMessageTemplate = REPLACE(receiptMessageTemplate, '\\n', CHAR(10)),
  inBodyMessageTemplate = REPLACE(inBodyMessageTemplate, '\\n', CHAR(10)),
  winBackMessageTemplate = REPLACE(winBackMessageTemplate, '\\n', CHAR(10))
WHERE id = 1 AND welcomeMessageTemplate LIKE '%\\n%';
''');
    } catch (_) {}
  }

  Future<void> _ensureGymBranchesAndHalls(Database db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS gym_branches (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  phone TEXT,
  address TEXT,
  isMain INTEGER DEFAULT 0,
  status TEXT DEFAULT 'نشط',
  notes TEXT
)
''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS gym_halls (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  branchId INTEGER,
  branchName TEXT,
  name TEXT NOT NULL,
  type TEXT DEFAULT 'fitness',
  capacity INTEGER DEFAULT 30,
  status TEXT DEFAULT 'نشط',
  notes TEXT
)
''');

    // Seed default main branch if none exists
    final branchRes = await db.rawQuery('SELECT COUNT(*) as cnt FROM gym_branches');
    final branchCount = (branchRes.first['cnt'] as num?)?.toInt() ?? 0;
    int mainBranchId = 1;
    if (branchCount == 0) {
      final gymProfileRes = await db.query('gym_profile', where: 'id = 1');
      final gymName = gymProfileRes.isNotEmpty ? (gymProfileRes.first['gymName'] as String? ?? 'الفرع الرئيسي') : 'الفرع الرئيسي';
      final phone = gymProfileRes.isNotEmpty ? (gymProfileRes.first['phone'] as String? ?? '01000000000') : '01000000000';
      final address = gymProfileRes.isNotEmpty ? (gymProfileRes.first['address'] as String? ?? 'الفرع الرئيسي') : 'الفرع الرئيسي';

      mainBranchId = await db.insert('gym_branches', {
        'name': 'الفرع الرئيسي ($gymName)',
        'phone': phone,
        'address': address,
        'isMain': 1,
        'status': 'نشط',
      });
    } else {
      final firstBranch = await db.query('gym_branches', limit: 1);
      mainBranchId = (firstBranch.first['id'] as num).toInt();
    }

    // Seed default halls if none exists
    final hallRes = await db.rawQuery('SELECT COUNT(*) as cnt FROM gym_halls');
    final hallCount = (hallRes.first['cnt'] as num?)?.toInt() ?? 0;
    if (hallCount == 0) {
      final defaultHalls = [
        {'name': 'صالة اللياقة والكارديو 1', 'type': 'cardio', 'capacity': 25},
        {'name': 'صالة الحديد والأجهزة الرئيسية', 'type': 'fitness', 'capacity': 50},
        {'name': 'قاعة التمارين الجماعية (Studio A)', 'type': 'studio', 'capacity': 20},
        {'name': 'صالة الملاكمة وCrossFit', 'type': 'boxing', 'capacity': 20},
        {'name': 'صالة دواليب الرجال', 'type': 'lockers', 'capacity': 100},
        {'name': 'صالة دواليب السيدات', 'type': 'lockers', 'capacity': 50},
      ];
      for (final h in defaultHalls) {
        await db.insert('gym_halls', {
          'branchId': mainBranchId,
          'branchName': 'الفرع الرئيسي',
          'name': h['name'],
          'type': h['type'],
          'capacity': h['capacity'],
          'status': 'نشط',
        });
      }
    }
  }

  /// جداول توسعة ERP (الموردون، المصروفات، الخزائن، المشتريات، المخزون، ...).
  /// تُنشأ بصيغة IF NOT EXISTS مع بذار افتراضي، فتبقى idempotent.
  Future<void> _ensureErpTables(Database db) async {
    await db.execute('''
CREATE TABLE IF NOT EXISTS suppliers (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL, company TEXT, phone TEXT, email TEXT, address TEXT,
  balance REAL DEFAULT 0, openingBalance REAL DEFAULT 0,
  isActive INTEGER DEFAULT 1, notes TEXT, createdAt TEXT
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS expense_categories (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL, isActive INTEGER DEFAULT 1
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS expenses (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  categoryId INTEGER, treasuryId INTEGER, amount REAL NOT NULL,
  expenseDate TEXT, description TEXT, paymentMethod TEXT DEFAULT 'نقدي',
  reference TEXT, branchId INTEGER, createdAt TEXT
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS treasuries (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL, type TEXT DEFAULT 'cash', balance REAL DEFAULT 0,
  isMain INTEGER DEFAULT 0, isActive INTEGER DEFAULT 1, branchId INTEGER
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS treasury_transactions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  treasuryId INTEGER NOT NULL, reference TEXT, amount REAL NOT NULL,
  type TEXT NOT NULL, description TEXT, paymentMethod TEXT DEFAULT 'نقدي',
  createdAt TEXT
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS purchases (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  reference TEXT, supplierId INTEGER NOT NULL, purchaseDate TEXT,
  subtotal REAL DEFAULT 0, discount REAL DEFAULT 0, total REAL DEFAULT 0,
  paid REAL DEFAULT 0, paymentMethod TEXT DEFAULT 'نقدي',
  notes TEXT, branchId INTEGER, createdAt TEXT
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS purchase_items (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  purchaseId INTEGER NOT NULL, productId INTEGER, productName TEXT,
  quantity REAL DEFAULT 0, unitCost REAL DEFAULT 0, total REAL DEFAULT 0
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS stock_lots (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  productId INTEGER NOT NULL, quantity REAL DEFAULT 0, unitCost REAL DEFAULT 0,
  expiryDate TEXT, purchaseId INTEGER, createdAt TEXT
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS stock_movements (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  productId INTEGER NOT NULL, type TEXT NOT NULL, reference TEXT,
  quantityIn REAL DEFAULT 0, quantityOut REAL DEFAULT 0,
  balanceAfter REAL DEFAULT 0, note TEXT, branchId INTEGER, createdAt TEXT
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS day_passes (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  memberId INTEGER, memberName TEXT, passDate TEXT, price REAL DEFAULT 0,
  paymentMethod TEXT DEFAULT 'نقدي', notes TEXT, branchId INTEGER, createdAt TEXT
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS role_permissions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  role TEXT NOT NULL, permission TEXT NOT NULL,
  allowed INTEGER DEFAULT 1
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS loyalty_transactions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  memberId INTEGER NOT NULL, points INTEGER NOT NULL,
  reason TEXT, createdAt TEXT
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS hold_sales (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  reference TEXT, payload TEXT NOT NULL, total REAL DEFAULT 0,
  branchId INTEGER, createdAt TEXT
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS employees (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL, phone TEXT, position TEXT, salary REAL DEFAULT 0,
  branchId INTEGER, isActive INTEGER DEFAULT 1, notes TEXT, createdAt TEXT
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS salary_payments (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  employeeId INTEGER NOT NULL, amount REAL NOT NULL, period TEXT,
  paymentDate TEXT, notes TEXT, createdAt TEXT
)
''');
    await db.execute('''
CREATE TABLE IF NOT EXISTS employee_advances (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  employeeId INTEGER NOT NULL, amount REAL NOT NULL, months INTEGER DEFAULT 1,
  monthlyAmount REAL DEFAULT 0, paidAmount REAL DEFAULT 0,
  status TEXT DEFAULT 'نشط', note TEXT, createdAt TEXT
)
''');

    // بذار الخزنة الرئيسية إذا كان الجدول فارغاً
    final treasuryRes = await db.rawQuery(
      'SELECT COUNT(*) as count FROM treasuries',
    );
    final treasuryCount = (treasuryRes.first['count'] as num?)?.toInt() ?? 0;
    if (treasuryCount == 0) {
      await db.insert('treasuries', {
        'name': 'الخزنة الرئيسية',
        'type': 'cash',
        'balance': 0.0,
        'isMain': 1,
        'isActive': 1,
      });
    }

    // بذار بنود المصروفات الافتراضية إذا كان الجدول فارغاً
    final categoryRes = await db.rawQuery(
      'SELECT COUNT(*) as count FROM expense_categories',
    );
    final categoryCount = (categoryRes.first['count'] as num?)?.toInt() ?? 0;
    if (categoryCount == 0) {
      for (final name in [
        'إيجار',
        'كهرباء/مياه',
        'نظافة',
        'تسويق',
        'صيانة',
        'متنوع',
      ]) {
        await db.insert('expense_categories', {'name': name, 'isActive': 1});
      }
    }
  }
}
