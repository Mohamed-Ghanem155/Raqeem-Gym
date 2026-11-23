import '../../domain/entities/trainer_payout.dart';

class TrainerPayoutModel extends TrainerPayout {
  const TrainerPayoutModel({
    super.id,
    required super.trainerId,
    super.trainerName,
    required super.amount,
    super.sessionsCount = 0,
    required super.date,
    required super.time,
    super.notes,
    super.paymentMethod = 'نقدي',
    super.status = 'تم الدفع',
  });

  factory TrainerPayoutModel.fromJson(Map<String, dynamic> json) {
    return TrainerPayoutModel(
      id: json['id'] as int?,
      trainerId: (json['trainerId'] as num).toInt(),
      trainerName: json['trainerName'] as String?,
      amount: (json['amount'] as num).toDouble(),
      sessionsCount: (json['sessionsCount'] as num?)?.toInt() ?? 0,
      date: json['date'] as String,
      time: json['time'] as String,
      notes: json['notes'] as String?,
      paymentMethod: (json['paymentMethod'] as String?) ?? 'نقدي',
      status: (json['status'] as String?) ?? 'تم الدفع',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'trainerId': trainerId,
      'amount': amount,
      'sessionsCount': sessionsCount,
      'date': date,
      'time': time,
      'notes': notes,
      'paymentMethod': paymentMethod,
      'status': status,
    };
  }

  factory TrainerPayoutModel.fromEntity(TrainerPayout entity) {
    return TrainerPayoutModel(
      id: entity.id,
      trainerId: entity.trainerId,
      trainerName: entity.trainerName,
      amount: entity.amount,
      sessionsCount: entity.sessionsCount,
      date: entity.date,
      time: entity.time,
      notes: entity.notes,
      paymentMethod: entity.paymentMethod,
      status: entity.status,
    );
  }
}
