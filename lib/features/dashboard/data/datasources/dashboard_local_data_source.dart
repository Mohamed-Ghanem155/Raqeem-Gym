import 'package:sqflite/sqflite.dart';
import '../../../../core/error/exceptions.dart' as core;
import '../models/dashboard_stats_model.dart';
import 'package:intl/intl.dart';

abstract class DashboardLocalDataSource {
  Future<DashboardStatsModel> getDashboardStats();
}

class DashboardLocalDataSourceImpl implements DashboardLocalDataSource {
  final Database database;

  DashboardLocalDataSourceImpl({required this.database});

  @override
  Future<DashboardStatsModel> getDashboardStats() async {
    try {
      final now = DateTime.now();
      final todayStr = DateFormat('yyyy-MM-dd').format(now);
      final firstDayOfMonthStr = DateFormat('yyyy-MM-01').format(now);
      final nextWeekStr = DateFormat(
        'yyyy-MM-dd',
      ).format(now.add(const Duration(days: 7)));

      // 1. New Members This Month (excluding day-pass visitors)
      final membersCountRes = await database.rawQuery(
        "SELECT COUNT(*) as count FROM members WHERE startDate >= ? AND (subscriptionType IS NULL OR subscriptionType != 'دخول يومي')",
        [firstDayOfMonthStr],
      );
      final newMembersThisMonth = Sqflite.firstIntValue(membersCountRes) ?? 0;

      // 2. اشتراكات تحتاج متابعة: نفس تعريف تبويب المتابعات بالضبط —
      // نشط ينتهي خلال 7 أيام + منتهٍ فعليًا، وزوار التذكرة اليومية خارج العدّ.
      final followUpRes = await database.rawQuery(
        "SELECT COUNT(*) as count FROM members "
        "WHERE (subscriptionType IS NULL OR subscriptionType != 'دخول يومي') "
        "AND ((status = 'نشط' AND endDate >= ? AND endDate <= ?) "
        "OR endDate < ? OR status = 'منتهي')",
        [todayStr, nextWeekStr, todayStr],
      );
      final subscriptionsToFollowUp = Sqflite.firstIntValue(followUpRes) ?? 0;

      // 3. Today's Revenue (sum of all 'إيراد' payments today)
      final revenueRes = await database.rawQuery(
        "SELECT SUM(amount) as total FROM payments WHERE (date = ? OR date LIKE ?) AND type = 'إيراد'",
        [todayStr, '$todayStr%'],
      );
      final todaysRevenue =
          (revenueRes.first['total'] as num?)?.toDouble() ?? 0.0;

      // 4. Today's Attendance
      final attendanceRes = await database.rawQuery(
        "SELECT COUNT(*) as count FROM attendance WHERE date = ?",
        [todayStr],
      );
      final todaysAttendance = Sqflite.firstIntValue(attendanceRes) ?? 0;

      // 5. Attendance Percentage (Today's Attendance / Total Active Members)
      // مع استبعاد زوّار الدخول اليومي من المقام (غير مشتركين فعليين)
      final activeMembersRes = await database.rawQuery(
        "SELECT COUNT(*) as count FROM members WHERE status = 'نشط' AND (subscriptionType IS NULL OR subscriptionType != 'دخول يومي')",
      );
      final activeMembersCount =
          Sqflite.firstIntValue(activeMembersRes) ??
          1; // avoid division by zero

      final attendancePercentage = activeMembersCount > 0
          ? ((todaysAttendance / activeMembersCount) * 100).round()
          : 0;

      return DashboardStatsModel(
        newMembersThisMonth: newMembersThisMonth,
        subscriptionsToFollowUp: subscriptionsToFollowUp,
        todaysRevenue: todaysRevenue,
        todaysAttendance: todaysAttendance,
        attendancePercentage: attendancePercentage.toDouble(),
      );
    } catch (e) {
      throw core.DatabaseException();
    }
  }
}
