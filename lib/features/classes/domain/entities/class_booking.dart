class ClassBooking {
  final int? id;
  final int classId;
  final int? memberId;
  final String memberName;
  final String? memberPhone;
  final String bookingDate;
  final String status; // 'confirmed', 'attended', 'cancelled'

  ClassBooking({
    this.id,
    required this.classId,
    this.memberId,
    required this.memberName,
    this.memberPhone,
    required this.bookingDate,
    this.status = 'confirmed',
  });

  bool get isAttended => status == 'attended';
  bool get isCancelled => status == 'cancelled';
  bool get isConfirmed => status == 'confirmed';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'classId': classId,
      'memberId': memberId,
      'memberName': memberName,
      'memberPhone': memberPhone,
      'bookingDate': bookingDate,
      'status': status,
    };
  }

  factory ClassBooking.fromMap(Map<String, dynamic> map) {
    return ClassBooking(
      id: map['id'] as int?,
      classId: (map['classId'] as num?)?.toInt() ?? 0,
      memberId: map['memberId'] as int?,
      memberName: map['memberName'] as String? ?? 'مشترك',
      memberPhone: map['memberPhone'] as String?,
      bookingDate: map['bookingDate'] as String? ?? '',
      status: map['status'] as String? ?? 'confirmed',
    );
  }
}
