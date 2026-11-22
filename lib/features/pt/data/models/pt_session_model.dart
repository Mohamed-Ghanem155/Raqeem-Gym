import '../../domain/entities/pt_session.dart';

class PtSessionModel {
  final int? id;
  final int ptSubscriptionId;
  final int memberId;
  final String memberName;
  final int trainerId;
  final String trainerName;
  final String date;
  final String time;
  final String? notes;

  const PtSessionModel({
    this.id,
    required this.ptSubscriptionId,
    required this.memberId,
    required this.memberName,
    required this.trainerId,
    required this.trainerName,
    required this.date,
    required this.time,
    this.notes,
  });

  factory PtSessionModel.fromJson(Map<String, dynamic> json) {
    return PtSessionModel(
      id: json['id'] as int?,
      ptSubscriptionId: json['ptSubscriptionId'] as int,
      memberId: json['memberId'] as int,
      memberName: json['memberName'] as String? ?? 'عضو',
      trainerId: json['trainerId'] as int,
      trainerName: json['trainerName'] as String? ?? 'مدرب',
      date: json['date'] as String,
      time: json['time'] as String,
      notes: json['notes'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'ptSubscriptionId': ptSubscriptionId,
      'memberId': memberId,
      'trainerId': trainerId,
      'date': date,
      'time': time,
      'notes': notes,
    };
  }

  PtSession toEntity() {
    return PtSession(
      id: id,
      ptSubscriptionId: ptSubscriptionId,
      memberId: memberId,
      memberName: memberName,
      trainerId: trainerId,
      trainerName: trainerName,
      date: date,
      time: time,
      notes: notes,
    );
  }
}
