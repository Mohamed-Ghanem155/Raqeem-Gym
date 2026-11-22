class Locker {
  final int? id;
  final String lockerNumber;
  final String section;
  final String status; // 'available', 'rented', 'maintenance'
  final int? currentMemberId;
  final String? currentMemberName;
  final String? currentMemberPhone;
  final String? rentalStartDate;
  final String? rentalEndDate;
  final double rentalFee;
  final double depositFee;
  final String? notes;

  Locker({
    this.id,
    required this.lockerNumber,
    this.section = 'A',
    this.status = 'available',
    this.currentMemberId,
    this.currentMemberName,
    this.currentMemberPhone,
    this.rentalStartDate,
    this.rentalEndDate,
    this.rentalFee = 0.0,
    this.depositFee = 0.0,
    this.notes,
  });

  bool get isAvailable => status == 'available';
  bool get isRented => status == 'rented';
  bool get isMaintenance => status == 'maintenance';

  bool get isExpired {
    if (!isRented || rentalEndDate == null) return false;
    try {
      final end = DateTime.parse(rentalEndDate!);
      return end.isBefore(DateTime.now());
    } catch (_) {
      return false;
    }
  }

  int get daysRemaining {
    if (!isRented || rentalEndDate == null) return 0;
    try {
      final end = DateTime.parse(rentalEndDate!);
      final diff = end.difference(DateTime.now()).inDays;
      return diff > 0 ? diff : 0;
    } catch (_) {
      return 0;
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'lockerNumber': lockerNumber,
      'section': section,
      'status': status,
      'currentMemberId': currentMemberId,
      'currentMemberName': currentMemberName,
      'currentMemberPhone': currentMemberPhone,
      'rentalStartDate': rentalStartDate,
      'rentalEndDate': rentalEndDate,
      'rentalFee': rentalFee,
      'depositFee': depositFee,
      'notes': notes,
    };
  }

  factory Locker.fromMap(Map<String, dynamic> map) {
    return Locker(
      id: map['id'] as int?,
      lockerNumber: map['lockerNumber'] as String? ?? '',
      section: map['section'] as String? ?? 'A',
      status: map['status'] as String? ?? 'available',
      currentMemberId: map['currentMemberId'] as int?,
      currentMemberName: map['currentMemberName'] as String?,
      currentMemberPhone: map['currentMemberPhone'] as String?,
      rentalStartDate: map['rentalStartDate'] as String?,
      rentalEndDate: map['rentalEndDate'] as String?,
      rentalFee: (map['rentalFee'] as num?)?.toDouble() ?? 0.0,
      depositFee: (map['depositFee'] as num?)?.toDouble() ?? 0.0,
      notes: map['notes'] as String?,
    );
  }
}
