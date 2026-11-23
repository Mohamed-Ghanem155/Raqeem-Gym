import 'package:equatable/equatable.dart';

class TrainerPayout extends Equatable {
  final int? id;
  final int trainerId;
  final String? trainerName;
  final double amount;
  final int sessionsCount;
  final String date;
  final String time;
  final String? notes;
  final String paymentMethod;
  final String status;

  const TrainerPayout({
    this.id,
    required this.trainerId,
    this.trainerName,
    required this.amount,
    this.sessionsCount = 0,
    required this.date,
    required this.time,
    this.notes,
    this.paymentMethod = 'نقدي',
    this.status = 'تم الدفع',
  });

  @override
  List<Object?> get props => [
        id,
        trainerId,
        trainerName,
        amount,
        sessionsCount,
        date,
        time,
        notes,
        paymentMethod,
        status,
      ];
}
