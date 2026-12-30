import 'package:equatable/equatable.dart';

class PtSubscription extends Equatable {
  final int? id;
  final int memberId;
  final String memberName;
  final String? memberPhone;
  final String? memberCode;
  final int trainerId;
  final String trainerName;
  final String packageType;
  final int totalSessions;
  final int completedSessions;
  final double price;
  final String startDate;
  final String endDate;
  final String status;
  final String? notes;
  // طريقة دفع الباقة (للتسجيل في الخزينة بس)
  final String paymentMethod;

  const PtSubscription({
    this.id,
    required this.memberId,
    required this.memberName,
    this.memberPhone,
    this.memberCode,
    required this.trainerId,
    required this.trainerName,
    required this.packageType,
    required this.totalSessions,
    this.completedSessions = 0,
    required this.price,
    required this.startDate,
    required this.endDate,
    this.status = 'نشط',
    this.notes,
    this.paymentMethod = 'نقدي',
  });

  int get remainingSessions => (totalSessions - completedSessions) > 0 ? (totalSessions - completedSessions) : 0;
  bool get isCompleted => completedSessions >= totalSessions;

  @override
  List<Object?> get props => [
        id,
        memberId,
        memberName,
        memberPhone,
        memberCode,
        trainerId,
        trainerName,
        packageType,
        totalSessions,
        completedSessions,
        price,
        startDate,
        endDate,
        status,
        notes,
        paymentMethod,
      ];
}
