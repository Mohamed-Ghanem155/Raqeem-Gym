import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/services/secure_crypto_service.dart';
import 'package:gym/main.dart';

/// مخزن أسرار وهمي يحاكي نجاح/فشل Keychain دون منصة حقيقية.
class FakeSecureStorage extends FlutterSecureStorage {
  FakeSecureStorage({this.failWrite = false, this.dropWrite = false});

  final bool failWrite;

  /// كتابة «تنجح» ظاهريًا لكن لا تحفظ شيئًا (محاكاة فقدان صامت).
  final bool dropWrite;
  final Map<String, String> values = {};

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      values[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (failWrite) {
      throw Exception('PlatformException(-34018, keychain entitlement)');
    }
    if (dropWrite) return;
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }
}

void main() {
  group('مفتاح قاعدة البيانات: حفظ دائم متحقق أو فشل واضح', () {
    test('فشل كتابة Keychain لا يعطي مفتاح ذاكرة مؤقتًا', () async {
      final crypto = SecureCryptoService(
        storage: FakeSecureStorage(failWrite: true),
      );
      await expectLater(
        crypto.exportKeyBase64(),
        throwsA(isA<SecureKeyStorageException>()),
      );
    });

    test('كتابة لا تحفظ فعليًا تُكتشف بإعادة القراءة', () async {
      final crypto = SecureCryptoService(
        storage: FakeSecureStorage(dropWrite: true),
      );
      await expectLater(
        crypto.exportKeyBase64(),
        throwsA(isA<SecureKeyStorageException>()),
      );
    });

    test('نجاح الحفظ يعيد نفس المفتاح عبر إعادة إنشاء الخدمة', () async {
      final storage = FakeSecureStorage();
      final first = await SecureCryptoService(storage: storage)
          .exportKeyBase64();
      // خدمة جديدة = إعادة تشغيل التطبيق على نفس مخزن الأسرار.
      final second = await SecureCryptoService(storage: storage)
          .exportKeyBase64();
      expect(second, first);
      expect(base64.decode(first).length, 32);
    });

    test('مفتاح محفوظ تالف لا يُكتب فوقه صامتًا', () async {
      final storage = FakeSecureStorage()
        ..values['raqeem_backup_aes_key_v1'] = 'not-a-valid-key';
      final crypto = SecureCryptoService(storage: storage);
      await expectLater(
        crypto.exportKeyBase64(),
        throwsA(isA<SecureKeyStorageException>()),
      );
      expect(storage.values['raqeem_backup_aes_key_v1'], 'not-a-valid-key');
    });

    test('استيراد مفتاح استرجاع يتحقق من حفظه قبل اعتماده', () async {
      final key = base64.encode(List<int>.generate(32, (i) => i));
      final failing = SecureCryptoService(
        storage: FakeSecureStorage(failWrite: true),
      );
      await expectLater(
        failing.importKeyBase64(key),
        throwsA(isA<SecureKeyStorageException>()),
      );

      final storage = FakeSecureStorage();
      await SecureCryptoService(storage: storage).importKeyBase64(key);
      expect(
        await SecureCryptoService(storage: storage).exportKeyBase64(),
        key,
      );
    });
  });

  group('قاعدة غير قابلة للفتح: عزل بلا حذف', () {
    test('خطأ 26 يُعرف كقاعدة غير قابلة للفتح', () {
      expect(
        DatabaseHelper.isUnreadableDatabaseError(
          Exception(
            'DatabaseException(ffi sqlite_error 26: file is not a database)',
          ),
        ),
        isTrue,
      );
      expect(
        DatabaseHelper.isUnreadableDatabaseError(Exception('disk full')),
        isFalse,
      );
    });

    test('العزل يعيد التسمية بتاريخ ويحتفظ بالمحتوى والملفات الجانبية',
        () async {
      final dir = await Directory.systemTemp.createTemp('gym_quarantine_');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/gym_database.db';
      await File(path).writeAsString('encrypted-with-lost-key');
      await File('$path-wal').writeAsString('wal');

      final quarantined = await DatabaseHelper.quarantineUnreadableDatabase(
        path,
        now: DateTime(2026, 12, 31, 16, 40),
      );

      expect(quarantined, isNotNull);
      expect(quarantined, contains('.unreadable-2026-12-31'));
      expect(await File(path).exists(), isFalse);
      expect(
        await File(quarantined!).readAsString(),
        'encrypted-with-lost-key',
      );
      expect(await File('$quarantined-wal').exists(), isTrue);
    });
  });

  testWidgets('بوابة البدء تعرض تحميلًا عربيًا لا شاشة سوداء', (tester) async {
    await tester.pumpWidget(const BootstrapApp());
    expect(find.text('جاري تجهيز Raqeem Gym…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
