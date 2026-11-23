import 'package:sqflite/sqflite.dart';
import 'package:intl/intl.dart';
import '../../../../core/error/exceptions.dart' as core;
import '../models/trainer_model.dart';
import '../models/pt_subscription_model.dart';
import '../models/pt_session_model.dart';
import '../models/pt_package_model.dart';
import '../models/trainer_payout_model.dart';

abstract class PtLocalDataSource {
  Future<List<TrainerModel>> getTrainers();
  Future<void> addTrainer(TrainerModel trainer);
  Future<void> updateTrainer(TrainerModel trainer);
  Future<void> deleteTrainer(int id);

  Future<List<PtSubscriptionModel>> getPtSubscriptions();
  Future<void> addPtSubscription(PtSubscriptionModel subscription);
  Future<void> deductPtSession(int ptSubscriptionId, String notes);
  Future<List<PtSessionModel>> getPtSessions(int ptSubscriptionId);

  // إدارة باقات التدريب الخاص
  Future<List<PtPackageModel>> getPtPackages();
  Future<void> addPtPackage(PtPackageModel package);
  Future<void> updatePtPackage(PtPackageModel package);
  Future<void> deletePtPackage(int id);

  // مستحقات وعمولات المدربين
  Future<List<TrainerPayoutModel>> getTrainerPayouts(int? trainerId);
  Future<void> payTrainerCommission({
    required int trainerId,
    required double amount,
    required int sessionsCount,
    String? notes,
    String paymentMethod = 'نقدي',
  });
  Future<Map<String, dynamic>> getTrainerFinancialSummary(int trainerId);

  // البحث السريع عن اشتراك PT نشط لعضو
  Future<PtSubscriptionModel?> findActivePtSubscription(String identifier);
}

class PtLocalDataSourceImpl implements PtLocalDataSource {
  final Database database;

  PtLocalDataSourceImpl({required this.database});

  @override
  Future<List<TrainerModel>> getTrainers() async {
    try {
      final List<Map<String, dynamic>> maps = await database.query(
        'trainers',
        orderBy: 'id DESC',
      );

      if (maps.isEmpty) {
        return [];
      }

      return maps.map((m) => TrainerModel.fromJson(m)).toList();
    } catch (e) {
      throw core.DatabaseException();
    }
  }

  @override
  Future<void> addTrainer(TrainerModel trainer) async {
    try {
      await database.insert(
        'trainers',
        trainer.toJson()..remove('id'),
      );
    } catch (e) {
      throw core.DatabaseException();
    }
  }

  @override
  Future<void> updateTrainer(TrainerModel trainer) async {
    try {
      if (trainer.id == null) throw core.DatabaseException();
      await database.update(
        'trainers',
        trainer.toJson(),
        where: 'id = ?',
        whereArgs: [trainer.id],
      );
    } catch (e) {
      throw core.DatabaseException();
    }
  }

  @override
  Future<void> deleteTrainer(int id) async {
    try {
      final subsRes = await database.rawQuery(
        'SELECT COUNT(*) as count FROM pt_subscriptions WHERE trainerId = ?',
        [id],
      );
      final subsCount = (subsRes.first['count'] as num?)?.toInt() ?? 0;
      if (subsCount > 0) {
        throw core.DatabaseException(
          'لا يمكن حذف هذا المدرب لوجود $subsCount اشتراك PT مرتبطة به.\n'
          'يمكنك تغيير حالته إلى "غير نشط" بدلاً من حذفه للحفاظ على السجلات.',
        );
      }

      await database.delete('trainers', where: 'id = ?', whereArgs: [id]);
    } catch (e) {
      if (e is core.DatabaseException) rethrow;
      throw core.DatabaseException();
    }
  }

  @override
  Future<List<PtSubscriptionModel>> getPtSubscriptions() async {
    try {
      final List<Map<String, dynamic>> maps = await database.rawQuery('''
        SELECT 
          ps.id,
          ps.memberId,
          m.name as memberName,
          m.phone as memberPhone,
          m.code as memberCode,
          ps.trainerId,
          t.name as trainerName,
          ps.packageType,
          ps.totalSessions,
          ps.completedSessions,
          ps.price,
          ps.startDate,
          ps.endDate,
          ps.status,
          ps.notes
        FROM pt_subscriptions ps
        INNER JOIN members m ON ps.memberId = m.id
        INNER JOIN trainers t ON ps.trainerId = t.id
        ORDER BY ps.id DESC
      ''');

      return maps.map((m) => PtSubscriptionModel.fromJson(m)).toList();
    } catch (e) {
      throw core.DatabaseException();
    }
  }

  @override
  Future<void> addPtSubscription(PtSubscriptionModel subscription) async {
    try {
      final now = DateFormat('yyyy-MM-dd').format(DateTime.now());

      await database.insert('pt_subscriptions', {
        'memberId': subscription.memberId,
        'trainerId': subscription.trainerId,
        'packageType': subscription.packageType,
        'totalSessions': subscription.totalSessions,
        'completedSessions': 0,
        'price': subscription.price,
        'startDate': subscription.startDate,
        'endDate': subscription.endDate,
        'status': 'نشط',
        'notes': subscription.notes,
      });

      // إثبات الإيراد في الخزينة
      if (subscription.price > 0) {
        await database.insert('payments', {
          'memberId': subscription.memberId,
          'description': 'اشتراك تدريب خاص (PT) - ${subscription.memberName} (${subscription.trainerName})',
          'amount': subscription.price,
          'date': now,
          'createdAt': DateTime.now().toIso8601String(),
          'paymentMethod': 'نقدي',
          'type': 'إيراد',
        });
      }
    } catch (e) {
      throw core.DatabaseException();
    }
  }

  @override
  Future<void> deductPtSession(int ptSubscriptionId, String notes) async {
    try {
      final maps = await database.query(
        'pt_subscriptions',
        where: 'id = ?',
        whereArgs: [ptSubscriptionId],
      );
      if (maps.isEmpty) throw core.DatabaseException('لم يتم العثور على اشتراك التدريب الخاص');

      final row = maps.first;
      final totalSessions = (row['totalSessions'] as num).toInt();
      final completed = (row['completedSessions'] as num?)?.toInt() ?? 0;
      final memberId = row['memberId'] as int;
      final trainerId = row['trainerId'] as int;
      final status = (row['status'] as String? ?? 'نشط').trim();
      final endDateStr = (row['endDate'] as String? ?? '').trim();

      if (status != 'نشط') {
        throw core.DatabaseException('هذا الاشتراك غير نشط ($status) ولا يمكن خصم حصص منه');
      }

      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      if (endDateStr.isNotEmpty && endDateStr.compareTo(today) < 0) {
        throw core.DatabaseException(
          'انتهت صلاحية هذه الباقة بتاريخ $endDateStr. يجب تجديدها قبل خصم أي حصة.',
        );
      }

      if (completed >= totalSessions) {
        throw core.DatabaseException('تم استهلاك كافة حصص هذه الباقة بالكامل ($totalSessions حصة)');
      }

      final newCompleted = completed + 1;
      final newStatus = newCompleted >= totalSessions ? 'مكتمل' : 'نشط';

      final now = DateTime.now();
      final date = DateFormat('yyyy-MM-dd').format(now);
      final time = DateFormat('hh:mm a').format(now);

      // 1. Update subscription session count
      await database.update(
        'pt_subscriptions',
        {
          'completedSessions': newCompleted,
          'status': newStatus,
        },
        where: 'id = ?',
        whereArgs: [ptSubscriptionId],
      );

      // 2. Insert session log
      await database.insert('pt_sessions', {
        'ptSubscriptionId': ptSubscriptionId,
        'memberId': memberId,
        'trainerId': trainerId,
        'date': date,
        'time': time,
        'notes': notes.trim().isEmpty ? null : notes.trim(),
      });

      // 3. Register regular attendance if not already present today
      final checkAttendance = await database.query(
        'attendance',
        where: 'memberId = ? AND date = ?',
        whereArgs: [memberId, date],
      );
      if (checkAttendance.isEmpty) {
        await database.insert('attendance', {
          'memberId': memberId,
          'date': date,
          'time': time,
        });
      }
    } catch (e) {
      if (e is core.DatabaseException) rethrow;
      throw core.DatabaseException();
    }
  }

  @override
  Future<List<PtSessionModel>> getPtSessions(int ptSubscriptionId) async {
    try {
      final List<Map<String, dynamic>> maps = await database.rawQuery('''
        SELECT 
          s.id,
          s.ptSubscriptionId,
          s.memberId,
          m.name as memberName,
          s.trainerId,
          t.name as trainerName,
          s.date,
          s.time,
          s.notes
        FROM pt_sessions s
        INNER JOIN members m ON s.memberId = m.id
        INNER JOIN trainers t ON s.trainerId = t.id
        WHERE s.ptSubscriptionId = ?
        ORDER BY s.id DESC
      ''', [ptSubscriptionId]);

      return maps.map((m) => PtSessionModel.fromJson(m)).toList();
    } catch (e) {
      throw core.DatabaseException();
    }
  }

  // --- باقات وأسعار التدريب الخاص ---
  @override
  Future<List<PtPackageModel>> getPtPackages() async {
    try {
      final List<Map<String, dynamic>> maps = await database.query(
        'pt_packages',
        where: "status = 'نشط'",
        orderBy: 'sessionsCount ASC',
      );
      return maps.map((m) => PtPackageModel.fromJson(m)).toList();
    } catch (e) {
      throw core.DatabaseException();
    }
  }

  @override
  Future<void> addPtPackage(PtPackageModel package) async {
    try {
      await database.insert(
        'pt_packages',
        package.toJson()..remove('id'),
      );
    } catch (e) {
      throw core.DatabaseException();
    }
  }

  @override
  Future<void> updatePtPackage(PtPackageModel package) async {
    try {
      if (package.id == null) throw core.DatabaseException();
      await database.update(
        'pt_packages',
        package.toJson(),
        where: 'id = ?',
        whereArgs: [package.id],
      );
    } catch (e) {
      throw core.DatabaseException();
    }
  }

  @override
  Future<void> deletePtPackage(int id) async {
    try {
      await database.update(
        'pt_packages',
        {'status': 'غير نشط'},
        where: 'id = ?',
        whereArgs: [id],
      );
    } catch (e) {
      throw core.DatabaseException();
    }
  }

  // --- مستحقات وعمولات المدربين ---
  @override
  Future<List<TrainerPayoutModel>> getTrainerPayouts(int? trainerId) async {
    try {
      String query = '''
        SELECT 
          tp.id,
          tp.trainerId,
          t.name as trainerName,
          tp.amount,
          tp.sessionsCount,
          tp.date,
          tp.time,
          tp.notes,
          tp.paymentMethod,
          tp.status
        FROM trainer_payouts tp
        INNER JOIN trainers t ON tp.trainerId = t.id
      ''';
      List<dynamic> args = [];
      if (trainerId != null) {
        query += ' WHERE tp.trainerId = ?';
        args.add(trainerId);
      }
      query += ' ORDER BY tp.id DESC';

      final List<Map<String, dynamic>> maps = await database.rawQuery(query, args);
      return maps.map((m) => TrainerPayoutModel.fromJson(m)).toList();
    } catch (e) {
      throw core.DatabaseException();
    }
  }

  @override
  Future<void> payTrainerCommission({
    required int trainerId,
    required double amount,
    required int sessionsCount,
    String? notes,
    String paymentMethod = 'نقدي',
  }) async {
    try {
      final now = DateTime.now();
      final date = DateFormat('yyyy-MM-dd').format(now);
      final time = DateFormat('hh:mm a').format(now);

      final trainerRows = await database.query(
        'trainers',
        columns: ['name'],
        where: 'id = ?',
        whereArgs: [trainerId],
      );
      final trainerName = trainerRows.isNotEmpty
          ? (trainerRows.first['name'] as String)
          : 'مدرب #$trainerId';

      await database.insert('trainer_payouts', {
        'trainerId': trainerId,
        'amount': amount,
        'sessionsCount': sessionsCount,
        'date': date,
        'time': time,
        'notes': notes,
        'paymentMethod': paymentMethod,
        'status': 'تم الدفع',
      });

      if (amount > 0) {
        await database.insert('payments', {
          'memberId': null,
          'description': 'صرف عمولة تدريب خاص (PT) - كابتن $trainerName ($sessionsCount حصة)',
          'amount': amount,
          'date': date,
          'createdAt': now.toIso8601String(),
          'paymentMethod': paymentMethod,
          'type': 'مصروف',
        });
      }
    } catch (e) {
      throw core.DatabaseException();
    }
  }

  @override
  Future<Map<String, dynamic>> getTrainerFinancialSummary(int trainerId) async {
    try {
      final trainerRows = await database.query(
        'trainers',
        where: 'id = ?',
        whereArgs: [trainerId],
      );
      if (trainerRows.isEmpty) throw core.DatabaseException('لم يتم العثور على المدرب');
      final trainer = trainerRows.first;
      final commissionRate = (trainer['commissionRate'] as num?)?.toDouble() ?? 0.0;

      final sessionCountRes = await database.rawQuery(
        'SELECT COUNT(*) as count FROM pt_sessions WHERE trainerId = ?',
        [trainerId],
      );
      final totalSessionsCompleted = (sessionCountRes.first['count'] as num?)?.toInt() ?? 0;

      final subsRes = await database.rawQuery('''
        SELECT 
          id, price, totalSessions, completedSessions
        FROM pt_subscriptions
        WHERE trainerId = ?
      ''', [trainerId]);

      double totalRevenue = 0.0;
      double totalCommissionEarned = 0.0;

      for (final sub in subsRes) {
        final subPrice = (sub['price'] as num?)?.toDouble() ?? 0.0;
        final subTotalSessions = (sub['totalSessions'] as num?)?.toInt() ?? 1;
        final subCompletedSessions = (sub['completedSessions'] as num?)?.toInt() ?? 0;

        totalRevenue += subPrice;
        if (subTotalSessions > 0) {
          final pricePerSession = subPrice / subTotalSessions;
          totalCommissionEarned += subCompletedSessions * pricePerSession * commissionRate;
        }
      }

      final payoutsRes = await database.rawQuery(
        'SELECT COALESCE(SUM(amount), 0) as totalPaid FROM trainer_payouts WHERE trainerId = ?',
        [trainerId],
      );
      final totalPaid = (payoutsRes.first['totalPaid'] as num?)?.toDouble() ?? 0.0;
      final pendingCommission = (totalCommissionEarned - totalPaid).clamp(0.0, double.infinity);

      return {
        'trainerId': trainerId,
        'trainerName': trainer['name'],
        'commissionRate': commissionRate,
        'totalSessionsCompleted': totalSessionsCompleted,
        'totalRevenue': totalRevenue,
        'totalCommissionEarned': totalCommissionEarned,
        'totalPaid': totalPaid,
        'pendingCommission': pendingCommission,
      };
    } catch (e) {
      throw core.DatabaseException();
    }
  }

  @override
  Future<PtSubscriptionModel?> findActivePtSubscription(String identifier) async {
    try {
      final clean = identifier.trim();
      if (clean.isEmpty) return null;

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

      if (memberCheck.isEmpty) return null;

      final memberId = memberCheck.first['id'] as int;

      final List<Map<String, dynamic>> maps = await database.rawQuery('''
        SELECT 
          ps.id,
          ps.memberId,
          m.name as memberName,
          m.phone as memberPhone,
          m.code as memberCode,
          ps.trainerId,
          t.name as trainerName,
          ps.packageType,
          ps.totalSessions,
          ps.completedSessions,
          ps.price,
          ps.startDate,
          ps.endDate,
          ps.status,
          ps.notes
        FROM pt_subscriptions ps
        INNER JOIN members m ON ps.memberId = m.id
        INNER JOIN trainers t ON ps.trainerId = t.id
        WHERE ps.memberId = ? AND ps.status = 'نشط' AND ps.completedSessions < ps.totalSessions
        ORDER BY ps.id DESC
        LIMIT 1
      ''', [memberId]);

      if (maps.isEmpty) return null;
      return PtSubscriptionModel.fromJson(maps.first);
    } catch (e) {
      return null;
    }
  }
}
