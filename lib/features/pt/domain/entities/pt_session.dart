import 'package:equatable/equatable.dart';

class PtSession extends Equatable {
  final int? id;
  final int ptSubscriptionId;
  final int memberId;
  final String memberName;
  final int trainerId;
  final String trainerName;
  final String date;
  final String time;
  final String? notes;

  const PtSession({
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

  @override
  List<Object?> get props => [
        id,
        ptSubscriptionId,
        memberId,
        memberName,
        trainerId,
        trainerName,
        date,
        time,
        notes,
      ];
}
