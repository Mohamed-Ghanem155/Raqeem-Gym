import 'package:equatable/equatable.dart';

class Subscription extends Equatable {
  final int? id;
  final int memberId;
  final String memberName;
  final String? memberCode;
  final String type;
  final String startDate;
  final String endDate;
  final double price;
  final String status;

  const Subscription({
    this.id,
    required this.memberId,
    required this.memberName,
    this.memberCode,
    required this.type,
    required this.startDate,
    required this.endDate,
    required this.price,
    required this.status,
  });

  int get remainingDays {
    try {
      final end = DateTime.parse(endDate);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      return end.difference(today).inDays;
    } catch (_) {
      return 0;
    }
  }

  @override
  List<Object?> get props => [
        id,
        memberId,
        memberName,
        memberCode,
        type,
        startDate,
        endDate,
        price,
        status,
      ];
}
