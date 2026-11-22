import 'package:sqflite/sqflite.dart';

/// سجل تدقيق بسيط للعمليات الحساسة داخل التطبيق (حذف/تعديل/استعادة/ترخيص).
class AuditLogService {
  final Database database;

  AuditLogService({required this.database});

  static const String table = 'audit_log';

  Future<void> log({
    required String action,
    String? entityType,
    String? entityId,
    String? details,
    String? username,
  }) async {
    try {
      await database.insert(table, {
        'createdAt': DateTime.now().toIso8601String(),
        'username': username,
        'action': action,
        'entityType': entityType,
        'entityId': entityId,
        'details': details,
      });
    } catch (e) {
      // لا يجب أن يُفشل سجل التديق العملية الأصلية
    }
  }

  Future<List<Map<String, dynamic>>> getRecent({int limit = 200}) async {
    try {
      return await database.query(table, orderBy: 'id DESC', limit: limit);
    } catch (e) {
      return [];
    }
  }
}
