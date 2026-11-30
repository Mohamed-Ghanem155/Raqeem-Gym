import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';

import 'secure_crypto_service.dart';

/// سجل تدقيق بسلسلة هاش (HMAC-SHA256) — أي تعديل على صف قديم ينكشف.
class AuditLogService {
  final Database database;
  final SecureCryptoService _crypto;

  AuditLogService({required this.database, SecureCryptoService? crypto})
      : _crypto = crypto ?? SecureCryptoService();

  static const String table = 'audit_log';
  static const String _genesis = 'GENESIS';
  static const String _keyPurpose = 'audit-hmac-v1';
  static const int _currentHashVersion = 2;

  /// نتيجة آخر فحص للسلسلة (null = لم يُفحص بعد).
  bool? lastChainOk;
  DateTime? lastChainCheckedAt;

  String _hmac(String prevHash, Map<String, dynamic> payload, String key) {
    final body = jsonEncode(payload);
    return Hmac(sha256, utf8.encode(key))
        .convert(utf8.encode('$prevHash|$body'))
        .toString();
  }

  Map<String, dynamic> _payload({
    required String createdAt,
    required String action,
    String? entityType,
    String? entityId,
    String? details,
    String? username,
    String? beforeValue,
    String? afterValue,
  }) {
    // القيم الفارغة لا تُضاف للحمولة حتى تبقى تواقيع الصفوف القديمة صالحة.
    final payload = <String, dynamic>{
      'createdAt': createdAt,
      'username': username,
      'action': action,
      'entityType': entityType,
      'entityId': entityId,
      'details': details,
    };
    if (beforeValue != null && beforeValue.isNotEmpty) {
      payload['beforeValue'] = beforeValue;
    }
    if (afterValue != null && afterValue.isNotEmpty) {
      payload['afterValue'] = afterValue;
    }
    return payload;
  }

  Future<void> log({
    required String action,
    String? entityType,
    String? entityId,
    String? details,
    String? username,
    String? beforeValue,
    String? afterValue,
  }) async {
    try {
      final last = await database.query(
        table,
        columns: ['rowHash'],
        orderBy: 'id DESC',
        limit: 1,
      );
      final prev =
          last.isEmpty ? _genesis : (last.first['rowHash'] as String? ?? _genesis);
      final createdAt = DateTime.now().toIso8601String();
      final payload = _payload(
        createdAt: createdAt,
        action: action,
        entityType: entityType,
        entityId: entityId,
        details: details,
        username: username,
        beforeValue: beforeValue,
        afterValue: afterValue,
      );
      final rowHash = _hmac(
        prev, payload, await _crypto.derivedKeyBase64(_keyPurpose));

      await database.insert(table, {
        ...payload,
        'prevHash': prev,
        'rowHash': rowHash,
        'hashVersion': _currentHashVersion,
      });
    } catch (e) {
      // لا يجب أن يُفشل سجل التدقيق العملية الأصلية
    }
  }

  Future<List<Map<String, dynamic>>> getRecent({int limit = 200}) async {
    try {
      return await database.query(table, orderBy: 'id DESC', limit: limit);
    } catch (e) {
      return [];
    }
  }

  /// يفحص كل الصفوف بالترتيب ويتأكد إن السلسلة سليمة.
  ///
  /// الصفوف القديمة (قبل إدخال السلسلة) ليس لها `rowHash` فتُتجاهل، لكن أي
  /// حذف أو تعديل داخل الصفوف المسجّلة يكسر السلسلة لأن `prevHash` لا يطابق.
  Future<bool> verifyChain() async {
    try {
      final legacyKey = await _crypto.exportKeyBase64();
      final currentKey = await _crypto.derivedKeyBase64(_keyPurpose);
      final rows = await database.query(table, orderBy: 'id ASC');
      var expectedPrev = _genesis;
      for (final row in rows) {
        final rowHash = row['rowHash'] as String?;
        if (rowHash == null || rowHash.isEmpty) continue;
        final prevHash = row['prevHash'] as String? ?? '';
        if (prevHash != expectedPrev) {
          lastChainOk = false;
          lastChainCheckedAt = DateTime.now();
          return false;
        }
        final version = (row['hashVersion'] as num?)?.toInt() ?? 1;
        final key = version >= _currentHashVersion ? currentKey : legacyKey;
        final payload = _payload(
          createdAt: row['createdAt'] as String? ?? '',
          action: row['action'] as String? ?? '',
          entityType: row['entityType'] as String?,
          entityId: row['entityId'] as String?,
          details: row['details'] as String?,
          username: row['username'] as String?,
          beforeValue: row['beforeValue'] as String?,
          afterValue: row['afterValue'] as String?,
        );
        final expected = _hmac(prevHash, payload, key);
        if (rowHash != expected) {
          lastChainOk = false;
          lastChainCheckedAt = DateTime.now();
          return false;
        }
        expectedPrev = rowHash;
      }
      lastChainOk = true;
      lastChainCheckedAt = DateTime.now();
      return true;
    } catch (_) {
      lastChainOk = false;
      lastChainCheckedAt = DateTime.now();
      return false;
    }
  }
}
