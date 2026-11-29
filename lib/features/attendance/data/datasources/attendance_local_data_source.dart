import 'package:sqflite/sqflite.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/error/exceptions.dart' as core;
import '../../../../core/services/branch_scope_service.dart';
import '../models/attendance_model.dart';
import 'package:intl/intl.dart';

abstract class AttendanceLocalDataSource {
  Future<List<AttendanceModel>> getTodayAttendance();
  Future<String> registerAttendance(String identifier,
      {bool force = false, bool allowInactive = false});
  Future<void> deleteAttendance(int id);
}

class AttendanceLocalDataSourceImpl implements AttendanceLocalDataSource {
  final Database database;

  AttendanceLocalDataSourceImpl({required this.database});

  @override
  Future<List<AttendanceModel>> getTodayAttendance() async {
    try {
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final branchId =
          await BranchScopeService(database: database).activeBranchId();
      // Join attendance with members to get member name and details
      final List<Map<String, dynamic>> maps = await database.rawQuery('''
        SELECT 
          a.id, 
          a.memberId, 
          a.date, 
          a.time, 
          m.name as memberName,
          m.code as memberCode,
          m.phone as memberPhone,
          m.status as memberStatus
        FROM attendance a
        INNER JOIN members m ON a.memberId = m.id
        WHERE a.date = ?
          AND (? IS NULL OR COALESCE(a.branchId, m.branchId) = ?)
        ORDER BY a.id DESC
      ''', [today, branchId, branchId]);

      return maps.map((map) => AttendanceModel.fromJson(map)).toList();
    } catch (e) {
      throw core.DatabaseException();
    }
  }

  @override
  Future<String> registerAttendance(String identifier,
      {bool force = false, bool allowInactive = false}) async {
    try {
      final clean = identifier.trim();
      if (clean.isEmpty) {
        throw core.DatabaseException('يرجى إدخال كود أو هاتف أو رقم العضو');
      }

      final numericId = int.tryParse(clean);
      List<Map<String, dynamic>> memberCheck = await database.query(
        'members',
        where: 'code = ?',
        whereArgs: [clean],
      );

      if (memberCheck.isEmpty) {
        memberCheck = await database.query(
          'members',
          where: 'phone = ?',
          whereArgs: [clean],
        );
      }

      if (memberCheck.isEmpty && numericId != null) {
        memberCheck = await database.query(
          'members',
          where: 'id = ?',
          whereArgs: [numericId],
        );
      }

      if (memberCheck.isEmpty) {
        throw core.DatabaseException('لم يتم العثور على عضو بهذا الكود أو رقم الهاتف');
      }

      final member = memberCheck.first;
      final memberId = member['id'] as int;
      final memberName = member['name'] as String;
      final memberStatus = member['status'] as String? ?? 'نشط';
      final endDate = member['endDate'] as String? ?? '';

      final now = DateTime.now();
      final date = DateFormat('yyyy-MM-dd').format(now);
      final time = DateFormat('hh:mm a').format(now);

      // التكرار يعتمد على نفس اليوم التقويمي (حق اشتراك العضو اليومي)،
      // وليس على الوردية؛ shiftId يُحفظ كبيان توثيقي/إحصائي فقط (Z-Report).
      int? openShiftId;
      try {
        final openRows = await database.rawQuery(
          "SELECT id FROM shifts WHERE status = 'open' ORDER BY id DESC LIMIT 1",
        );
        if (openRows.isNotEmpty) {
          openShiftId = Sqflite.firstIntValue(openRows);
        }
      } catch (e) {
        debugPrint('[Attendance] open-shift lookup skipped: $e');
      }

      // Check if the member already checked in today (same calendar day)
      final existingAttendance = await database.query(
        'attendance',
        where: 'memberId = ? AND date = ?',
        whereArgs: [memberId, date],
      );

      if (existingAttendance.isNotEmpty && !force) {
        final prevTime = existingAttendance.last['time'];
        throw core.DatabaseException(
          'العضو "$memberName" مسجل حضوره اليوم بالفعل في $prevTime',
        );
      }

      // منع فعلي قبل أي كتابة — التحذير وحده كان بيفوت تسريب الدخول.
      if (!allowInactive) {
        if (memberStatus == 'مجمد') {
          throw core.DatabaseException(
            'اشتراك "$memberName" مجمَّد — لا يمكن تسجيل حضوره. ألغِ التجميد من ملف العضو أولاً.',
          );
        }
        if (memberStatus == 'منتهي' ||
            (endDate.isNotEmpty && endDate.compareTo(date) < 0)) {
          throw core.DatabaseException(
            'اشتراك "$memberName" منتهي ($endDate) — جدّده قبل تسجيل الحضور.',
          );
        }
      }

      final branchId =
          await BranchScopeService(database: database).activeBranchId();
      await database.insert('attendance', {
        'memberId': memberId,
        'date': date,
        'time': time,
        if (openShiftId != null) 'shiftId': openShiftId,
        if (branchId != null) 'branchId': branchId,
      });

      if (memberStatus == 'مجمد') {
        // تسجيل الحضور لعضو مجمَّد لا يلغي التجميد (قرار إداري) — يُبلَّغ المستخدم فقط
        return '❄️ تم تسجيل حضور "$memberName" مع ملاحظة: الاشتراك مجمَّد. '
            'ألغِ التجميد من ملف العضو إذا أردت تفعيل العضوية.';
      }

      if (memberStatus == 'منتهي' || (endDate.isNotEmpty && endDate.compareTo(date) < 0)) {
        return '⚠️ تم تسجيل الحضور ولكن اشتراك "$memberName" منتهي ($endDate) ويحتاج للتجديد!';
      }

      // تنبيه «أوشك على الانتهاء»: نشط وباقي 1–3 أيام
      if (endDate.isNotEmpty) {
        final end = DateTime.tryParse(endDate);
        final today = DateTime.tryParse(date);
        if (end != null && today != null) {
          final daysLeft = end.difference(today).inDays;
          if (daysLeft >= 0 && daysLeft <= 3) {
            return '💡 اشتراك "$memberName" سينتهي خلال $daysLeft ${daysLeft == 1 ? 'يوم' : 'أيام'} ($endDate) — بادر بالتجديد!';
          }
        }
      }

      return 'تم تسجيل حضور "$memberName" بنجاح';
    } catch (e) {
      if (e is core.DatabaseException) rethrow;
      throw core.DatabaseException();
    }
  }

  @override
  Future<void> deleteAttendance(int id) async {
    try {
      await database.delete('attendance', where: 'id = ?', whereArgs: [id]);
    } catch (e) {
      throw core.DatabaseException();
    }
  }
}
