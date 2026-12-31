import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import '../../features/shifts/domain/entities/shift.dart';
import 'gym_profile_service.dart';
import 'branch_scope_service.dart';

class ShiftService {
  final Database _db;
  final ValueNotifier<Shift?> activeShiftNotifier = ValueNotifier<Shift?>(null);

  ShiftService(this._db);

  Shift? get activeShift => activeShiftNotifier.value;
  bool get hasActiveShift => activeShiftNotifier.value != null;

  Future<void> init() async {
    final shift = await getActiveShift();
    activeShiftNotifier.value = shift;
  }

  Future<Shift?> getActiveShift() async {
    try {
      final branchId = await BranchScopeService(database: _db).activeBranchId();
      final results = await _db.query(
        'shifts',
        where: branchId == null ? 'status = ?' : 'status = ? AND branchId = ?',
        whereArgs: branchId == null ? ['open'] : ['open', branchId],
        orderBy: 'id DESC',
        limit: 1,
      );
      if (results.isNotEmpty) {
        return Shift.fromMap(results.first);
      }
    } catch (e) {
      debugPrint('Error getting active shift: $e');
    }
    return null;
  }

  Future<Shift> openShift({
    required String cashierName,
    int? cashierId,
    String? cashierPhone,
    double openingCash = 0.0,
  }) async {
    // تمنع فتح وردية جديدة إذا في وردية ouverte شايلة
    final existing = await getActiveShift();
    if (existing != null && existing.status == 'open') {
      throw Exception(
        'هناك وردية ouverte حالياً (رقم ${existing.id}). أغلق الوردية الحالية أولاً قبل فتح جديدة.',
      );
    }
    final nowIso = DateTime.now().toIso8601String();
    final branchId = await BranchScopeService(database: _db).activeBranchId();
    final id = await _db.insert('shifts', {
      'cashierId': cashierId,
      'cashierName': cashierName.trim().isEmpty
          ? 'كاشير عام'
          : cashierName.trim(),
      'cashierPhone': cashierPhone?.trim().isEmpty == true
          ? null
          : cashierPhone?.trim(),
      'openedAt': nowIso,
      'openingCash': openingCash,
      'status': 'open',
      'totalCard': 0.0,
      'totalWallet': 0.0,
      'totalRevenue': 0.0,
      'totalExpenses': 0.0,
      'branchId': branchId,
    });

    final newShift = Shift(
      id: id,
      cashierId: cashierId,
      cashierName: cashierName,
      cashierPhone: cashierPhone?.trim().isEmpty == true
          ? null
          : cashierPhone?.trim(),
      openedAt: nowIso,
      openingCash: openingCash,
      status: 'open',
      branchId: branchId,
    );
    activeShiftNotifier.value = newShift;
    return newShift;
  }

  Future<Map<String, double>> calculateShiftFinancials(Shift shift) async {
    double totalRevenue = 0.0;
    double totalExpenses = 0.0;
    double cashRevenue = 0.0;
    double cardRevenue = 0.0;
    double cashExpenses = 0.0;
    double nonCashExpenses = 0.0;
    // تأمينات اللوكر (أمانة): مش إيراد، بس النقدي منها موجود فعلياً في الدرج
    double cashDeposits = 0.0;
    double nonCashDeposits = 0.0;

    try {
      final branchId = shift.branchId;
      // فرع واحد (branchId null): المدفوعات بلا فرع فقط.
      // فروع متعددة: المدفوعات المشتركة (بلا فرع) + مدفوعات فرع الوردية.
      // مدفوعات الفروع التانية مستبعدة في الحالتين.
      final payments = await _db.query(
        'payments',
        where: branchId == null
            ? 'branchId IS NULL'
            : '(branchId IS NULL OR branchId = ?)',
        whereArgs: branchId == null ? [] : [branchId],
      );
      final shiftStart = DateTime.tryParse(shift.openedAt) ?? DateTime.now();
      final shiftDay = shift.openedAt.length >= 10
          ? shift.openedAt.substring(0, 10)
          : '';
      final shiftClose = shift.closedAt != null
          ? DateTime.tryParse(shift.closedAt!)
          : null;

      for (final p in payments) {
        // مدفوعات منقولة من دفتر: الحكم بتاريخ الدفع (date) لا بوقت
        // الإدخال. دفع النهاردة نقدًا = فلوس في الدرج فعلًا فتدخل
        // الوردية، ودفع بتاريخ قديم لا يدخل درج اليوم أبدًا.
        final isLedger = (p['entrySource'] as String? ?? 'live') == 'ledger';
        final dateStr = (p['date'] as String? ?? '').trim();
        if (dateStr.isEmpty) continue;

        final createdAtStr = (p['createdAt'] as String? ?? '').trim();
        final type = (p['type'] as String? ?? '').trim();
        final amount = (p['amount'] as num?)?.toDouble() ?? 0.0;
        final method = (p['paymentMethod'] as String? ?? 'نقدي').trim();

        bool belongsToShift = false;

        if (isLedger) {
          final paidAt = DateTime.tryParse(dateStr);
          if (paidAt != null) {
            belongsToShift =
                paidAt.isAfter(
                  shiftStart.subtract(const Duration(minutes: 2)),
                ) &&
                (shiftClose == null ||
                    paidAt.isBefore(
                      shiftClose.add(const Duration(minutes: 2)),
                    ));
          }
        } else if (createdAtStr.isNotEmpty) {
          // السجلات الحديثة تحتوي createdAt بالتوقيت الدقيق → نستخدمه للحساب الدقيق
          final createdAt = DateTime.tryParse(createdAtStr);
          if (createdAt != null) {
            final isAfterStart = createdAt.isAfter(
              shiftStart.subtract(const Duration(minutes: 2)),
            );
            final isBeforeClose =
                shiftClose == null ||
                createdAt.isBefore(shiftClose.add(const Duration(minutes: 2)));
            belongsToShift = isAfterStart && isBeforeClose;
          }
        }

        // السجلات القديمة (بدون createdAt) تُحسب باليوم — تذكير بأن النتيجة تقريبية
        if (!isLedger && !belongsToShift && createdAtStr.isEmpty) {
          final paymentDate = DateTime.tryParse(dateStr);
          if (paymentDate != null) {
            if (dateStr.contains('T') || dateStr.contains(' ')) {
              final isAfterStart = paymentDate.isAfter(
                shiftStart.subtract(const Duration(minutes: 2)),
              );
              final isBeforeClose =
                  shiftClose == null ||
                  paymentDate.isBefore(
                    shiftClose.add(const Duration(minutes: 2)),
                  );
              belongsToShift = isAfterStart && isBeforeClose;
            } else {
              belongsToShift = (dateStr == shiftDay);
            }
          } else {
            belongsToShift =
                shiftDay.isNotEmpty && dateStr.startsWith(shiftDay);
          }
        }

        if (belongsToShift) {
          final isCash = method == 'نقدي' || method.isEmpty;
          if (type == 'أمانة') {
            // تأمين لوكر: دخول موجب وردّ سالب. مش إيراد ولا مصروف،
            // لكن النقدي منه بيتحرك في الدرج فعلاً.
            if (isCash) {
              cashDeposits += amount;
            } else {
              nonCashDeposits += amount;
            }
          } else if (type == 'مصروف' || type == 'expense') {
            totalExpenses += amount;
            if (isCash) {
              cashExpenses += amount;
            } else {
              nonCashExpenses += amount;
            }
          } else {
            totalRevenue += amount;
            if (isCash) {
              cashRevenue += amount;
            } else {
              cardRevenue += amount;
            }
          }
        }
      }
    } catch (e) {
      debugPrint('Error calculating shift financials: $e');
    }

    // النقدية المتوقعة بالدرج تعتمد على النقدي فقط:
    // إيراد نقدي - مصروف نقدي + صافي تأمينات نقدية (أمانة).
    // الانستاباي/المحفظة لا يدخل الدرج لا إيراداً ولا مصروفاً.
    final expectedCash =
        shift.openingCash + cashRevenue - cashExpenses + cashDeposits;
    return {
      'openingCash': shift.openingCash,
      'totalRevenue': totalRevenue,
      'totalExpenses': totalExpenses,
      'cashRevenue': cashRevenue,
      'cardRevenue': cardRevenue,
      'cashExpenses': cashExpenses,
      'nonCashExpenses': nonCashExpenses,
      'cashDeposits': cashDeposits,
      'nonCashDeposits': nonCashDeposits,
      'expectedCash': expectedCash,
    };
  }

  Future<Shift> closeShift({
    required int shiftId,
    required double closingCashCounted,
    String? notes,
  }) async {
    final nowIso = DateTime.now().toIso8601String();

    // احسب المالية للشريدة دي بالذات (بلا اعتماد على notifier)
    final shift = await _db.query(
      'shifts',
      where: 'id = ?',
      whereArgs: [shiftId],
      limit: 1,
    );
    final Shift? shiftObj = shift.isNotEmpty
        ? Shift.fromMap(shift.first)
        : null;
    final stats = shiftObj != null
        ? await calculateShiftFinancials(shiftObj)
        : {
            'openingCash': 0.0,
            'totalRevenue': 0.0,
            'totalExpenses': 0.0,
            'expectedCash': 0.0,
          };

    final expectedCash = stats['expectedCash'] ?? 0.0;
    final diff = closingCashCounted - expectedCash;

    //	get the cashier info from the shift being closed
    final cashierId = shiftObj?.cashierId;
    final cashierName = shiftObj?.cashierName;
    final cashierPhone = shiftObj?.cashierPhone;
    final openingCash = shiftObj?.openingCash;

    await _db.update(
      'shifts',
      {
        'closedAt': nowIso,
        'closingCashCounted': closingCashCounted,
        'expectedCash': expectedCash,
        'difference': diff,
        'totalRevenue': stats['totalRevenue'] ?? 0.0,
        'totalExpenses': stats['totalExpenses'] ?? 0.0,
        'notes': notes,
        'status': 'closed',
      },
      where: 'id = ?',
      whereArgs: [shiftId],
    );

    final closedShift = Shift(
      id: shiftId,
      cashierId: cashierId,
      cashierName: cashierName ?? 'كاشير عام',
      cashierPhone: cashierPhone,
      openedAt: shiftObj?.openedAt ?? nowIso, // openedAt kept from original
      closedAt: nowIso,
      openingCash: openingCash ?? 0.0,
      closingCashCounted: closingCashCounted,
      expectedCash: expectedCash,
      difference: diff,
      totalRevenue: stats['totalRevenue'] ?? 0.0,
      totalExpenses: stats['totalExpenses'] ?? 0.0,
      notes: notes,
      status: 'closed',
      branchId: shiftObj?.branchId,
    );

    activeShiftNotifier.value = null;
    return closedShift;
  }

  Future<List<Shift>> getRecentShifts({int limit = 50}) async {
    try {
      final branchId = await BranchScopeService(database: _db).activeBranchId();
      final results = await _db.query(
        'shifts',
        where: branchId == null ? null : 'branchId = ?',
        whereArgs: branchId == null ? null : [branchId],
        orderBy: 'id DESC',
        limit: limit,
      );
      return results.map((m) => Shift.fromMap(m)).toList();
    } catch (e) {
      debugPrint('Error getting recent shifts: $e');
      return [];
    }
  }

  /// عدد من سجّلوا حضورهم في هذه الوردية (عمود shiftId التوثيقي).
  Future<int> countShiftAttendance(int? shiftId) async {
    if (shiftId == null) return 0;
    try {
      final rows = await _db.rawQuery(
        'SELECT COUNT(*) as cnt FROM attendance WHERE shiftId = ?',
        [shiftId],
      );
      return Sqflite.firstIntValue(rows) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// تقرير إغلاق الوردية (Z-Report)
  String generateZReportText(
    Shift shift,
    GymProfile profile, {
    double? cashRevenue,
    double? cardRevenue,
    int? attendanceCount,
  }) {
    final currency = profile.currency;
    final diff = shift.difference ?? 0.0;
    final cash = cashRevenue;
    final card = cardRevenue;
    String diffStatus;
    if (diff > 0.01) {
      diffStatus = 'فائض بالدرج (+${diff.toStringAsFixed(2)} $currency)';
    } else if (diff < -0.01) {
      diffStatus = 'عجز بالدرج (${diff.toStringAsFixed(2)} $currency)';
    } else {
      diffStatus = 'متطابق تماماً بدون عجز أو زيادة ✅';
    }

    final opened = shift.openedAt.length > 16
        ? shift.openedAt.substring(0, 16).replaceAll('T', ' ')
        : shift.openedAt;
    final closed = (shift.closedAt != null && shift.closedAt!.length > 16)
        ? shift.closedAt!.substring(0, 16).replaceAll('T', ' ')
        : (shift.closedAt ?? 'مفتوحة حالياً');

    final breakdown = (cash != null || card != null)
        ? '''
• إيراد نقدي (يدخل الدرج): ${(cash ?? 0).toStringAsFixed(2)} $currency
• إيراد انستاباي/محفظة (لا يدخل الدرج): ${(card ?? 0).toStringAsFixed(2)} $currency
'''
        : '';

    final attendanceSection = attendanceCount != null
        ? '''----------------------------------------
[إحصائيات الوردية]
• عدد من سجّلوا حضورهم في هذه الوردية: $attendanceCount
'''
        : '';

    return '''
========================================
       ${profile.gymName}
  تقرير إغلاق الوردية والدرج (Z-Report)
========================================
رقم الوردية: #${shift.id ?? '---'}
الكاشير المسؤول: ${shift.cashierName}${shift.cashierPhone != null && shift.cashierPhone!.isNotEmpty ? '\nهاتف الكاشير: ${shift.cashierPhone}' : ''}
وقت الفتح: $opened
وقت الإغلاق: $closed
----------------------------------------
[حركة الخزينة والدرج]
• رصيد بداية الدرج (العهدة): ${shift.openingCash.toStringAsFixed(2)} $currency
• إجمالي الإيرادات المحصلة: +${shift.totalRevenue.toStringAsFixed(2)} $currency
• إجمالي المصروفات المنصرفة: -${shift.totalExpenses.toStringAsFixed(2)} $currency
----------------------------------------
$breakdown----------------------------------------
• النقدية المتوقعة بالدرج: ${(shift.expectedCash ?? 0.0).toStringAsFixed(2)} $currency
• النقدية الفعلية المحصية: ${(shift.closingCashCounted ?? 0.0).toStringAsFixed(2)} $currency
----------------------------------------
[حالة المطابقة]
النتيجة: $diffStatus
${shift.notes != null && shift.notes!.isNotEmpty ? 'ملاحظات: ${shift.notes}\n' : ''}$attendanceSection
توقيع المستلم: ........................
========================================
''';
  }
}
