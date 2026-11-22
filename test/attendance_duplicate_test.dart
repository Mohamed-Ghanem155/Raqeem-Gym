import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/error/exceptions.dart' as core;
import 'package:gym/core/services/shift_service.dart';
import 'package:gym/features/attendance/data/datasources/attendance_local_data_source.dart';

/// التكرار يُرفض في نفس اليوم التقويمي (مهما تغيّرت الوردية) —
/// مع السماح دائماً بـ«تأكيد دخول جديد» بيد الموظف (force)،
/// ويُحفظ shiftId مع كل دخول كبيان توثيقي/إحصائي (Z-Report).
void main() {
  late Directory tempDir;
  late Database db;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = Directory.systemTemp.createTempSync('gym_day_dup_');
    DatabaseHelper.pathOverride = '${tempDir.path}${Platform.pathSeparator}gym_database.db';
  });

  setUp(() async {
    db = await DatabaseHelper.instance.database;
    await db.delete('attendance');
    await db.delete('shifts');
    await db.delete('members');
  });

  String dstr(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  test('التكرار مرفوض في نفس اليوم حتى لو تغيّرت الوردية؛ والتأكيد يمر دائماً', () async {
    final now = DateTime.now();
    final shift1 = await ShiftService(db).openShift(cashierName: 'كاشير صباح', openingCash: 0);

    await db.insert('members', {
      'name': 'عضو اليوم',
      'subscriptionType': 'شهر',
      'startDate': dstr(now.subtract(const Duration(days: 10))),
      'endDate': dstr(now.add(const Duration(days: 300))),
      'status': 'نشط',
      'phone': '01055555555',
      'code': 'TST001',
    });

    final ds = AttendanceLocalDataSourceImpl(database: db);

    // 1) الدخول الأول: نجاح
    final first = await ds.registerAttendance('01055555555');
    expect(first, contains('نجاح'));

    // 2) نفس الوردية: رفض كدخول مكرر
    await expectLater(
      () => ds.registerAttendance('01055555555'),
      throwsA(isA<core.DatabaseException>().having((e) => e.message, 'message', contains('اليوم بالفعل'))),
    );

    // 3) وردية جديدة نفس اليوم: لا يزال مرفوضاً (التمرين مرتبط بتاريخ اليوم لا الوردية)
    await ShiftService(db).closeShift(shiftId: shift1.id!, closingCashCounted: 0, notes: '');
    final shift2 = await ShiftService(db).openShift(cashierName: 'كاشير مساء', openingCash: 0);
    await expectLater(
      () => ds.registerAttendance('01055555555'),
      throwsA(isA<core.DatabaseException>().having((e) => e.message, 'message', contains('اليوم بالفعل'))),
    );

    // 4) «تأكيد دخول جديد» (force): يعمل في أي وردية
    final forced = await ds.registerAttendance('01055555555', force: true);
    expect(forced, contains('نجاح'));

    // 5) shiftId يُحفظ في كل مرة (توثيق/إحصائيات Z-Report)
    final rows = await db.query('attendance', orderBy: 'id ASC');
    expect(rows.length, 2);
    expect(rows[0]['shiftId'], shift1.id);
    expect(rows[1]['shiftId'], shift2.id);

    // 6) العدّاد يشتغل (Z-Report): shift1 له 1 و shift2 له 1
    final svc = ShiftService(db);
    expect(await svc.countShiftAttendance(shift1.id), 1);
    expect(await svc.countShiftAttendance(shift2.id), 1);
  });
}
