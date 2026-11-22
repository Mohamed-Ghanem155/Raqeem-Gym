class ChurnRiskMember {
  final int id;
  final String name;
  final String phone;
  final String code;
  final String subscriptionType;
  final String endDate;
  final int daysRemaining;
  final int attendanceCountRecent; // Attendances in last 14 days
  final int attendanceCountPrevious; // Attendances in previous 14-28 days
  final int riskScore; // 0 - 100%
  final String riskLevel; // 'خطر مرتفع' | 'خطر متوسط' | 'مستقر'
  final double potentialLostRevenue;
  final String reason;

  const ChurnRiskMember({
    required this.id,
    required this.name,
    required this.phone,
    required this.code,
    required this.subscriptionType,
    required this.endDate,
    required this.daysRemaining,
    required this.attendanceCountRecent,
    required this.attendanceCountPrevious,
    required this.riskScore,
    required this.riskLevel,
    required this.potentialLostRevenue,
    required this.reason,
  });
}
