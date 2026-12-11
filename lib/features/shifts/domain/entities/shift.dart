class Shift {
  final int? id;
  final int? cashierId;
  final String cashierName;
  final String? cashierPhone;
  final String openedAt;
  final String? closedAt;
  final double openingCash;
  final double? closingCashCounted;
  final double? expectedCash;
  final double? difference;
  final double totalCard;
  final double totalWallet;
  final double totalRevenue;
  final double totalExpenses;
  final String? notes;
  final String status; // 'open' or 'closed'
  final int? branchId; // null = single-branch / unscoped

  Shift({
    this.id,
    this.cashierId,
    required this.cashierName,
    this.cashierPhone,
    required this.openedAt,
    this.closedAt,
    this.openingCash = 0.0,
    this.closingCashCounted,
    this.expectedCash,
    this.difference,
    this.totalCard = 0.0,
    this.totalWallet = 0.0,
    this.totalRevenue = 0.0,
    this.totalExpenses = 0.0,
    this.notes,
    this.status = 'open',
    this.branchId,
  });

  bool get isOpen => status == 'open';
  bool get hasDeficit => (difference ?? 0) < -0.01;
  bool get hasSurplus => (difference ?? 0) > 0.01;
  bool get isBalanced => !hasDeficit && !hasSurplus;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'cashierId': cashierId,
      'cashierName': cashierName,
      'cashierPhone': cashierPhone,
      'openedAt': openedAt,
      'closedAt': closedAt,
      'openingCash': openingCash,
      'closingCashCounted': closingCashCounted,
      'expectedCash': expectedCash,
      'difference': difference,
      'totalCard': totalCard,
      'totalWallet': totalWallet,
      'totalRevenue': totalRevenue,
      'totalExpenses': totalExpenses,
      'notes': notes,
      'status': status,
      'branchId': branchId,
    };
  }

  factory Shift.fromMap(Map<String, dynamic> map) {
    return Shift(
      id: map['id'] as int?,
      cashierId: map['cashierId'] as int?,
      cashierName: map['cashierName'] as String? ?? 'كاشير عام',
      cashierPhone: map['cashierPhone'] as String?,
      openedAt: map['openedAt'] as String? ?? DateTime.now().toIso8601String(),
      closedAt: map['closedAt'] as String?,
      openingCash: (map['openingCash'] as num?)?.toDouble() ?? 0.0,
      closingCashCounted: (map['closingCashCounted'] as num?)?.toDouble(),
      expectedCash: (map['expectedCash'] as num?)?.toDouble(),
      difference: (map['difference'] as num?)?.toDouble(),
      totalCard: (map['totalCard'] as num?)?.toDouble() ?? 0.0,
      totalWallet: (map['totalWallet'] as num?)?.toDouble() ?? 0.0,
      totalRevenue: (map['totalRevenue'] as num?)?.toDouble() ?? 0.0,
      totalExpenses: (map['totalExpenses'] as num?)?.toDouble() ?? 0.0,
      notes: map['notes'] as String?,
      status: map['status'] as String? ?? 'open',
      branchId: map['branchId'] as int?,
    );
  }
}
