import 'package:sqflite/sqflite.dart';
import 'package:intl/intl.dart';
import '../../../../core/error/exceptions.dart' as core;
import '../models/trainer_model.dart';
import '../models/pt_subscription_model.dart';
import '../models/pt_session_model.dart';

abstract class PtLocalDataSource {
  Future<List<TrainerModel>> getTrainers();
  Future<void> addTrainer(TrainerModel trainer);
  Future<void> updateTrainer(TrainerModel trainer);
  Future<void> deleteTrainer(int id);

  Future<List<PtSubscriptionModel>> getPtSubscriptions();
  Future<void> addPtSubscription(PtSubscriptionModel subscription);
  Future<void> deductPtSession(int ptSubscriptionId, String notes);
  Future<List<PtSessionModel>> getPtSessions(int ptSubscriptionId);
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
      // منع حذف مدرب له اشتراكات (فقدان سجلات وإيرادات) — يُنصح بتعطيله بدلاً من حذفه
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

      // Log payment in treasury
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

      // فرض انتهاء الباقة حسب التاريخ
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
}
