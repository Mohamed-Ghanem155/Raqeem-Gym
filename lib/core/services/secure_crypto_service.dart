import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pointycastle/export.dart';

import 'secure_storage_factory.dart';

/// فشل حفظ مفتاح التشفير في مخزن أسرار نظام التشغيل أو التحقق منه.
///
/// هذا فشل مغلق مقصود: لا نستخدم مفتاحًا مؤقتًا في الذاكرة أبدًا، لأن أي
/// قاعدة بيانات أو نسخة احتياطية تُنشأ بمفتاح مؤقت تصبح غير قابلة للفتح
/// بعد إغلاق التطبيق (عيب macOS المؤكد: sqlite_error 26 عند إعادة الفتح).
class SecureKeyStorageException implements Exception {
  final String message;
  final Object? cause;

  const SecureKeyStorageException(this.message, [this.cause]);

  @override
  String toString() => message;
}

/// تشفير قوي للنسخ الاحتياطية: AES-256-GCM.
/// المفتاح عشوائي 32 بايت ويُحفظ في مخزن أسرار النظام مش في الكود أو قاعدة البيانات.
class SecureCryptoService {
  static const String _keyStorageKey = 'raqeem_backup_aes_key_v1';
  static const int _keyLength = 32;
  static const int _ivLength = 12;
  static const int _macBits = 128;

  final FlutterSecureStorage _storage;

  SecureCryptoService({FlutterSecureStorage? storage})
      : _storage = storage ?? createSecureStorage();

  /// مفتاح تم التحقق من حفظه الدائم في مخزن الأسرار (قراءة راجعة مطابقة)،
  /// أو قُرئ منه أصلًا. لا يُخزَّن هنا أي مفتاح لم يُحفظ دائمًا.
  Uint8List? _verifiedKey;

  static const String _storageFailureMessage =
      'تعذّر حفظ مفتاح تشفير البيانات في مخزن أسرار نظام التشغيل. '
      'لن يبدأ البرنامج حتى لا تُنشأ بيانات لا يمكن فتحها لاحقًا. '
      'أعد تشغيل الجهاز وحاول مرة أخرى، وإن تكرر الخطأ تواصل مع الدعم.';

  Future<Uint8List> _loadOrCreateKey() async {
    final cached = _verifiedKey;
    if (cached != null) return cached;

    String? stored;
    try {
      stored = await _storage.read(key: _keyStorageKey);
    } catch (e) {
      throw SecureKeyStorageException(_storageFailureMessage, e);
    }

    if (stored != null) {
      List<int> decoded;
      try {
        decoded = base64.decode(stored);
      } catch (e) {
        // لا نكتب فوق مفتاح محفوظ تالف الشكل: قد تكون البيانات مشفرة به.
        throw SecureKeyStorageException(
          'مفتاح تشفير البيانات المحفوظ على هذا الجهاز غير صالح. '
          'لم يتم تغيير أي بيانات. تواصل مع الدعم لاستعادة المفتاح.',
          e,
        );
      }
      if (decoded.length != _keyLength) {
        throw const SecureKeyStorageException(
          'مفتاح تشفير البيانات المحفوظ على هذا الجهاز غير صالح. '
          'لم يتم تغيير أي بيانات. تواصل مع الدعم لاستعادة المفتاح.',
        );
      }
      return _verifiedKey = Uint8List.fromList(decoded);
    }

    // أول تشغيل: نولّد مفتاحًا ونحفظه ونتحقق بإعادة القراءة والمطابقة
    // قبل إرجاعه لأي استخدام (قاعدة بيانات/نسخ/ترخيص). إن فشل الحفظ أو
    // التحقق، نفشل بوضوح ولا ننشئ أي بيانات بمفتاح مؤقت.
    final random = Random.secure();
    final key = Uint8List.fromList(
      List<int>.generate(_keyLength, (_) => random.nextInt(256)),
    );
    final encoded = base64.encode(key);
    try {
      await _storage.write(key: _keyStorageKey, value: encoded);
      final readBack = await _storage.read(key: _keyStorageKey);
      if (readBack != encoded) {
        throw const SecureKeyStorageException(_storageFailureMessage);
      }
    } on SecureKeyStorageException {
      rethrow;
    } catch (e) {
      throw SecureKeyStorageException(_storageFailureMessage, e);
    }
    return _verifiedKey = key;
  }

  /// تصدير المفتاح لنسخ احتياطية على جهاز آخر (احفظه في مكان آمن).
  Future<String> exportKeyBase64() async {
    return base64.encode(await _loadOrCreateKey());
  }

  /// اشتقاق مفتاح مستقل لكل غرض (HKDF-SHA256) حتى لا يفتح تسرّب مفتاح
  /// واحد كل شيء: النسخ، سلسلة التدقيق، والتجربة.
  Future<Uint8List> derivedKey(String purpose) async {
    final master = await _loadOrCreateKey();
    // HKDF-Extract ثم HKDF-Expand لبلوك واحد بطول 32 بايت.
    final prk = Hmac(sha256, utf8.encode('raqeem-gym-hkdf-v1'))
        .convert(master)
        .bytes;
    final okm = Hmac(sha256, prk)
        .convert([...utf8.encode(purpose), 0x01])
        .bytes;
    return Uint8List.fromList(okm);
  }

  Future<String> derivedKeyBase64(String purpose) async =>
      base64.encode(await derivedKey(purpose));

  Future<Uint8List> _keyForPurpose(String? purpose) async =>
      purpose == null ? _loadOrCreateKey() : derivedKey(purpose);

  /// استيراد مفتاح محفوظ من جهاز سابق — لازم يكون 32 بايت بالضبط.
  Future<void> importKeyBase64(String encoded) async {
    final List<int> decoded;
    try {
      decoded = base64.decode(encoded.trim());
    } on FormatException {
      throw ArgumentError(
          'المفتاح غير صحيح — الصق مفتاح التشفير كاملًا كما نسخته من الجهاز السابق');
    }
    if (decoded.length != _keyLength) {
      throw ArgumentError(
          'المفتاح غير صحيح — الصق مفتاح التشفير كاملًا كما نسخته من الجهاز السابق');
    }
    final encodedKey = base64.encode(decoded);
    try {
      await _storage.write(key: _keyStorageKey, value: encodedKey);
      final readBack = await _storage.read(key: _keyStorageKey);
      if (readBack != encodedKey) {
        throw const SecureKeyStorageException(_storageFailureMessage);
      }
    } on SecureKeyStorageException {
      rethrow;
    } catch (e) {
      throw SecureKeyStorageException(_storageFailureMessage, e);
    }
    _verifiedKey = Uint8List.fromList(decoded);
  }

  GCMBlockCipher _cipher(bool encrypting, Uint8List key, Uint8List iv) {
    final cipher = GCMBlockCipher(AESEngine());
    cipher.init(
      encrypting,
      AEADParameters(KeyParameter(key), _macBits, iv, Uint8List(0)),
    );
    return cipher;
  }

  /// يُرجع: IV (12 بايت) + ciphertext + GCM tag.
  Future<Uint8List> encrypt(Uint8List plain, {String? purpose}) async {
    final random = Random.secure();
    final iv = Uint8List.fromList(
      List<int>.generate(_ivLength, (_) => random.nextInt(256)),
    );
    final processed =
        _cipher(true, await _keyForPurpose(purpose), iv).process(plain);
    return Uint8List.fromList([...iv, ...processed]);
  }

  Future<Uint8List> decrypt(Uint8List payload, {String? purpose}) async {
    if (payload.length <= _ivLength + 16) {
      throw const FormatException('بيانات النسخة المشفرة غير صالحة');
    }
    final iv = payload.sublist(0, _ivLength);
    final ciphertext = payload.sublist(_ivLength);
    return _cipher(false, await _keyForPurpose(purpose), iv).process(ciphertext);
  }

  static final List<int> _magic = utf8.encode('RQENC1');
  static const String backupKeyPurpose = 'backup-aes-v1';

  /// تشفير مع رأس يحدد الجهاز المالك — يمنع استعادة نسخة من جهاز آخر.
  Future<Uint8List> encryptWithOwner(Uint8List plain, String owner) async {
    final headerBytes =
        utf8.encode(jsonEncode({'v': 2, 'owner': owner, 'kdf': 'v2'}));
    final cipher = await encrypt(plain, purpose: backupKeyPurpose);
    return Uint8List.fromList([
      ..._magic,
      headerBytes.length & 0xFF,
      (headerBytes.length >> 8) & 0xFF,
      (headerBytes.length >> 16) & 0xFF,
      (headerBytes.length >> 24) & 0xFF,
      ...headerBytes,
      ...cipher,
    ]);
  }

  Future<Uint8List> decryptWithOwner(
      Uint8List payload, String expectedOwner) async {
    final hasMagic = payload.length >= _magic.length &&
        _bytesEqual(payload.sublist(0, _magic.length), _magic);
    if (!hasMagic) return decrypt(payload); // نسخ قديمة دون رأس

    var offset = _magic.length;
    final len = payload[offset] |
        (payload[offset + 1] << 8) |
        (payload[offset + 2] << 16) |
        (payload[offset + 3] << 24);
    offset += 4;
    final header =
        jsonDecode(utf8.decode(payload.sublist(offset, offset + len))) as Map;
    if (header['owner'] != expectedOwner) {
      throw StateError('هذه النسخة الاحتياطية مخصصة لجهاز آخر — لا يمكن استعادتها هنا.');
    }
    final purpose = header['kdf'] == 'v2' ? backupKeyPurpose : null;
    return decrypt(payload.sublist(offset + len), purpose: purpose);
  }

  static bool _bytesEqual(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
