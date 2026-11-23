import '../../domain/entities/pt_package.dart';

class PtPackageModel extends PtPackage {
  const PtPackageModel({
    super.id,
    required super.name,
    required super.sessionsCount,
    required super.price,
    super.validityDays = 30,
    super.trainerCommission = 0.0,
    super.isSingleSession = false,
    super.notes,
    super.status = 'نشط',
  });

  factory PtPackageModel.fromJson(Map<String, dynamic> json) {
    return PtPackageModel(
      id: json['id'] as int?,
      name: json['name'] as String,
      sessionsCount: (json['sessionsCount'] as num).toInt(),
      price: (json['price'] as num).toDouble(),
      validityDays: (json['validityDays'] as num?)?.toInt() ?? 30,
      trainerCommission: (json['trainerCommission'] as num?)?.toDouble() ?? 0.0,
      isSingleSession: (json['isSingleSession'] as num?)?.toInt() == 1,
      notes: json['notes'] as String?,
      status: (json['status'] as String?) ?? 'نشط',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'sessionsCount': sessionsCount,
      'price': price,
      'validityDays': validityDays,
      'trainerCommission': trainerCommission,
      'isSingleSession': isSingleSession ? 1 : 0,
      'notes': notes,
      'status': status,
    };
  }

  factory PtPackageModel.fromEntity(PtPackage entity) {
    return PtPackageModel(
      id: entity.id,
      name: entity.name,
      sessionsCount: entity.sessionsCount,
      price: entity.price,
      validityDays: entity.validityDays,
      trainerCommission: entity.trainerCommission,
      isSingleSession: entity.isSingleSession,
      notes: entity.notes,
      status: entity.status,
    );
  }
}
