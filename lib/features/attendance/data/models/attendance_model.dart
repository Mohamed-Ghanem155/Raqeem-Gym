import '../../domain/entities/attendance_record.dart';

class AttendanceModel {
  final int? id;
  final int memberId;
  final String memberName;
  final String? memberCode;
  final String? memberPhone;
  final String? memberStatus;
  final String date;
  final String time;

  const AttendanceModel({
    this.id,
    required this.memberId,
    required this.memberName,
    this.memberCode,
    this.memberPhone,
    this.memberStatus,
    required this.date,
    required this.time,
  });

  factory AttendanceModel.fromJson(Map<String, dynamic> json) {
    return AttendanceModel(
      id: json['id'] as int?,
      memberId: json['memberId'] as int,
      memberName: json['memberName'] as String? ?? '',
      memberCode: json['memberCode'] as String?,
      memberPhone: json['memberPhone'] as String?,
      memberStatus: json['memberStatus'] as String?,
      date: json['date'] as String,
      time: json['time'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'memberId': memberId,
      'memberName': memberName,
      'memberCode': memberCode,
      'memberPhone': memberPhone,
      'memberStatus': memberStatus,
      'date': date,
      'time': time,
    };
  }

  AttendanceRecord toEntity() {
    return AttendanceRecord(
      id: id,
      memberId: memberId,
      memberName: memberName,
      memberCode: memberCode,
      memberPhone: memberPhone,
      memberStatus: memberStatus,
      date: date,
      time: time,
    );
  }
}
