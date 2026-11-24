import 'package:sqflite/sqflite.dart';

/// يحدد الفرع النشط الذي تعمل عليه الشاشات والتقارير.
/// يُخزّن في app_settings حتى يبعد between إقلاع وإقلاع،
/// ويعود للفرع الرئيسي إذا لم يُحدد صراحةً.
class BranchScopeService {
  static const String activeBranchKey = 'active_branch_id';

  final Database database;

  BranchScopeService({required this.database});

  Future<int?> activeBranchId() async {
    try {
      final rows = await database.query(
        'app_settings',
        columns: ['value'],
        where: 'key = ?',
        whereArgs: [activeBranchKey],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        return int.tryParse(rows.first['value']?.toString() ?? '');
      }
    } catch (_) {}
    try {
      final main = await database.query(
        'gym_branches',
        columns: ['id'],
        where: 'isMain = 1',
        limit: 1,
      );
      if (main.isNotEmpty) return (main.first['id'] as num).toInt();
    } catch (_) {}
    return null;
  }

  Future<void> setActiveBranch(int branchId) async {
    await database.insert('app_settings', {
      'key': activeBranchKey,
      'value': '$branchId',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, dynamic>>> branches() async {
    try {
      return await database.query(
        'gym_branches',
        orderBy: 'isMain DESC, id ASC',
      );
    } catch (_) {
      return [];
    }
  }
}
