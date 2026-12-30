import 'package:sqflite/sqflite.dart';
import 'package:gym/injection_container.dart';
import '../models/app_user.dart';
import 'auth_service.dart';

/// إنفاذ الصلاحيات على مستوى الخدمة والتنقل — ليس مجرد إخفاء أزرار في الواجهة.
class PermissionService {
  final Database database;

  PermissionService({required this.database});

  /// الصلاحيات الافتراضية عند عدم وجود تخصيص صريح في role_permissions.
  static const Map<String, Set<String>> defaults = {
    // المدير يملك كل الصلاحيات افتراضياً حتى لا يُقفل خارج أي قسم.
    'admin': {
      'members', 'payments', 'pos', 'reports', 'settings', 'erp', 'branches',
      'pt', 'classes', 'lockers', 'crm',
    },
    // الاستقبال: الحصص واللوكرز شغل يومي، من غير PT ولا CRM.
    'receptionist': {'members', 'payments', 'pos', 'classes', 'lockers'},
    'trainer': {'members', 'pt'},
  };

  String? _currentRoleName() {
    if (!sl.isRegistered<AuthService>()) return null;
    final user = sl<AuthService>().currentUser;
    if (user == null) return null;
    return switch (user.role) {
      UserRole.admin => 'admin',
      UserRole.receptionist => 'receptionist',
      UserRole.trainer => 'trainer',
    };
  }

  Future<bool> has(String permission, {String? role}) async {
    final roleName = role ?? _currentRoleName();
    if (roleName == null) return false;
    try {
      final rows = await database.query(
        'role_permissions',
        columns: ['allowed'],
        where: 'role = ? AND permission = ?',
        whereArgs: [roleName, permission],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        return ((rows.first['allowed'] as num?) ?? 0) == 1;
      }
    } catch (_) {
      // الجدول قد لا يكون متاحاً في نسخة قديمة — نعود للافتراضي.
    }
    return defaults[roleName]?.contains(permission) ?? false;
  }

  /// للاستخدام في الخدمات الحساسة: يرمي استثناءً عند غياب الصلاحية.
  Future<void> require(String permission, {String? role}) async {
    if (!await has(permission, role: role)) {
      throw StateError('لا تملك صلاحية: $permission');
    }
  }
}
