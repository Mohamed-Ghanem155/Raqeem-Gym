class TrainerPerformance {
  final int id;
  final String name;
  final String specialty;
  final int activeClientsCount;
  final int totalSessionsGiven;
  final double totalPtRevenue;
  final double commissionRate;
  final double netTrainerEarning;
  final double gymProfitFromTrainer;
  final int retentionScore; // 0 - 100%
  final String tier; // e.g. 'A+', 'A', 'B', 'C'

  const TrainerPerformance({
    required this.id,
    required this.name,
    required this.specialty,
    required this.activeClientsCount,
    required this.totalSessionsGiven,
    required this.totalPtRevenue,
    required this.commissionRate,
    required this.netTrainerEarning,
    required this.gymProfitFromTrainer,
    required this.retentionScore,
    required this.tier,
  });
}
