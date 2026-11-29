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
  }) =>
      {
        'createdAt': createdAt,
        'username': username,
        'action': action,
        'entityType': entityType,
        'entityId': entityId,
        'details': details,
      };

  Future<void> log({
    required String action,
    String? entityType,
    String? entityId,
    String? details,
    String? username,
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
      );
      final rowHash = _hmac(prev, payload, await _crypto.exportKeyBase64());

      await database.insert(table, {
        ...payload,
        'prevHash': prev,
        'rowHash': rowHash,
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
  Future<bool> verifyChain() async {
    try {
      final key = await _crypto.exportKeyBase64();
      final rows = await database.query(table, orderBy: 'id ASC');
      var prev = _genesis;
      for (final row in rows) {
        final payload = _payload(
          createdAt: row['createdAt'] as String? ?? '',
          action: row['action'] as String? ?? '',
          entityType: row['entityType'] as String?,
          entityId: row['entityId'] as String?,
          details: row['details'] as String?,
          username: row['username'] as String?,
        );
        final expected = _hmac(prev, payload, key);
        if (row['rowHash'] != expected) return false;
        prev = expected;
      }
      return true;
    } catch (_) {
      return false;
    }
  }
}
