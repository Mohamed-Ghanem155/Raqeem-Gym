import 'package:sqflite/sqflite.dart';
import '../../../../core/error/exceptions.dart' as core;
import '../models/report_summary_model.dart';

abstract class ReportsLocalDataSource {
  Future<ReportSummaryModel> getReportsSummary(String startDate, String endDate);
}

class ReportsLocalDataSourceImpl implements ReportsLocalDataSource {
  final Database database;

  ReportsLocalDataSourceImpl({required this.database});

  @override
  Future<ReportSummaryModel> getReportsSummary(String startDate, String endDate) async {
    try {
      // 1. Income (إيراد)
      final incomeRes = await database.rawQuery(
        "SELECT SUM(amount) as total FROM payments WHERE type = 'إيراد' AND date >= ? AND (date <= ? OR date LIKE ?)",
        [startDate, endDate, '$endDate%']
      );
      final totalIncome = (incomeRes.first['total'] as num?)?.toDouble() ?? 0.0;

      // 2. Expenses (مصروف)
      final expensesRes = await database.rawQuery(
        "SELECT SUM(amount) as total FROM payments WHERE type = 'مصروف' AND date >= ? AND (date <= ? OR date LIKE ?)",
        [startDate, endDate, '$endDate%']
      );
      final totalExpenses = (expensesRes.first['total'] as num?)?.toDouble() ?? 0.0;

      // 3. Active Members
      final activeMembersRes = await database.rawQuery(
        "SELECT COUNT(*) as count FROM members WHERE status = 'نشط' AND (subscriptionType IS NULL OR subscriptionType != 'دخول يومي')"
      );
      final totalActiveMembers = Sqflite.firstIntValue(activeMembersRes) ?? 0;

      // 4. Expired Members
      final expiredMembersRes = await database.rawQuery(
        "SELECT COUNT(*) as count FROM members WHERE status = 'منتهي' AND (subscriptionType IS NULL OR subscriptionType != 'دخول يومي')"
      );
      final totalExpiredMembers = Sqflite.firstIntValue(expiredMembersRes) ?? 0;

      // 5. Daily Financials (for chart)
      final dailyRes = await database.rawQuery('''
        SELECT 
          date,
          SUM(CASE WHEN type = 'إيراد' THEN amount ELSE 0 END) as income,
          SUM(CASE WHEN type = 'مصروف' THEN amount ELSE 0 END) as expense
        FROM payments
        WHERE date >= ? AND (date <= ? OR date LIKE ?)
        GROUP BY date
        ORDER BY date ASC
      ''', [startDate, endDate, '$endDate%']);

      final List<Map<String, dynamic>> dailyFinancials = dailyRes.map((r) => {
        'date': r['date'] as String,
        'income': (r['income'] as num?)?.toDouble() ?? 0.0,
        'expense': (r['expense'] as num?)?.toDouble() ?? 0.0,
      }).toList();

      // 6. Attendance Peak Days & Peak Hours
      final attendanceRes = await database.rawQuery('''
        SELECT date, time FROM attendance
        WHERE date >= ? AND (date <= ? OR date LIKE ?)
      ''', [startDate, endDate, '$endDate%']);

      final Map<String, int> peakDays = {
        'السبت': 0,
        'الأحد': 0,
        'الإثنين': 0,
        'الثلاثاء': 0,
        'الأربعاء': 0,
        'الخميس': 0,
        'الجمعة': 0,
      };

      final Map<String, int> timeSlots = {
        'الصباح (06:00 ص - 12:00 م)': 0,
        'بعد الظهر (12:00 م - 05:00 م)': 0,
        'المساء / الذروة (05:00 م - 10:00 م)': 0,
        'الليل (10:00 م - 02:00 ص)': 0,
      };

      for (final row in attendanceRes) {
        final dateStr = row['date'] as String? ?? '';
        final timeStr = row['time'] as String? ?? '';

        try {
          final dt = DateTime.parse(dateStr);
          final dayName = _getDayName(dt.weekday);
          if (peakDays.containsKey(dayName)) {
            peakDays[dayName] = (peakDays[dayName] ?? 0) + 1;
          }
        } catch (_) {}

        final slot = _getTimeSlot(timeStr);
        timeSlots[slot] = (timeSlots[slot] ?? 0) + 1;
      }

      // 7. Subscription Distribution
      final subRes = await database.rawQuery('''
        SELECT subscriptionType, COUNT(*) as count
        FROM members
        GROUP BY subscriptionType
      ''');

      final Map<String, int> subscriptionDistribution = {};
      for (final row in subRes) {
        final type = (row['subscriptionType'] as String?) ?? 'غير محدد';
        final count = (row['count'] as num?)?.toInt() ?? 0;
        subscriptionDistribution[type] = count;
      }

      return ReportSummaryModel(
        totalIncome: totalIncome,
        totalExpenses: totalExpenses,
        netProfit: totalIncome - totalExpenses,
        totalActiveMembers: totalActiveMembers,
        totalExpiredMembers: totalExpiredMembers,
        dailyFinancials: dailyFinancials,
        peakDays: peakDays,
        timeSlots: timeSlots,
        subscriptionDistribution: subscriptionDistribution,
      );
    } catch (e) {
      throw core.DatabaseException();
    }
  }

  String _getDayName(int weekday) {
    switch (weekday) {
      case DateTime.monday: return 'الإثنين';
      case DateTime.tuesday: return 'الثلاثاء';
      case DateTime.wednesday: return 'الأربعاء';
      case DateTime.thursday: return 'الخميس';
      case DateTime.friday: return 'الجمعة';
      case DateTime.saturday: return 'السبت';
      case DateTime.sunday:
      default: return 'الأحد';
    }
  }

  String _getTimeSlot(String timeStr) {
    // Expected formats: '05:30 PM', '05:30 م', '10:15 AM', '10:15 ص', '17:30'
    try {
      final clean = timeStr.trim();
      final isPM = clean.toUpperCase().contains('PM') || clean.contains('م');
      final numbers = RegExp(r'\d+').allMatches(clean).map((m) => int.parse(m.group(0)!)).toList();

      if (numbers.isNotEmpty) {
        var hour = numbers[0];
        if (isPM && hour < 12) hour += 12;
        if (!isPM && hour == 12 && (clean.toUpperCase().contains('AM') || clean.contains('ص'))) hour = 0;

        if (hour >= 6 && hour < 12) {
          return 'الصباح (06:00 ص - 12:00 م)';
        } else if (hour >= 12 && hour < 17) {
          return 'بعد الظهر (12:00 م - 05:00 م)';
        } else if (hour >= 17 && hour < 22) {
          return 'المساء / الذروة (05:00 م - 10:00 م)';
        } else {
          return 'الليل (10:00 م - 02:00 ص)';
        }
      }
    } catch (_) {}
    return 'المساء / الذروة (05:00 م - 10:00 م)';
  }
}
