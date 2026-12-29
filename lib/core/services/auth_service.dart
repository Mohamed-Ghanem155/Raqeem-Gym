import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import '../models/app_user.dart';
import 'audit_log_service.dart';
import 'clock_integrity_service.dart';
import '../utils/password_hasher.dart';

class AuthService {
  final Database database;
  late final ValueNotifier<AppUser?> currentUserNotifier;

  AuthService({required this.database}) {
    currentUserNotifier = ValueNotifier<AppUser?>(null);
  }

  AppUser? get currentUser => currentUserNotifier.value;
  bool get isAuthenticated => currentUser != null;
  bool get isAdmin => currentUser?.isAdmin ?? false;
  bool get isReceptionist => currentUser?.isReceptionist ?? false;

  // ------------------------------------------------------------------
  // الحماية من التخمين (Brute-force protection)
  // ------------------------------------------------------------------
  /// عدد المحاولات الفاشلة المسموح بها قبل القفل المؤقت.
  static const int maxFailedAttempts = 5;
  /// مدة القفل المؤقت بعد تجاوز الحد.
  static const Duration lockoutDuration = Duration(minutes: 5);

  /// بعد هذا التاريخ لا تُقبل صيغ التجزئة القديمة (SHA-256 / PIN نصي).
  /// الحساب الخامل يجب أن يُعاد تعيين كلمة مروره من شاشة المستخدمين.
  static final DateTime legacyHashCutoff = DateTime(2027, 6, 30);

  static bool get legacyHashesExpired => DateTime.now().isAfter(legacyHashCutoff);

  /// مرجع اختياضي لخدمة سلامة الساعة (لاستخدام الوقت الموثوق الذي لا يتراجع).
  ClockIntegrityService? clockIntegrity;

  /// آخر رسالة خطأ (تُعرض في شاشة الدخول).
  String? lastLoginError;

  /// آخر رسالة خطأ استرداد (عدّاد منفصل تماماً عن عدّاد الدخول).
  String? lastRecoveryError;

  /// يُضبط عند إنشاء أول مدير في هذه الجلسة حتى تعرض بوابة الاسترداد
  /// الكود في حوار إلزامي حتى لو تأخر فحص وجود مستخدمين عند بدء التطبيق.
  bool firstAdminJustCreated = false;

  /// هل المعرّف مقفل حالياً؟ ويُرجع المتبقي من زمن القفل.
  ///
  /// يعتمد على **الوقت الموثوق** (max بين ساعة النظام وآخر وقت موثّق)،
  /// لذا فإن رجوع ساعة النظام لا يُلغي القفل.
  Future<Duration?> lockRemaining(String identifier) async {
    final row = await _readAttempt(identifier);
    if (row == null) return null;
    final lockedUntil = DateTime.tryParse(row['lockedUntil'] as String? ?? '');
    if (lockedUntil == null) return null;
    final effectiveNow = _effectiveNow();
    final remaining = lockedUntil.difference(effectiveNow);
    if (remaining.isNegative) return null;
    return remaining;
  }

  static String _recoveryIdentifier(String username) =>
      'recovery:${username.trim().toLowerCase()}';

  /// قفل الاسترداد منفصل عن قفل الدخول وقفل PIN، لكنه يستخدم نفس
  /// جدول المحاولات ونفس التصعيد والوقت الموثوق.
  Future<Duration?> recoveryLockRemaining(String username) =>
      lockRemaining(_recoveryIdentifier(username));

  Future<void> registerRecoveryFailure(String username) =>
      _registerFailure(_recoveryIdentifier(username), recovery: true);

  /// هل يوجد مدير بهذا الاسم (نشطاً كان أو معطّلاً)؟
  ///
  /// لا تُرجع أي هاش؛ تُستخدم فقط لمنع الاسترداد لحساب غير مدير أو غير موجود.
  Future<bool> isExistingAdminUsername(String username) async {
    final rows = await database.query(
      'users',
      columns: ['id'],
      where: 'username = ? AND role = ?',
      whereArgs: [username.trim().toLowerCase(), 'admin'],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  /// إعادة تعيين كلمة مرور مدير موجود بعد إثبات الاسترداد خارج هذه الدالة.
  ///
  /// لا تنشئ مستخدماً ولا تغيّر الدور ولا تسجّل الدخول. تعيد تفعيل المدير
  /// وتمسح قفلي الدخول والاسترداد لهذا الاسم فقط (قفل PIN يبقى كما هو).
  Future<bool> resetAdminPasswordForRecovery({
    required String username,
    required String newPassword,
  }) async {
    if (currentUser != null) return false;
    final cleanUsername = username.trim().toLowerCase();
    if (newPassword.trim().length < 8) return false;

    var updated = false;
    await database.transaction((txn) async {
      final rows = await txn.query(
        'users',
        columns: ['id'],
        where: 'username = ? AND role = ?',
        whereArgs: [cleanUsername, 'admin'],
        limit: 1,
      );
      if (rows.isEmpty) return;

      final salt = generateSalt();
      final count = await txn.update(
        'users',
        {
          'passwordHash': hashPassword(newPassword, salt),
          'salt': salt,
          'isActive': 1,
          'mustChangePassword': 0,
        },
        where: 'id = ? AND role = ?',
        whereArgs: [rows.first['id'], 'admin'],
      );
      if (count != 1) return;

      await txn.delete(
        'login_attempts',
        where: 'identifier IN (?, ?)',
        whereArgs: ['user:$cleanUsername', _recoveryIdentifier(cleanUsername)],
      );
      updated = true;
    });

    if (updated) {
      lastLoginError = null;
      lastRecoveryError = null;
    }
    return updated;
  }

  /// الوقت الفعّال المستخدم في القيود الزمنية (لا يتراجع مع رجوع الساعة).
  DateTime _effectiveNow() {
    final now = DateTime.now();
    final trusted = clockIntegrity?.trustedNow;
    if (trusted != null && trusted.isAfter(now)) return trusted;
    return now;
  }

  Future<void> _registerFailure(String identifier, {bool recovery = false}) async {
    final row = await _readAttempt(identifier);
    var count = (row?['failCount'] as num?)?.toInt() ?? 0;
    var lockLevel = (row?['lockLevel'] as num?)?.toInt() ?? 0;

    // ملاحظة: العدّاد لا يُصفَّر بانتهاء القفل — يُصفَّر فقط عند دخول ناجح.
    // لذلك لا تنفع القفزة بساعة النظام في الحصول على محاولات مجانية جديدة.

    count++;
    DateTime? newLock;
    if (count >= maxFailedAttempts) {
      // مدة قفل متصاعدة: كل قفل يتجاوزه يضاعف المدة (حتى 8 ساعات كحد أقصى).
      // هذا يجعل القفز بساعة النظام للأمام بلا فائدة تُذكر، لأن العدّاد دائم
      // والقفل التالي أطول بكثير.
      final multiplier = 1 << (lockLevel > 6 ? 6 : lockLevel);
      final duration = Duration(minutes: lockoutDuration.inMinutes * multiplier);
      newLock = _effectiveNow().add(duration);
      lockLevel++;
      final message = recovery
          ? 'تم إيقاف الاسترداد مؤقتاً بعد $maxFailedAttempts محاولات فاشلة.\n'
              'حاول مرة أخرى بعد ${duration.inMinutes} دقيقة.'
          : 'تم إيقاف الدخول مؤقتاً بعد $maxFailedAttempts محاولات فاشلة.\n'
              'حاول مرة أخرى بعد ${duration.inMinutes} دقيقة.';
      if (recovery) {
        lastRecoveryError = message;
      } else {
        lastLoginError = message;
      }
    } else if (recovery) {
      // رسالة عامة واحدة: لا تكشف هل اسم المستخدم موجود أم لا.
      lastRecoveryError = 'اسم المستخدم أو كود الاسترداد غير صحيح';
    } else {
      final left = maxFailedAttempts - count;
      lastLoginError = 'بيانات الدخول غير صحيحة. المحاولات المتبقية: $left';
    }

    await _writeAttempt(identifier, count, lockLevel, newLock);
  }

  Future<void> _clearFailures(String identifier) async {
    lastLoginError = null;
    try {
      await database.delete('login_attempts', where: 'identifier = ?', whereArgs: [identifier]);
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> _readAttempt(String identifier) async {
    try {
      final rows = await database.query(
        'login_attempts',
        where: 'identifier = ?',
        whereArgs: [identifier],
        limit: 1,
      );
      return rows.isEmpty ? null : rows.first;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeAttempt(
    String identifier,
    int count,
    int lockLevel,
    DateTime? lockedUntil,
  ) async {
    try {
      await database.insert(
        'login_attempts',
        {
          'identifier': identifier,
          'failCount': count,
          'lockLevel': lockLevel,
          'lockedUntil': lockedUntil?.toIso8601String(),
          'updatedAt': _effectiveNow().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {}
  }

  /// مفيش أي كلمة مرور افتراضية — أول تشغيل ينشئ حساب المدير من الشاشة.
  static String generateSalt() => PasswordHasher.generateSalt();

  /// PBKDF2-HMAC-SHA256 بملح عشوائي لكل كلمة مرور.
  String hashPassword(String password, [String? salt]) =>
      PasswordHasher.hash(password.trim(), salt: salt);

  String hashPin(String pin) => PasswordHasher.hash(pin.trim());

  Future<bool> hasAnyUsers() async {
    final res = await database.rawQuery('SELECT COUNT(*) as count FROM users');
    return ((res.first['count'] as num?)?.toInt() ?? 0) > 0;
  }

  /// إنشاء حساب المدير في أول تشغيل — بدون أي بيانات دخول جاهزة.
  Future<AppUser> createFirstAdmin({
    required String username,
    required String displayName,
    required String password,
    required String pin,
  }) async {
    if (await hasAnyUsers()) {
      throw Exception('تم إنشاء حساب المدير بالفعل');
    }
    if (username.trim().isEmpty) throw Exception('اسم المستخدم مطلوب');
    if (password.trim().length < 8) {
      throw Exception('كلمة المرور يجب ألا تقل عن 8 أحرف');
    }
    if (!RegExp(r'^\d{4}$').hasMatch(pin.trim())) {
      throw Exception('رمز PIN يجب أن يكون 4 أرقام');
    }

    final now = DateTime.now().toIso8601String();
    final salt = generateSalt();
    final id = await database.insert('users', {
      'username': username.trim().toLowerCase(),
      'displayName': displayName.trim().isEmpty ? 'مدير النظام' : displayName.trim(),
      'passwordHash': hashPassword(password, salt),
      'salt': salt,
      'pin': hashPin(pin),
      'role': 'admin',
      'isActive': 1,
      'mustChangePassword': 0,
      'createdAt': now,
    });

    final row = await database.query(
      'users',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    final user = AppUser.fromMap(row.first);
    firstAdminJustCreated = true;
    currentUserNotifier.value = user;
    await _log('إنشاء حساب المدير', 'user', '$id', user.username);
    return user;
  }

  Future<bool> login({required String username, required String password}) async {
    try {
      final cleanUsername = username.trim().toLowerCase();
      final cleanPassword = password.trim();
      final identifier = 'user:$cleanUsername';

      // قفل مؤقت بعد محاولات تخمين متكررة
      final locked = await lockRemaining(identifier);
      if (locked != null) {
        lastLoginError =
            'تم إيقاف الدخول مؤقتاً. حاول مرة أخرى بعد ${locked.inMinutes + 1} دقيقة.';
        return false;
      }

      final rows = await database.query(
        'users',
        where: 'username = ? AND isActive = 1',
        whereArgs: [cleanUsername],
        limit: 1,
      );

      if (rows.isEmpty) {
        await _registerFailure(identifier);
        return false;
      }

      final userRow = rows.first;
      final storedHash = userRow['passwordHash'] as String?;
      final storedSalt = userRow['salt'] as String?;
      final storedPin = userRow['pin'] as String?;

      if (_legacyHashBlocked(storedHash) || _legacyHashBlocked(storedPin)) {
        lastLoginError =
            'هذا الحساب ما زال يستخدم صيغة تجزئة قديمة غير آمنة، وانتهت مهلة '
            'الترقية. اطلب من مدير النظام إعادة تعيين كلمة المرور ورمز PIN.';
        await _log(
          'محاولة دخول بصيغة قديمة منتهية المهلة',
          'user',
          '${userRow['id']}',
          cleanUsername,
        );
        return false;
      }

      final passwordCheck =
          _verifyPasswordResult(storedHash, storedSalt, cleanPassword);
      final pinCheck = _verifyPinResult(storedPin, cleanPassword);

      if (passwordCheck.matches || pinCheck.matches) {
        final nowStr = DateTime.now().toIso8601String();
        final upgrades = <String, dynamic>{'lastLoginAt': nowStr};
        if (passwordCheck.matches && passwordCheck.needsUpgrade) {
          upgrades['passwordHash'] = hashPassword(cleanPassword);
          upgrades['salt'] = '';
        }
        if (pinCheck.matches && pinCheck.needsUpgrade && cleanPassword.length == 4) {
          upgrades['pin'] = hashPin(cleanPassword);
        }
        await database.update(
          'users',
          upgrades,
          where: 'id = ?',
          whereArgs: [userRow['id']],
        );

        final user = AppUser.fromMap(userRow).copyWith(lastLoginAt: nowStr);
        currentUserNotifier.value = user;
        await _clearFailures(identifier);
        await _log('تسجيل دخول', 'user', '${userRow['id']}', cleanUsername);
        return true;
      }

      await _registerFailure(identifier);
      await _log('محاولة دخول فاشلة', 'user', '${userRow['id']}', cleanUsername);
      return false;
    } catch (e) {
      debugPrint('[AuthService] Login error: $e');
      return false;
    }
  }

  /// هل الحساب محبوس بسبب صيغة تجزئة قديمة انتهت مهلتها؟
  bool _legacyHashBlocked(String? stored) {
    if (stored == null || stored.isEmpty) return false;
    if (stored.startsWith(PasswordHasher.prefix)) return false;
    return legacyHashesExpired;
  }

  /// تحقق يدعم PBKDF2 الجديد وصيغ SHA-256 القديمة (لترقية الحسابات القديمة).
  ({bool matches, bool needsUpgrade}) _verifyPasswordResult(
      String? storedHash, String? storedSalt, String password) {
    if (storedHash == null) return (matches: false, needsUpgrade: false);
    if (storedHash.startsWith(PasswordHasher.prefix)) {
      return PasswordHasher.verify(password, storedHash);
    }
    if (storedSalt != null && storedSalt.isNotEmpty) {
      final legacy = sha256.convert(utf8.encode('$storedSalt::$password')).toString();
      return (matches: storedHash == legacy, needsUpgrade: true);
    }
    final legacy = sha256.convert(utf8.encode(password)).toString();
    return (matches: storedHash == legacy, needsUpgrade: true);
  }

  ({bool matches, bool needsUpgrade}) _verifyPinResult(
      String? storedPin, String pin) {
    if (storedPin == null || storedPin.isEmpty) {
      return (matches: false, needsUpgrade: false);
    }
    if (storedPin.startsWith(PasswordHasher.prefix)) {
      return PasswordHasher.verify(pin, storedPin);
    }
    // PIN القديم مخزّن صريحًا — يُقبل مرة واحدة ثم يُرقّى.
    return (matches: storedPin == pin, needsUpgrade: true);
  }

  Future<bool> loginWithPin(String pin) async {
    try {
      final cleanPin = pin.trim();
      if (cleanPin.isEmpty) return false;
      // العدّاد مربوط بالجهاز لا بقيمة الـ PIN: أي تخمين خاطئ يستهلك محاولة،
      // فلا يستطيع المهاجم تجربة كل الأرقام بلا قفل.
      const identifier = 'pin:device';

      final locked = await lockRemaining(identifier);
      if (locked != null) {
        lastLoginError =
            'تم إيقاف الدخول مؤقتاً. حاول مرة أخرى بعد ${locked.inMinutes + 1} دقيقة.';
        return false;
      }

      final rows = await database.query('users', where: 'isActive = 1');
      Map<String, dynamic>? matched;
      ({bool matches, bool needsUpgrade})? check;
      for (final row in rows) {
        if (_legacyHashBlocked(row['pin'] as String?)) continue;
        final result = _verifyPinResult(row['pin'] as String?, cleanPin);
        if (result.matches) {
          matched = row;
          check = result;
          break;
        }
      }

      if (matched == null) {
        await _registerFailure(identifier);
        if (await lockRemaining(identifier) != null) {
          await _log(
            'قفل الدخول بـ PIN بعد محاولات فاشلة',
            'user',
            null,
            'تم قفل الجهاز مؤقتاً بعد $maxFailedAttempts محاولات',
          );
        }
        return false;
      }

      final userRow = matched;
      final nowStr = DateTime.now().toIso8601String();
      final updates = <String, dynamic>{'lastLoginAt': nowStr};
      if (check!.needsUpgrade) updates['pin'] = hashPin(cleanPin);
      await database.update(
        'users',
        updates,
        where: 'id = ?',
        whereArgs: [userRow['id']],
      );

      final user = AppUser.fromMap(userRow).copyWith(lastLoginAt: nowStr);
      currentUserNotifier.value = user;
      await _clearFailures(identifier);
      await _log('تسجيل دخول بـ PIN', 'user', '${userRow['id']}', '${userRow['username']}');
      return true;
    } catch (e) {
      debugPrint('[AuthService] PIN Login error: $e');
      return false;
    }
  }

  void logout() {
    final username = currentUser?.username;
    currentUserNotifier.value = null;
    if (username != null) {
      _log('تسجيل خروج', 'user', null, username);
    }
  }

  /// كتابة عملية في سجل التدقيق (بدون إيقاف العملية الأصلية عند الفشل).
  Future<void> _log(
    String action,
    String entityType,
    String? entityId,
    String? details, {
    String? beforeValue,
    String? afterValue,
  }) async {
    try {
      await AuditLogService(database: database).log(
        action: action,
        entityType: entityType,
        entityId: entityId,
        details: details,
        username: currentUser?.username,
        beforeValue: beforeValue,
        afterValue: afterValue,
      );
    } catch (_) {}
  }

  /// ملخص آمن لحالة المستخدم (بدون أي هاش أو PIN) قبل/بعد التعديل.
  String _userStateSummary(Map<String, dynamic>? row) {
    if (row == null) return 'غير موجود';
    final role = row['role']?.toString() ?? '?';
    final active = (row['isActive'] as num?)?.toInt() == 1 ? 'نشط' : 'معطّل';
    final mustChange =
        (row['mustChangePassword'] as num?)?.toInt() == 1 ? 'تغيير إجباري' : 'عادي';
    return '$role — $active — كلمة المرور: $mustChange';
  }

  /// قائمة كل المستخدمين (للإدارة).
  Future<List<AppUser>> getAllUsers() async {
    try {
      final rows = await database.query('users', orderBy: 'id ASC');
      return rows.map((r) => AppUser.fromMap(r)).toList();
    } catch (e) {
      debugPrint('[AuthService] Error loading users: $e');
      return [];
    }
  }

  /// يتحقق من أن الـ PIN غير مستخدم في حساب آخر (تفرّد PIN).
  Future<bool> isPinAvailable(String pin, {int? excludeUserId}) async {
    final clean = pin.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(clean)) return false;
    final rows = await database.query('users');
    for (final row in rows) {
      if (row['id'] == excludeUserId) continue;
      if (_verifyPinResult(row['pin'] as String?, clean).matches) return false;
    }
    return true;
  }

  /// يتحقق من أن المستخدم كلمة المرور الافتراضية (لإجبار تغييرها).
  Future<bool> hasDefaultPassword(int userId) async {
    final rows = await database.query(
      'users',
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return false;
    final row = rows.first;
    // مفيش كلمات مرور افتراضية — نعتمد على علامة الإجبار المخزّنة.
    return ((row['mustChangePassword'] as int? ?? 0) == 1);
  }

  /// عدد المديرين النشطين (لحماية آخر مدير في النظام).
  Future<int> countActiveAdmins({int? excludeUserId}) async {
    final res = await database.rawQuery(
      "SELECT COUNT(*) as count FROM users WHERE role = 'admin' AND isActive = 1 AND id != ?",
      [excludeUserId ?? -1],
    );
    return (res.first['count'] as num?)?.toInt() ?? 0;
  }

  Future<int> createUser(AppUser user, String password) async {
    if (password.trim().length < 8) {
      throw Exception('كلمة المرور يجب أن تكون 8 أحرف على الأقل');
    }
    final now = DateTime.now().toIso8601String();
    final salt = generateSalt();
    final userMap = user.toMap(passwordHash: hashPassword(password.trim(), salt), salt: salt);
    final rawPin = userMap['pin'] as String?;
    if (rawPin != null && rawPin.isNotEmpty && !rawPin.startsWith(PasswordHasher.prefix)) {
      if (!RegExp(r'^\d{4}$').hasMatch(rawPin.trim())) {
        throw Exception('رمز PIN يجب أن يكون 4 أرقام');
      }
      userMap['pin'] = hashPin(rawPin);
    }
    userMap['createdAt'] = now;
    userMap['mustChangePassword'] = user.mustChangePassword ? 1 : 0;
    final id = await database.insert('users', userMap);
    await _log('إضافة مستخدم', 'user', '$id', '${user.username} (${user.role.name})');
    return id;
  }

  Future<void> updateUser(AppUser user, {String? newPassword}) async {
    if (user.id == null) return;

    final oldRows = await database.query(
      'users',
      where: 'id = ?',
      whereArgs: [user.id],
      limit: 1,
    );
    final before = _userStateSummary(oldRows.isEmpty ? null : oldRows.first);

    // حراسة آخر مدير نشط: لا يمكن تنزيل صلاحية أو تعطيل آخر مدير في النظام.
    final isLosingAdmin = user.role != UserRole.admin || !user.isActive;
    if (isLosingAdmin) {
      final others = await countActiveAdmins(excludeUserId: user.id);
      if (others == 0) {
        throw Exception('لا يمكن تعطيل أو تنزيل صلاحية آخر مدير نشط في النظام.\nأضف حساب مدير آخر أولاً.');
      }
    }

    final userMap = user.toMap();
    final rawPin = userMap['pin'] as String?;
    if (rawPin != null &&
        rawPin.isNotEmpty &&
        !rawPin.startsWith(PasswordHasher.prefix)) {
      if (!RegExp(r'^\d{4}$').hasMatch(rawPin.trim())) {
        throw Exception('رمز PIN يجب أن يكون 4 أرقام');
      }
      userMap['pin'] = hashPin(rawPin);
    }
    if (newPassword != null && newPassword.trim().isNotEmpty) {
      if (newPassword.trim().length < 8) {
        throw Exception('كلمة المرور يجب أن تكون 8 أحرف على الأقل');
      }
      final salt = generateSalt();
      userMap['passwordHash'] = hashPassword(newPassword.trim(), salt);
      userMap['salt'] = salt;
      userMap['mustChangePassword'] = 0;
    }

    await database.update(
      'users',
      userMap,
      where: 'id = ?',
      whereArgs: [user.id],
    );

    // If currently logged in user was updated, refresh state
    if (currentUser?.id == user.id) {
      currentUserNotifier.value = user;
    }

    final passwordChanged = newPassword != null && newPassword.trim().isNotEmpty;
    await _log(
      'تعديل مستخدم',
      'user',
      '${user.id}',
      '${user.username} — الدور: ${user.role.name} — نشط: ${user.isActive}'
          '${passwordChanged ? ' — تم تغيير كلمة المرور' : ''}',
      beforeValue: before,
      afterValue: _userStateSummary({
        'role': user.role.name,
        'isActive': user.isActive ? 1 : 0,
        'mustChangePassword': passwordChanged ? 0 : 0,
      }),
    );
  }

  /// تغيير كلمة المرور للحساب الحالي (مع salt جديد).
  Future<void> changeOwnPassword(int userId, String newPassword, {String? newPin}) async {
    if (newPassword.trim().length < 8) {
      throw Exception('كلمة المرور يجب أن تكون 8 أحرف على الأقل');
    }
    final rows = await database.query('users', where: 'id = ?', whereArgs: [userId], limit: 1);
    if (rows.isEmpty) throw Exception('المستخدم غير موجود');

    final salt = generateSalt();
    final updates = <String, dynamic>{
      'passwordHash': hashPassword(newPassword, salt),
      'salt': salt,
      'mustChangePassword': 0,
    };

    if (newPin != null && newPin.trim().isNotEmpty) {
      if (!RegExp(r'^\d{4}$').hasMatch(newPin.trim())) {
        throw Exception('رمز PIN يجب أن يكون 4 أرقام');
      }
      if (!await isPinAvailable(newPin, excludeUserId: userId)) {
        throw Exception('رمز PIN مستخدم بالفعل في حساب آخر');
      }
      updates['pin'] = hashPin(newPin);
    }

    await database.update('users', updates, where: 'id = ?', whereArgs: [userId]);

    final refreshed = await database.query('users', where: 'id = ?', whereArgs: [userId], limit: 1);
    if (refreshed.isNotEmpty && currentUser?.id == userId) {
      currentUserNotifier.value = AppUser.fromMap(refreshed.first);
    }
    await _log(
      'تغيير كلمة المرور/PIN',
      'user',
      '$userId',
      newPin == null || newPin.trim().isEmpty
          ? 'كلمة المرور فقط'
          : 'كلمة المرور ورمز PIN',
      beforeValue: 'بيانات دخول قديمة (مشفّرة)',
      afterValue: 'بيانات دخول جديدة (مشفّرة)',
    );
  }

  Future<void> deleteUser(int userId) async {
    // Prevent deleting the main admin account if it's the last one
    final userRow = await database.query('users', where: 'id = ?', whereArgs: [userId]);
    if (userRow.isNotEmpty && userRow.first['username'] == 'admin') {
      final others = await countActiveAdmins(excludeUserId: userId);
      if (others == 0) {
        throw Exception('لا يمكن حذف حساب المدير الرئيسي للنظام (لا يوجد مدير نشط آخر)');
      }
    }
    final before = userRow.isEmpty ? null : userRow.first;
    await database.delete('users', where: 'id = ?', whereArgs: [userId]);
    await _log(
      'حذف مستخدم',
      'user',
      '$userId',
      before == null ? null : '${before['username']}',
      beforeValue: _userStateSummary(before),
      afterValue: 'محذوف',
    );
  }
}
