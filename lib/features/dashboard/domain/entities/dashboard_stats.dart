import 'package:equatable/equatable.dart';

class DashboardStats extends Equatable {
  final int newMembersThisMonth;
  final int subscriptionsToFollowUp;
  final double todaysRevenue;
  final int todaysAttendance;
  final double attendancePercentage;

  const DashboardStats({
    required this.newMembersThisMonth,
    required this.subscriptionsToFollowUp,
    required this.todaysRevenue,
    required this.todaysAttendance,
    required this.attendancePercentage,
  });

  @override
  List<Object?> get props => [
        newMembersThisMonth,
        subscriptionsToFollowUp,
        todaysRevenue,
        todaysAttendance,
        attendancePercentage,
      ];
}
