import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import '../../features/lockers/domain/entities/locker.dart';

class LockerService {
  final Database _db;

  LockerService({required Database database}) : _db = database;

  Future<List<Locker>> getAllLockers({String? section, String? statusFilter}) async {
    try {
      List<String> whereClauses = [];
      List<dynamic> whereArgs = [];

      if (section != null && section != 'الكل') {
        whereClauses.add('section = ?');
        whereArgs.add(section);
      }

      final whereString = whereClauses.isNotEmpty ? whereClauses.join(' AND ') : null;

      final results = await _db.query(
        'lockers',
        where: whereString,
        whereArgs: whereArgs.isNotEmpty ? whereArgs : null,
        orderBy: 'section ASC, lockerNumber ASC',
      );

      var list = results.map((m) => Locker.fromMap(m)).toList();

      if (statusFilter != null && statusFilter != 'الكل') {
        if (statusFilter == 'متاح') {
          list = list.where((l) => l.isAvailable).toList();
        } else if (statusFilter == 'محجوز') {
          list = list.where((l) => l.isRented && !l.isExpired).toList();
        } else if (statusFilter == 'منتهي') {
          list = list.where((l) => l.isExpired).toList();
        } else if (statusFilter == 'صيانة') {
          list = list.where((l) => l.isMaintenance).toList();
        }
      }

      return list;
    } catch (e, stack) {
      debugPrint('[LockerService] Error getting lockers: $e\n$stack');
      return [];
    }
  }

  Future<Map<String, int>> getStats() async {
    try {
      final all = await getAllLockers();
      int available = 0;
      int rented = 0;
      int expired = 0;
      int maintenance = 0;

      for (final l in all) {
        if (l.isMaintenance) {
          maintenance++;
        } else if (l.isExpired) {
          expired++;
        } else if (l.isRented) {
          rented++;
        } else {
          available++;
        }
      }

      return {
        'total': all.length,
        'available': available,
        'rented': rented,
        'expired': expired,
        'maintenance': maintenance,
      };
    } catch (e) {
      return {'total': 0, 'available': 0, 'rented': 0, 'expired': 0, 'maintenance': 0};
    }
  }

  Future<void> rentLocker({
    required int lockerId,
    required String lockerNumber,
    int? memberId,
    required String memberName,
    required String memberPhone,
    required DateTime startDate,
    required DateTime endDate,
    required double rentalFee,
    required double depositFee,
    String? notes,
    bool logPayment = true,
    String paymentMethod = 'نقدي',
  }) async {
    final startStr = startDate.toIso8601String().substring(0, 10);
    final endStr = endDate.toIso8601String().substring(0, 10);

    await _db.update(
      'lockers',
      {
        'status': 'rented',
        'currentMemberId': memberId,
        'currentMemberName': memberName,
        'currentMemberPhone': memberPhone,
        'rentalStartDate': startStr,
        'rentalEndDate': endStr,
        'rentalFee': rentalFee,
        'depositFee': depositFee,
        'notes': notes,
      },
      where: 'id = ?',
      whereArgs: [lockerId],
    );

    if (logPayment && (rentalFee > 0 || depositFee > 0)) {
      final nowStr = DateTime.now().toIso8601String().substring(0, 10);
      final createdAt = DateTime.now().toIso8601String();
      // الإيجار بس هو الإيراد. التأمين أمانة قابلة للرد، مش إيراد،
      // فبيتسجل لوحده بنوع «أمانة» وميدخلش إيرادات الشهر ولا التقارير.
      // (السجلات القديمة قبل الإصلاح جمعت الاتنين في سطر إيراد واحد،
      // ومش بتتعدل بأثر رجعي — شوف releaseLocker لمعالجة ردّها.)
      if (rentalFee > 0) {
        await _db.insert('payments', {
          'memberId': memberId,
          'description': 'إيجار دولاب #$lockerNumber - $memberName',
          'amount': rentalFee,
          'date': nowStr,
          'createdAt': createdAt,
          'paymentMethod': paymentMethod,
          'type': 'إيراد',
        });
      }
      if (depositFee > 0) {
        await _db.insert('payments', {
          'memberId': memberId,
          'description':
              'تأمين دولاب #$lockerNumber - $memberName (أمانة تُرد عند الإخلاء)',
          'amount': depositFee,
          'date': nowStr,
          'createdAt': createdAt,
          'paymentMethod': paymentMethod,
          'type': 'أمانة',
        });
      }
    }
  }

  Future<void> renewLocker({
    required int lockerId,
    required String lockerNumber,
    required DateTime newEndDate,
    required double renewalFee,
    int? memberId,
    String? memberName,
    String paymentMethod = 'نقدي',
  }) async {
    final endStr = newEndDate.toIso8601String().substring(0, 10);
    await _db.update(
      'lockers',
      {
        'rentalEndDate': endStr,
        'rentalFee': renewalFee,
      },
      where: 'id = ?',
      whereArgs: [lockerId],
    );

    if (renewalFee > 0) {
      final nowStr = DateTime.now().toIso8601String().substring(0, 10);
      await _db.insert('payments', {
        'memberId': memberId,
        'description': 'تجديد حجز دولاب #$lockerNumber - ${memberName ?? ""}',
        'amount': renewalFee,
        'date': nowStr,
        'createdAt': DateTime.now().toIso8601String(),
        'paymentMethod': paymentMethod,
        'type': 'إيراد',
      });
    }
  }

  Future<void> releaseLocker({
    required int lockerId,
    required String lockerNumber,
    bool refundDeposit = true,
    double depositAmount = 0.0,
    String? memberName,
    String paymentMethod = 'نقدي',
  }) async {
    await _db.update(
      'lockers',
      {
        'status': 'available',
        'currentMemberId': null,
        'currentMemberName': null,
        'currentMemberPhone': null,
        'rentalStartDate': null,
        'rentalEndDate': null,
        'rentalFee': 0.0,
        'depositFee': 0.0,
        'notes': null,
      },
      where: 'id = ?',
      whereArgs: [lockerId],
    );

    if (refundDeposit && depositAmount > 0) {
      final nowStr = DateTime.now().toIso8601String().substring(0, 10);
      // التأمين اللي اتسجل «أمانة» ردّه خروج أمانة (سالب)، مش مصروف.
      // أما تأمين قديم من قبل الإصلاح فاتسجل ضمن الإيراد، وردّه يفضل
      // «مصروف» زي ما كان عشان صافي عمر الإيجار يظبط من غير ما نعيد
      // كتابة أرقام شهور قديمة. بنعرف من وجود أمانة لسه مفتوحة للدولاب ده.
      final held = await _db.rawQuery(
        "SELECT COALESCE(SUM(amount), 0) AS total FROM payments "
        "WHERE type = 'أمانة' AND description LIKE ?",
        ['%دولاب #$lockerNumber -%'],
      );
      final heldAmount = (held.first['total'] as num?)?.toDouble() ?? 0.0;
      if (heldAmount > 0) {
        await _db.insert('payments', {
          'description': 'رد تأمين دولاب #$lockerNumber - ${memberName ?? ""}',
          'amount': -depositAmount,
          'date': nowStr,
          'createdAt': DateTime.now().toIso8601String(),
          'paymentMethod': paymentMethod,
          'type': 'أمانة',
        });
      } else {
        await _db.insert('payments', {
          'description':
              'استرداد تأمين مفتاح دولاب #$lockerNumber - ${memberName ?? ""}',
          'amount': depositAmount,
          'date': nowStr,
          'createdAt': DateTime.now().toIso8601String(),
          'paymentMethod': paymentMethod,
          'type': 'مصروف',
        });
      }
    }
  }

  Future<void> toggleMaintenance(int lockerId, bool currentIsMaintenance) async {
    await _db.update(
      'lockers',
      {'status': currentIsMaintenance ? 'available' : 'maintenance'},
      where: 'id = ?',
      whereArgs: [lockerId],
    );
  }

  Future<void> addLocker({
    required String lockerNumber,
    required String section,
  }) async {
    await _db.insert('lockers', {
      'lockerNumber': lockerNumber.trim().toUpperCase(),
      'section': section.trim(),
      'status': 'available',
      'rentalFee': 0.0,
      'depositFee': 0.0,
    });
  }

  Future<void> deleteLocker(int lockerId) async {
    await _db.delete('lockers', where: 'id = ?', whereArgs: [lockerId]);
  }
}
