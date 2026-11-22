class BiMetrics {
  final double mrr; // Monthly Recurring Revenue
  final double mrrGrowthRate; // Month-over-month growth %
  final double arpu; // Average Revenue Per User
  final double ltv; // Customer Lifetime Value
  final double churnRate; // % of members who did not renew
  final double retentionRate; // 100% - churnRate
  final double revenueForecastNextMonth; // Predicted next month income
  final int activePayingMembers;
  final String topPerformingPackage;
  final double dayPassConversionRate; // % of day pass visitors who became members
  final int totalDayPassVisitors;
  final int convertedDayPassCount;

  const BiMetrics({
    required this.mrr,
    required this.mrrGrowthRate,
    required this.arpu,
    required this.ltv,
    required this.churnRate,
    required this.retentionRate,
    required this.revenueForecastNextMonth,
    required this.activePayingMembers,
    required this.topPerformingPackage,
    required this.dayPassConversionRate,
    required this.totalDayPassVisitors,
    required this.convertedDayPassCount,
  });
}
