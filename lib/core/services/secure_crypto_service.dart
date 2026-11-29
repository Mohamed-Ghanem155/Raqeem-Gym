import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pointycastle/export.dart';

/// تشفير قوي للنسخ الاحتياطية: AES-256-GCM.
/// المفتاح عشوائي 32 بايت ويُحفظ في مخزن أسرار النظام مش في الكود أو قاعدة البيانات.
class SecureCryptoService {
  static const String _keyStorageKey = 'raqeem_backup_aes_key_v1';
  static const int _keyLength = 32;
  static const int _ivLength = 12;
  static const int _macBits = 128;

  final FlutterSecureStorage _storage;

  SecureCryptoService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  Uint8List? _inMemoryFallbackKey;

  Future<Uint8List> _loadOrCreateKey() async {
    final random = Random.secure();
    try {
      final stored = await _storage.read(key: _keyStorageKey);
      if (stored != null) {
        final key = base64.decode(stored);
        if (key.length == _keyLength) return Uint8List.fromList(key);
      }
    } catch (_) {
      // بيئة اختبار بدون platform channels — نستخدم مفتاحًا في الذاكرة.
    }

    final key = _inMemoryFallbackKey ??= Uint8List.fromList(
      List<int>.generate(_keyLength, (_) => random.nextInt(256)),
    );
    try {
      await _storage.write(key: _keyStorageKey, value: base64.encode(key));
    } catch (_) {}
    return key;
  }

  /// تصدير المفتاح لنسخ احتياطية على جهاز آخر (احفظه في مكان آمن).
  Future<String> exportKeyBase64() async {
    return base64.encode(await _loadOrCreateKey());
  }

  /// استيراد مفتاح محفوظ من جهاز سابق — لازم يكون 32 بايت بالضبط.
  Future<void> importKeyBase64(String encoded) async {
    final decoded = base64.decode(encoded.trim());
    if (decoded.length != _keyLength) {
      throw ArgumentError('مفتاح التشفير يجب أن يكون 32 بايت');
    }
    await _storage.write(key: _keyStorageKey, value: base64.encode(decoded));
    _inMemoryFallbackKey = Uint8List.fromList(decoded);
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
  Future<Uint8List> encrypt(Uint8List plain) async {
    final random = Random.secure();
    final iv = Uint8List.fromList(
      List<int>.generate(_ivLength, (_) => random.nextInt(256)),
    );
    final processed = _cipher(true, await _loadOrCreateKey(), iv).process(plain);
    return Uint8List.fromList([...iv, ...processed]);
  }

  Future<Uint8List> decrypt(Uint8List payload) async {
    if (payload.length <= _ivLength + 16) {
      throw const FormatException('بيانات النسخة المشفرة غير صالحة');
    }
    final iv = payload.sublist(0, _ivLength);
    final ciphertext = payload.sublist(_ivLength);
    return _cipher(false, await _loadOrCreateKey(), iv).process(ciphertext);
  }
}
