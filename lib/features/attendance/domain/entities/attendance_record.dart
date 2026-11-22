import 'package:equatable/equatable.dart';

class AttendanceRecord extends Equatable {
  final int? id;
  final int memberId;
  final String memberName;
  final String? memberCode;
  final String? memberPhone;
  final String? memberStatus;
  final String date;
  final String time;

  const AttendanceRecord({
    this.id,
    required this.memberId,
    required this.memberName,
    this.memberCode,
    this.memberPhone,
    this.memberStatus,
    required this.date,
    required this.time,
  });

  @override
  List<Object?> get props => [
        id,
        memberId,
        memberName,
        memberCode,
        memberPhone,
        memberStatus,
        date,
        time,
      ];
}
