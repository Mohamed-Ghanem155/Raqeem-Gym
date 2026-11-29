import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// تشفير محلي لكلمات المرور ورموز PIN بدون أي سر مكتوب في الكود.
///
/// الصيغة الجديدة: `pbkdf2$iterations$salt$base64(derived)`.
/// تُقبل صيغ الإصدارات القديمة عند الدخول مع ترقية تلقائية.
class PasswordHasher {
  const PasswordHasher._();

  static const int iterations = 120000;
  static const int dkLen = 32;
  static const String prefix = r'pbkdf2$';

  static String generateSalt([int length = 24]) {
    final random = Random.secure();
    final values = List<int>.generate(length, (_) => random.nextInt(256));
    return base64Url.encode(values);
  }

  static List<int> _int32be(int value) => [
        (value >> 24) & 0xFF,
        (value >> 16) & 0xFF,
        (value >> 8) & 0xFF,
        value & 0xFF,
      ];

  /// PBKDF2-HMAC-SHA256 (غير متوفر في حزمة crypto 3.x).
  static List<int> pbkdf2(List<int> password, List<int> salt, int iterations, int dkLen) {
    const hLen = 32;
    final blockCount = (dkLen / hLen).ceil();
    final output = <int>[];
    for (var block = 1; block <= blockCount; block++) {
      final mac = Hmac(sha256, password);
      var u = mac.convert([...salt, ..._int32be(block)]).bytes;
      final t = List<int>.from(u);
      for (var i = 1; i < iterations; i++) {
        u = mac.convert(u).bytes;
        for (var j = 0; j < hLen; j++) {
          t[j] ^= u[j];
        }
      }
      final remaining = dkLen - output.length;
      output.addAll(t.take(remaining < hLen ? remaining : hLen));
    }
    return output;
  }

  static String hash(String password, {String? salt}) {
    final s = salt ?? generateSalt();
    final derived = pbkdf2(utf8.encode(password), utf8.encode(s), iterations, dkLen);
    return '$prefix$iterations\$$s\$${base64Url.encode(derived)}';
  }

  static ({bool matches, bool needsUpgrade}) verify(String password, String stored) {
    if (stored.startsWith(prefix)) {
      final parts = stored.split(r'$');
      if (parts.length == 4) {
        final storedIterations = int.tryParse(parts[1]) ?? iterations;
        final salt = parts[2];
        final expected = parts[3];
        final derived =
            pbkdf2(utf8.encode(password), utf8.encode(salt), storedIterations, dkLen);
        return (
          matches: _constantTimeEquals(base64Url.encode(derived), expected),
          needsUpgrade: storedIterations < iterations,
        );
      }
      return (matches: false, needsUpgrade: false);
    }

    // توافق مع البيانات القديمة: SHA-256 عادي أو salt:hash.
    if (stored.contains(':')) {
      final parts = stored.split(':');
      if (parts.length == 2) {
        final legacy = '${parts[0]}:${sha256.convert(utf8.encode('${parts[0]}:$password')).toString()}';
        return (matches: _constantTimeEquals(legacy, stored), needsUpgrade: true);
      }
    }
    final plain = sha256.convert(utf8.encode(password)).toString();
    return (matches: _constantTimeEquals(plain, stored), needsUpgrade: true);
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
