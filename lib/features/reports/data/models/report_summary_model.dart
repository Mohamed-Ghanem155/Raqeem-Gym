import '../../domain/entities/report_summary.dart';

class ReportSummaryModel {
  final double totalIncome;
  final double totalExpenses;
  final double netProfit;
  final int totalActiveMembers;
  final int totalExpiredMembers;
  final List<Map<String, dynamic>> dailyFinancials;
  final Map<String, int> peakDays;
  final Map<String, int> timeSlots;
  final Map<String, int> subscriptionDistribution;

  const ReportSummaryModel({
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

  ReportSummary toEntity() {
    return ReportSummary(
      totalIncome: totalIncome,
      totalExpenses: totalExpenses,
      netProfit: netProfit,
      totalActiveMembers: totalActiveMembers,
      totalExpiredMembers: totalExpiredMembers,
      dailyFinancials: dailyFinancials,
      peakDays: peakDays,
      timeSlots: timeSlots,
      subscriptionDistribution: subscriptionDistribution,
    );
  }
}
