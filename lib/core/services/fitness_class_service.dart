import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import '../../features/classes/domain/entities/fitness_class.dart';
import '../../features/classes/domain/entities/class_booking.dart';

class FitnessClassService {
  final Database _db;

  FitnessClassService({required Database database}) : _db = database;

  /// رسالة عربية نظيفة للمشغّل من أي خطأ — بلا «Exception:» خام.
  static String cleanError(Object e) {
    var text = e.toString();
    if (text.startsWith('Exception: ')) text = text.substring(11);
    if (text.startsWith('Bad state: ')) text = text.substring(11);
    return text;
  }

  void _validateClass({
    required String title,
    required String instructor,
    required int capacity,
    required double pricePerSession,
  }) {
    if (title.trim().isEmpty) {
      throw StateError('اكتب اسم الحصة');
    }
    if (instructor.trim().isEmpty) {
      throw StateError('اختر أو اكتب اسم المدرب');
    }
    if (capacity <= 0) {
      throw StateError('السعة لازم تكون أكبر من صفر');
    }
    if (!pricePerSession.isFinite || pricePerSession < 0) {
      throw StateError('سعر الحصة مينفعش يبقى بالسالب');
    }
  }

  Future<List<FitnessClass>> getClasses({String? dayOfWeek, String? targetDate}) async {
    try {
      final date = targetDate ?? DateTime.now().toIso8601String().substring(0, 10);
      List<String> whereClauses = [];
      List<dynamic> whereArgs = [];

      if (dayOfWeek != null && dayOfWeek.trim().isNotEmpty && dayOfWeek != 'الكل') {
        whereClauses.add('dayOfWeek = ?');
        whereArgs.add(dayOfWeek.trim());
      }

      whereClauses.add('(isActive IS NULL OR isActive = 1)');

      final whereStr = whereClauses.join(' AND ');

      final results = await _db.query(
        'fitness_classes',
        where: whereStr,
        whereArgs: whereArgs.isNotEmpty ? whereArgs : null,
        orderBy: 'startTime ASC',
      );

      List<FitnessClass> classes = [];
      for (final row in results) {
        final classId = row['id'] as int;
        // Count bookings for this class on target date
        final bookingCountRes = await _db.rawQuery(
          'SELECT COUNT(*) as cnt FROM class_bookings WHERE classId = ? AND bookingDate = ? AND status != \'cancelled\'',
          [classId, date],
        );
        final cnt = Sqflite.firstIntValue(bookingCountRes) ?? 0;
        classes.add(FitnessClass.fromMap(row, bookedCount: cnt));
      }

      return classes;
    } catch (e, stack) {
      debugPrint('Error getting classes: $e\n$stack');
      return [];
    }
  }

  Future<int> addClass({
    required String title,
    required String instructor,
    required String dayOfWeek,
    required String startTime,
    required String endTime,
    int capacity = 20,
    String room = 'صالة 1',
    String colorHex = '#FF7643',
    String? notes,
    double pricePerSession = 0.0,
  }) async {
    _validateClass(
      title: title,
      instructor: instructor,
      capacity: capacity,
      pricePerSession: pricePerSession,
    );
    return await _db.insert('fitness_classes', {
      'title': title.trim(),
      'instructor': instructor.trim(),
      'trainerName': instructor.trim(),
      'dayOfWeek': FitnessClass.resolveDayOfWeek(dayOfWeek.trim()),
      'startTime': startTime.trim(),
      'endTime': endTime.trim(),
      'capacity': capacity,
      'maxCapacity': capacity,
      'room': room.trim(),
      'colorHex': colorHex,
      'notes': notes?.trim(),
      'pricePerSession': pricePerSession,
      'isActive': 1,
    });
  }

  Future<void> updateClass({
    required int id,
    required String title,
    required String instructor,
    required String dayOfWeek,
    required String startTime,
    required String endTime,
    int capacity = 20,
    String room = 'صالة 1',
    String colorHex = '#FF7643',
    String? notes,
    double pricePerSession = 0.0,
  }) async {
    _validateClass(
      title: title,
      instructor: instructor,
      capacity: capacity,
      pricePerSession: pricePerSession,
    );
    await _db.update(
      'fitness_classes',
      {
        'title': title.trim(),
        'instructor': instructor.trim(),
        'trainerName': instructor.trim(),
        'dayOfWeek': FitnessClass.resolveDayOfWeek(dayOfWeek.trim()),
        'startTime': startTime.trim(),
        'endTime': endTime.trim(),
        'capacity': capacity,
        'maxCapacity': capacity,
        'room': room.trim(),
        'colorHex': colorHex,
        'notes': notes?.trim(),
        'pricePerSession': pricePerSession,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// حذف حصة: ممنوع لو فيها حجوزات مدفوعة لسه ما اتردتش — الفلوس ما
  /// تتمسحش صامتًا. الإلغاء من كشف الحضور بيرد المبلغ الأول، وبعدها
  /// الحذف يمشي.
  Future<void> deleteClass(int id) async {
    final bookings = await _db.query(
      'class_bookings',
      columns: ['id', 'status'],
      where: 'classId = ?',
      whereArgs: [id],
    );
    final classRows = await _db.query('fitness_classes',
        columns: ['pricePerSession'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1);
    final price = classRows.isEmpty
        ? 0.0
        : (classRows.first['pricePerSession'] as num?)?.toDouble() ?? 0.0;
    var hasPaidActive =
        price > 0 && bookings.any((b) => b['status'] != 'cancelled');
    for (final b in bookings) {
      if (b['status'] == 'cancelled') continue;
      final rows = await _db.rawQuery(
        "SELECT COUNT(*) AS cnt FROM payments WHERE type = 'إيراد' "
        "AND amount > 0 AND description LIKE ?",
        ['%(حجز #${b['id']})%'],
      );
      if ((Sqflite.firstIntValue(rows) ?? 0) > 0) {
        hasPaidActive = true;
        break;
      }
    }
    if (hasPaidActive) {
      throw StateError(
          'الحصة دي فيها حجوزات مدفوعة — الغي الحجوزات من كشف الحضور الأول عشان الفلوس تترد، وبعدين احذف الحصة');
    }
    await _db.transaction((txn) async {
      await txn.delete('class_bookings', where: 'classId = ?', whereArgs: [id]);
      await txn.delete('fitness_classes', where: 'id = ?', whereArgs: [id]);
    });
  }

  /// يحجز مقعدًا لعضو فعلي في الحصة مع التحقق من السعة ومنع التكرار،
  /// ويحصّل سعر الحصة في نفس المعاملة مربوطًا برقم الحجز عشان الإلغاء
  /// يقدر يردّه بنفس طريقة الدفع.
  Future<ClassBooking> bookClass({
    required int classId,
    required int memberId,
    required String memberName,
    String? memberPhone,
    required String bookingDate,
    String paymentMethod = 'نقدي',
  }) async {
    return await _db.transaction((txn) async {
      final classRows = await txn.query(
        'fitness_classes',
        where: 'id = ?',
        whereArgs: [classId],
        limit: 1,
      );
      if (classRows.isEmpty) {
        throw StateError('الحصة التدريبية غير موجودة');
      }
      final fitnessClass = FitnessClass.fromMap(classRows.first);

      final memberRows = await txn.query(
        'members',
        where: 'id = ?',
        whereArgs: [memberId],
        limit: 1,
      );
      if (memberRows.isEmpty) {
        throw StateError('العضو غير موجود في قاعدة البيانات');
      }

      final bookedRes = await txn.rawQuery(
        'SELECT COUNT(*) as cnt FROM class_bookings WHERE classId = ? AND bookingDate = ? AND status != \'cancelled\'',
        [classId, bookingDate],
      );
      final booked = Sqflite.firstIntValue(bookedRes) ?? 0;

      if (fitnessClass.capacity > 0 && booked >= fitnessClass.capacity) {
        throw StateError('اكتملت المقاعد المتاحة في هذه الحصة (${fitnessClass.capacity} مقعد)');
      }

      final duplicateRes = await txn.rawQuery(
        'SELECT COUNT(*) as cnt FROM class_bookings WHERE classId = ? AND memberId = ? AND bookingDate = ? AND status != \'cancelled\'',
        [classId, memberId, bookingDate],
      );
      final duplicates = Sqflite.firstIntValue(duplicateRes) ?? 0;
      if (duplicates > 0) {
        throw StateError('العضو محجوز بالفعل في هذه الحصة');
      }

      final id = await txn.insert('class_bookings', {
        'classId': classId,
        'memberId': memberId,
        'memberName': memberName.trim(),
        'memberPhone': memberPhone?.trim(),
        'bookingDate': bookingDate,
        'status': 'confirmed',
      });

      // تحصيل سعر الحصة مربوط برقم الحجز — الإلغاء يردّه من القيد ده.
      if (fitnessClass.pricePerSession > 0) {
        final now = DateTime.now();
        await txn.insert('payments', {
          'memberId': memberId,
          'description':
              'حصة جماعية: ${fitnessClass.title} - ${memberName.trim()} (حجز #$id)',
          'amount': fitnessClass.pricePerSession,
          'date': now.toIso8601String().substring(0, 10),
          'createdAt': now.toIso8601String(),
          'paymentMethod': paymentMethod,
          'type': 'إيراد',
        });
      }

      return ClassBooking(
        id: id,
        classId: classId,
        memberId: memberId,
        memberName: memberName,
        memberPhone: memberPhone,
        bookingDate: bookingDate,
        status: 'confirmed',
      );
    });
  }

  /// إلغاء حجز: لو الحجز مدفوع، المبلغ يترد فعليًا بقيد عكسي بنفس
  /// طريقة الدفع الأصلية — ما يفضلش إيراد صامت بعد الإلغاء.
  /// بيرجع قيمة الرد (0 لو الحجز مجاني أو ملغي أصلًا).
  Future<double> cancelBooking(int bookingId) async {
    return await _db.transaction((txn) async {
      final rows = await txn.query(
        'class_bookings',
        where: 'id = ?',
        whereArgs: [bookingId],
        limit: 1,
      );
      if (rows.isEmpty) return 0.0;
      final booking = rows.first;
      if (booking['status'] == 'cancelled') return 0.0;

      await txn.update(
        'class_bookings',
        {'status': 'cancelled'},
        where: 'id = ?',
        whereArgs: [bookingId],
      );

      // القيد الأصلي مربوط برقم الحجز (حجوزات جديدة).
      var payments = await txn.rawQuery(
        "SELECT * FROM payments WHERE type = 'إيراد' AND amount > 0 "
        "AND description LIKE ? ORDER BY id DESC LIMIT 1",
        ['%(حجز #$bookingId)%'],
      );
      if (payments.isEmpty) {
        // حجز قديم: القيد كان «حصة جماعية: <العنوان>» بلا رقم حجز.
        // بنطابق بالعضو وعنوان الحصة وسعرها، وبشرط ما يكونش اترد قبل كده.
        final classRows = await txn.query(
          'fitness_classes',
          where: 'id = ?',
          whereArgs: [booking['classId']],
          limit: 1,
        );
        if (classRows.isNotEmpty) {
          final title = classRows.first['title'] as String? ?? '';
          final price =
              (classRows.first['pricePerSession'] as num?)?.toDouble() ?? 0.0;
          if (price > 0) {
            payments = await txn.rawQuery(
              "SELECT * FROM payments WHERE type = 'إيراد' AND amount = ? "
              "AND memberId = ? AND description = ? "
              "AND NOT EXISTS (SELECT 1 FROM payments r "
              "WHERE r.description LIKE '%رد مبلغ حصة جماعية%' "
              "AND r.description LIKE '%قيد أصلي #' || payments.id || '%') "
              "ORDER BY id DESC LIMIT 1",
              [price, booking['memberId'], 'حصة جماعية: $title'],
            );
          }
        }
      }
      if (payments.isEmpty) return 0.0;

      final original = payments.first;
      final amount = (original['amount'] as num).toDouble();
      final now = DateTime.now();
      await txn.insert('payments', {
        'memberId': booking['memberId'],
        'description':
            'رد مبلغ حصة جماعية ملغاة: ${booking['memberName']} (حجز #$bookingId، قيد أصلي #${original['id']})',
        'amount': -amount,
        'date': now.toIso8601String().substring(0, 10),
        'createdAt': now.toIso8601String(),
        'paymentMethod': original['paymentMethod'] ?? 'نقدي',
        'type': 'إيراد',
      });
      return amount;
    });
  }

  Future<void> markAttendance(int bookingId) async {
    await _db.update(
      'class_bookings',
      {'status': 'attended'},
      where: 'id = ?',
      whereArgs: [bookingId],
    );
  }

  Future<List<ClassBooking>> getClassBookings(int classId, String bookingDate) async {
    try {
      final results = await _db.query(
        'class_bookings',
        where: 'classId = ? AND bookingDate = ?',
        whereArgs: [classId, bookingDate],
        orderBy: 'id DESC',
      );
      return results.map((m) => ClassBooking.fromMap(m)).toList();
    } catch (e, stack) {
      debugPrint('Error getting bookings: $e\n$stack');
      return [];
    }
  }

  static int parseTimeToMinutes(String timeStr) {
    try {
      final clean = timeStr.trim().toLowerCase();
      final isPm = clean.contains('م') || clean.contains('pm');
      final isAm = clean.contains('ص') || clean.contains('am');

      final numPart = clean.replaceAll(RegExp(r'[^0-9:]'), '');
      final parts = numPart.split(':');
      if (parts.isEmpty) return 0;
      int hours = int.tryParse(parts[0]) ?? 0;
      int minutes = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;

      if (isPm && hours < 12) hours += 12;
      if (isAm && hours == 12) hours = 0;

      return hours * 60 + minutes;
    } catch (_) {
      return 0;
    }
  }

  Future<FitnessClass?> checkRoomConflict({
    required String room,
    required String dayOfWeek,
    required String startTime,
    required String endTime,
    int? excludeClassId,
  }) async {
    try {
      final normalizedDay = FitnessClass.resolveDayOfWeek(dayOfWeek.trim());
      final whereClause = StringBuffer('room = ? AND dayOfWeek = ? AND (isActive IS NULL OR isActive = 1)');
      final whereArgs = <dynamic>[room.trim(), normalizedDay];

      if (excludeClassId != null) {
        whereClause.write(' AND id != ?');
        whereArgs.add(excludeClassId);
      }

      final existingClasses = await _db.query(
        'fitness_classes',
        where: whereClause.toString(),
        whereArgs: whereArgs,
      );

      final newStart = parseTimeToMinutes(startTime);
      final newEnd = parseTimeToMinutes(endTime);

      for (final row in existingClasses) {
        final existStart = parseTimeToMinutes(row['startTime'] as String? ?? '');
        final existEnd = parseTimeToMinutes(row['endTime'] as String? ?? '');

        if (newStart < existEnd && existStart < newEnd) {
          return FitnessClass.fromMap(row);
        }
      }
      return null;
    } catch (e) {
      debugPrint('[FitnessClassService] checkRoomConflict error: $e');
      return null;
    }
  }
}
