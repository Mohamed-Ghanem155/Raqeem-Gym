import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../utils/password_hasher.dart';
import 'audit_log_service.dart';
import 'auth_service.dart';
import 'licensing_service.dart';
import 'secure_storage_factory.dart';

/// تخزين أسرار الاسترداد خارج قاعدة البيانات.
///
/// الهاش وبصمات أكواد المورّد المستعملة يعيشان في مخزن أسرار النظام،
/// فلا يضيع الاسترداد عند استعادة نسخة قديمة من قاعدة البيانات، ولا
/// يحتوي ملف القاعدة نفسه على أي سر قابل لإعادة الاستخدام.
abstract class AdminRecoverySecretStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class FlutterSecureAdminRecoveryStorage implements AdminRecoverySecretStorage {
  final FlutterSecureStorage _storage;

  FlutterSecureAdminRecoveryStorage([FlutterSecureStorage? storage])
      : _storage = storage ?? createSecureStorage();

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// تخزين ذاكرة للاختبارات فقط.
class InMemoryAdminRecoveryStorage implements AdminRecoverySecretStorage {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

class AdminRecoveryException implements Exception {
  final String message;
  final bool isLockedOut;
  final bool isValidationError;

  const AdminRecoveryException(
    this.message, {
    this.isLockedOut = false,
    this.isValidationError = false,
  });

  @override
  String toString() => message;
}

class _RecoveryProof {
  final String? usedJtiHash;

  const _RecoveryProof({this.usedJtiHash});
}

/// استرداد حساب المدير بطريقتين:
///
/// 1. كود استرداد محلي يظهر مرة واحدة ويُحفظ هاشه فقط.
/// 2. كود إعادة تعيين موقّع من المورّد (JWT) مربوط بالتطبيق والجهاز،
///    قصير العمر وأحادي الاستخدام.
///
/// لا تُنشئ هذه الخدمة مستخدمين، ولا تغيّر الأدوار، ولا تسجّل الدخول
/// تلقائياً. النجاح يغيّر كلمة مرور مدير موجود فقط ويعيد تفعيله.
class AdminRecoveryService {
  final AuthService _authService;
  final LicensingService _licensingService;
  final AuditLogService _auditLogService;
  final AdminRecoverySecretStorage _storage;
  final Duration _failureDelay;

  AdminRecoveryService({
    required AuthService authService,
    required LicensingService licensingService,
    required AuditLogService auditLogService,
    AdminRecoverySecretStorage? storage,
    Duration failureDelay = const Duration(milliseconds: 500),
  }) : _authService = authService,
       _licensingService = licensingService,
       _auditLogService = auditLogService,
       _storage = storage ?? FlutterSecureAdminRecoveryStorage(),
       _failureDelay = failureDelay;

  static const String hashStorageKey = 'raqeem_gym_admin_recovery_hash_v1';
  static const String setAtStorageKey = 'raqeem_gym_admin_recovery_set_at_v1';
  static const String usedJtiHashesStorageKey =
      'raqeem_gym_admin_recovery_used_jti_hashes_v1';

  static const String alphabet = 'ABCDEFGHJKMNPQRSTVWXYZ23456789';
  static const int codeLength = 16;

  static const String genericFailureMessage =
      'اسم المستخدم أو كود الاسترداد غير صحيح';

  /// نفس الرسالة لتبويب كود الشركة — باسم الكود الصحيح لهذا التبويب.
  static const String vendorFailureMessage =
      'اسم المستخدم أو كود الشركة غير صحيح';

  /// توليد كود خام من 16 رمزاً بلا أحرف متشابهة الشكل.
  static String generateRecoveryCode({Random? random}) {
    final rng = random ?? Random.secure();
    return List<String>.generate(
      codeLength,
      (_) => alphabet[rng.nextInt(alphabet.length)],
    ).join();
  }

  /// تطبيع إدخال المستخدم: أحرف كبيرة وبلا شرطات أو مسافات.
  static String normalizeRecoveryCode(String input) {
    return input.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
  }

  static bool isWellFormedRecoveryCode(String input) {
    final normalized = normalizeRecoveryCode(input);
    if (normalized.length != codeLength) return false;
    return normalized.split('').every(alphabet.contains);
  }

  /// عرض الكود في أربع مجموعات؛ الشرطات للعرض فقط.
  static String formatRecoveryCode(String input) {
    final normalized = normalizeRecoveryCode(input);
    final groups = <String>[];
    for (var i = 0; i < normalized.length; i += 4) {
      final end = i + 4 > normalized.length ? normalized.length : i + 4;
      groups.add(normalized.substring(i, end));
    }
    return groups.join('-');
  }

  Future<bool> hasRecoveryCode() async {
    final hash = await _storage.read(hashStorageKey);
    return hash != null &&
        hash.isNotEmpty &&
        hash.startsWith(PasswordHasher.prefix);
  }

  Future<DateTime?> recoveryCodeSetAt() async {
    final raw = await _storage.read(setAtStorageKey);
    final millis = int.tryParse(raw ?? '');
    if (millis == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(millis);
  }

  Future<String> machineId() => _licensingService.getMachineId();

  /// إنشاء/تجديد الكود من جلسة مدير نشطة (الإعداد الأول أو الإعدادات).
  ///
  /// الكود القديم يموت لحظة كتابة هاش الكود الجديد. يُرجع الكود الجديد
  /// مجمّعاً لعرضه مرة واحدة فقط.
  Future<String> generateAndStoreCode({
    required String username,
    required bool regenerated,
  }) async {
    if (!_authService.isAdmin) {
      throw const AdminRecoveryException(
        'إنشاء كود الاسترداد متاح للمدير فقط',
        isValidationError: true,
      );
    }

    final code = generateRecoveryCode();
    final hash = PasswordHasher.hash(code);
    await _storage.write(hashStorageKey, hash);
    try {
      await _storage.write(
        setAtStorageKey,
        DateTime.now().millisecondsSinceEpoch.toString(),
      );
    } catch (_) {
      // الكود نفسه صالح حتى لو تعذّر حفظ تاريخ الإنشاء للعرض في الإعدادات.
    }

    await _audit(
      regenerated ? 'recovery_code_regenerated' : 'recovery_code_generated',
      username: _normalizeUsername(username),
      details: regenerated ? 'regenerated' : 'generated',
    );
    return formatRecoveryCode(code);
  }

  Future<String> recoverWithRecoveryCode({
    required String username,
    required String recoveryCode,
    required String newPassword,
  }) {
    return _recover(
      username: username,
      newPassword: newPassword,
      path: 'recovery_code',
      verifyProof: () async {
        if (!isWellFormedRecoveryCode(recoveryCode)) return null;
        final storedHash = await _storage.read(hashStorageKey);
        if (storedHash == null || storedHash.isEmpty) return null;
        final normalized = normalizeRecoveryCode(recoveryCode);
        final result = PasswordHasher.verify(normalized, storedHash);
        return result.matches ? const _RecoveryProof() : null;
      },
    );
  }

  Future<String> recoverWithVendorCode({
    required String username,
    required String vendorCode,
    required String newPassword,
  }) {
    return _recover(
      username: username,
      newPassword: newPassword,
      path: 'vendor_reset_code',
      failureMessage: vendorFailureMessage,
      verifyProof: () async {
        final machineId = await _licensingService.getMachineId();
        final jti = _licensingService.verifyPasswordResetToken(
          vendorCode.replaceAll(RegExp(r'\s+'), ''),
          machineId,
        );
        if (jti == null) return null;

        final jtiHash = _hashJti(jti);
        final used = await _readUsedJtiHashes();
        if (used.contains(jtiHash)) return null;
        return _RecoveryProof(usedJtiHash: jtiHash);
      },
    );
  }

  Future<String> _recover({
    required String username,
    required String newPassword,
    required String path,
    required Future<_RecoveryProof?> Function() verifyProof,
    String failureMessage = genericFailureMessage,
  }) async {
    final normalizedUsername = _normalizeUsername(username);

    // شاشة الاسترداد غير موثّقة بطبيعتها؛ لا نسمح باستخدامها من جلسة قائمة.
    if (_authService.currentUser != null) {
      throw AdminRecoveryException(failureMessage, isValidationError: true);
    }

    final locked = await _authService.recoveryLockRemaining(normalizedUsername);
    if (locked != null) {
      await _audit(
        'recovery_locked_out',
        username: normalizedUsername,
        details: path,
      );
      throw AdminRecoveryException(
        'تم إيقاف الاسترداد مؤقتاً بعد محاولات خاطئة متكررة. '
        'حاول مرة أخرى بعد ${locked.inMinutes + 1} دقيقة.',
        isLockedOut: true,
      );
    }

    // سياسة كلمة المرور الحالية في Gym: 8 أحرف على الأقل بعد إزالة المسافات
    // الطرفية (نفس سلوك إنشاء المدير والدخول). خطأ السياسة لا يستهلك محاولة.
    if (newPassword.trim().length < 8) {
      throw const AdminRecoveryException(
        'كلمة المرور يجب ألا تقل عن 8 أحرف',
        isValidationError: true,
      );
    }

    _RecoveryProof? proof;
    try {
      final isAdmin = await _authService.isExistingAdminUsername(
        normalizedUsername,
      );
      proof = isAdmin ? await verifyProof() : null;
    } catch (_) {
      proof = null;
    }

    if (proof == null) {
      await _authService.registerRecoveryFailure(normalizedUsername);
      if (_failureDelay > Duration.zero) {
        await Future<void>.delayed(_failureDelay);
      }
      await _audit(
        'recovery_attempt_failed',
        username: normalizedUsername,
        details: path,
      );
      throw AdminRecoveryException(failureMessage);
    }

    final oldHash = await _storage.read(hashStorageKey);
    final oldSetAt = await _storage.read(setAtStorageKey);
    final oldUsedRaw = await _storage.read(usedJtiHashesStorageKey);

    final newCode = generateRecoveryCode();
    final newHash = PasswordHasher.hash(newCode);
    final newSetAt = DateTime.now().millisecondsSinceEpoch.toString();

    try {
      if (proof.usedJtiHash != null) {
        final used = await _readUsedJtiHashes()
          ..add(proof.usedJtiHash!);
        await _storage.write(
          usedJtiHashesStorageKey,
          jsonEncode(used.toList()..sort()),
        );
      }
      await _storage.write(hashStorageKey, newHash);
      await _storage.write(setAtStorageKey, newSetAt);

      final reset = await _authService.resetAdminPasswordForRecovery(
        username: normalizedUsername,
        newPassword: newPassword,
      );
      if (!reset) {
        throw StateError('admin password reset did not apply');
      }
    } catch (_) {
      // إعادة الأسرار كما كانت قدر الإمكان حتى لا يموت الكود القديم أو
      // يُستهلك كود المورّد إذا لم تُغيّر كلمة المرور فعلياً.
      await _restoreSecret(hashStorageKey, oldHash);
      await _restoreSecret(setAtStorageKey, oldSetAt);
      await _restoreSecret(usedJtiHashesStorageKey, oldUsedRaw);
      throw const AdminRecoveryException(
        'حدث خطأ غير متوقع. يرجى المحاولة لاحقاً.',
      );
    }

    await _audit(
      'admin_password_recovered',
      username: normalizedUsername,
      details: path,
    );
    await _audit(
      'recovery_code_regenerated',
      username: normalizedUsername,
      details: 'rotation_after_recovery',
    );

    return formatRecoveryCode(newCode);
  }

  Future<Set<String>> _readUsedJtiHashes() async {
    final raw = await _storage.read(usedJtiHashesStorageKey);
    if (raw == null || raw.isEmpty) return <String>{};
    final decoded = jsonDecode(raw);
    if (decoded is! List) {
      throw const FormatException('used jti store is corrupt');
    }
    return decoded.map((value) => value.toString()).toSet();
  }

  static String _hashJti(String jti) {
    return sha256.convert(utf8.encode(jti.trim().toLowerCase())).toString();
  }

  Future<void> _restoreSecret(String key, String? oldValue) async {
    try {
      if (oldValue == null) {
        await _storage.delete(key);
      } else {
        await _storage.write(key, oldValue);
      }
    } catch (_) {
      // أفضل جهد فقط؛ الخطأ الأصلي سيظهر للمستخدم كرسالة عامة.
    }
  }

  Future<void> _audit(
    String event, {
    required String username,
    required String details,
  }) async {
    try {
      await _auditLogService.log(
        action: event,
        entityType: 'admin_recovery',
        details: details,
        username: username,
      );
    } catch (_) {
      // AuditLogService نفسه لا يرمي عادة؛ لا نوقف الاسترداد بسبب السجل.
    }
  }

  static String _normalizeUsername(String username) =>
      username.trim().toLowerCase();
}
