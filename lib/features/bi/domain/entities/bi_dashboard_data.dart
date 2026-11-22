import 'bi_metrics.dart';
import 'churn_risk_member.dart';
import 'trainer_performance.dart';
import 'business_insight.dart';

class BiDashboardData {
  final BiMetrics metrics;
  final List<ChurnRiskMember> churnRiskMembers;
  final List<TrainerPerformance> trainerPerformances;
  final List<BusinessInsight> insights;

  const BiDashboardData({
    required this.metrics,
    required this.churnRiskMembers,
    required this.trainerPerformances,
    required this.insights,
  });
}
