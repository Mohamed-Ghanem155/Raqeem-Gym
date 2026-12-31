import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'secure_storage_factory.dart';

/// يخزّن البيانات الحساسة خارج قاعدة البيانات وأي ملفات قابلة للنسخ.
class SecureSettingsService {
  static const String waTokenKey = 'wa_meta_access_token';
  static const String waPhoneIdKey = 'wa_meta_phone_number_id';

  final FlutterSecureStorage _storage;

  SecureSettingsService({FlutterSecureStorage? storage})
      : _storage = storage ?? createSecureStorage();

  Future<String?> readWaToken() => _read(waTokenKey);
  Future<void> writeWaToken(String token) => _write(waTokenKey, token.trim());
  Future<void> clearWaToken() => _storage.delete(key: waTokenKey);

  Future<String?> readWaPhoneId() => _read(waPhoneIdKey);
  Future<void> writeWaPhoneId(String id) => _write(waPhoneIdKey, id.trim());

  Future<String?> _read(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (_) {
      return null;
    }
  }

  /// كتابة متحقق منها بإعادة القراءة: الفشل يظهر ولا يُبتلع، حتى لا
  /// يُحذف سر من مكانه القديم قبل ثبوت حفظه في مخزن الأسرار.
  Future<void> _write(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
      final readBack = await _storage.read(key: key);
      if (readBack != value) {
        throw StateError(
          'تعذّر حفظ الإعداد السري في مخزن أسرار نظام التشغيل. '
          'لم يتم تغيير أي بيانات، حاول مرة أخرى.',
        );
      }
    } on StateError {
      rethrow;
    } catch (e) {
      throw StateError(
        'تعذّر حفظ الإعداد السري في مخزن أسرار نظام التشغيل. '
        'لم يتم تغيير أي بيانات، حاول مرة أخرى.',
      );
    }
  }
}
