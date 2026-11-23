import '../../domain/entities/trainer.dart';

class TrainerModel {
  final int? id;
  final String name;
  final String? phone;
  final String? specialty;
  final double commissionRate;
  final String? notes;
  final String status;
  final String? workingDays;
  final String? shiftStart;
  final String? shiftEnd;

  const TrainerModel({
    this.id,
    required this.name,
    this.phone,
    this.specialty,
    this.commissionRate = 0.0,
    this.notes,
    this.status = 'نشط',
    this.workingDays,
    this.shiftStart,
    this.shiftEnd,
  });

  factory TrainerModel.fromJson(Map<String, dynamic> json) {
    return TrainerModel(
      id: json['id'] as int?,
      name: json['name'] as String,
      phone: json['phone'] as String?,
      specialty: json['specialty'] as String?,
      commissionRate: (json['commissionRate'] as num?)?.toDouble() ?? 0.0,
      notes: json['notes'] as String?,
      status: (json['status'] as String?) ?? 'نشط',
      workingDays: json['workingDays'] as String?,
      shiftStart: json['shiftStart'] as String?,
      shiftEnd: json['shiftEnd'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'phone': phone,
      'specialty': specialty,
      'commissionRate': commissionRate,
      'notes': notes,
      'status': status,
      'workingDays': workingDays,
      'shiftStart': shiftStart,
      'shiftEnd': shiftEnd,
    };
  }

  Trainer toEntity() {
    return Trainer(
      id: id,
      name: name,
      phone: phone,
      specialty: specialty,
      commissionRate: commissionRate,
      notes: notes,
      status: status,
      workingDays: workingDays,
      shiftStart: shiftStart,
      shiftEnd: shiftEnd,
    );
  }

  factory TrainerModel.fromEntity(Trainer entity) {
    return TrainerModel(
      id: entity.id,
      name: entity.name,
      phone: entity.phone,
      specialty: entity.specialty,
      commissionRate: entity.commissionRate,
      notes: entity.notes,
      status: entity.status,
      workingDays: entity.workingDays,
      shiftStart: entity.shiftStart,
      shiftEnd: entity.shiftEnd,
    );
  }
}
