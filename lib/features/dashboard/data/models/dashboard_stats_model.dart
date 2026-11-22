import '../../domain/entities/dashboard_stats.dart';

class DashboardStatsModel {
  final int newMembersThisMonth;
  final int subscriptionsToFollowUp;
  final double todaysRevenue;
  final int todaysAttendance;
  final double attendancePercentage;

  const DashboardStatsModel({
    required this.newMembersThisMonth,
    required this.subscriptionsToFollowUp,
    required this.todaysRevenue,
    required this.todaysAttendance,
    required this.attendancePercentage,
  });

  DashboardStats toEntity() {
    return DashboardStats(
      newMembersThisMonth: newMembersThisMonth,
      subscriptionsToFollowUp: subscriptionsToFollowUp,
      todaysRevenue: todaysRevenue,
      todaysAttendance: todaysAttendance,
      attendancePercentage: attendancePercentage,
    );
  }
}
