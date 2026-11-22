import 'package:equatable/equatable.dart';

class ReportSummary extends Equatable {
  final double totalIncome;
  final double totalExpenses;
  final double netProfit;
  final int totalActiveMembers;
  final int totalExpiredMembers;
  final List<Map<String, dynamic>> dailyFinancials;
  final Map<String, int> peakDays;
  final Map<String, int> timeSlots;
  final Map<String, int> subscriptionDistribution;

  const ReportSummary({
    required this.totalIncome,
    required this.totalExpenses,
    required this.netProfit,
    required this.totalActiveMembers,
    required this.totalExpiredMembers,
    this.dailyFinancials = const [],
    this.peakDays = const {},
    this.timeSlots = const {},
    this.subscriptionDistribution = const {},
  });

  @override
  List<Object?> get props => [
        totalIncome,
        totalExpenses,
        netProfit,
        totalActiveMembers,
        totalExpiredMembers,
        dailyFinancials,
        peakDays,
        timeSlots,
        subscriptionDistribution,
      ];
}
