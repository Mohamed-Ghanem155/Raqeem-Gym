class BusinessInsight {
  final String title;
  final String description;
  final String type; // 'opportunity' | 'warning' | 'success' | 'strategic'
  final String badge;
  final String impact;
  final String? actionLabel;
  final int? targetNavigationIndex;

  const BusinessInsight({
    required this.title,
    required this.description,
    required this.type,
    required this.badge,
    required this.impact,
    this.actionLabel,
    this.targetNavigationIndex,
  });
}
