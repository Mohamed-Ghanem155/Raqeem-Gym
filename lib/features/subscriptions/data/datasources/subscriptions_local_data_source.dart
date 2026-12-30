import 'package:sqflite/sqflite.dart';
import '../../../../core/error/exceptions.dart' as core;
import '../../../../core/services/audit_log_service.dart';
import '../models/subscription_model.dart';
import 'package:intl/intl.dart';

abstract class SubscriptionsLocalDataSource {
  Future<List<SubscriptionModel>> getSubscriptions();
  Future<void> renewSubscription(int memberId, String newType, double price, String newEndDate, {String paymentMethod = 'نقدي'});
  Future<void> freezeSubscription(int memberId, int freezeDays, String reason);
  Future<void> unfreezeSubscription(int memberId);
}

class SubscriptionsLocalDataSourceImpl implements SubscriptionsLocalDataSource {
  final Database database;

  SubscriptionsLocalDataSourceImpl({required this.database});

  @override
  Future<List<SubscriptionModel>> getSubscriptions() async {
    try {
      final List<Map<String, dynamic>> maps = await database.rawQuery('''
        SELECT 
          COALESCE(s.id, 0) as id, 
          m.id as memberId, 
          m.name as memberName, 
          COALESCE(m.code, CAST(m.id AS TEXT)) as memberCode,
          COALESCE(s.type, m.subscriptionType) as type, 
          COALESCE(s.startDate, m.startDate) as startDate, 
          COALESCE(s.endDate, m.endDate) as endDate, 
          COALESCE(s.price, 0.0) as price, 
          m.status as status
        FROM members m
        LEFT JOIN subscriptions s ON s.memberId = m.id AND s.id = (
          SELECT MAX(id) FROM subscriptions WHERE memberId = m.id
        )
        ORDER BY m.id DESC
      ''');

      return maps.map((map) {
        return SubscriptionModel(
          id: map['id'],
          memberId: map['memberId'],
          memberName: map['memberName'],
          memberCode: map['memberCode'],
          type: map['type'],
          startDate: map['startDate'],
          endDate: map['endDate'],
          price: (map['price'] as num?)?.toDouble() ?? 0.0,
          status: map['status'],
        );
      }).toList();
    } catch (e) {
      throw core.DatabaseException();
    }
  }

  @override
  Future<void> renewSubscription(int memberId, String newType, double price, String newEndDate, {String paymentMethod = 'نقدي'}) async {
    try {
      final memberMaps = await database.query('members', where: 'id = ?', whereArgs: [memberId]);
      if (memberMaps.isEmpty) throw core.DatabaseException();
      final member = memberMaps.first;
      final memberName = member['name'];

      final now = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final createdAt = DateTime.now().toIso8601String();

      await database.transaction((txn) async {
        // 1. إغلاق الاشتراكات النشطة السابقة (حتى لا تُحتسب مرتين في MRR والتقارير)
        await txn.rawUpdate(
          "UPDATE subscriptions SET status = 'منتهي' WHERE memberId = ? AND status = 'نشط'",
          [memberId],
        );

        // 2. تسجيل الاشتراك الجديد
        await txn.insert('subscriptions', {
          'memberId': memberId,
          'type': newType,
          'startDate': now,
          'endDate': newEndDate,
          'price': price,
          'status': 'نشط',
        });

        // 3. تسجيل الدفعة في الخزينة
        if (price > 0) {
          await txn.insert('payments', {
            'memberId': memberId,
            'description': 'تجديد اشتراك - $memberName',
            'amount': price,
            'date': now,
            'createdAt': createdAt,
            'paymentMethod': paymentMethod,
            'type': 'إيراد',
          });
        }

        // 4. تحديث بيانات العضو (بدون المساس بتاريخ الانضمام startDate)
        await txn.update(
          'members',
          {
            'subscriptionType': newType,
            'endDate': newEndDate,
            'status': 'نشط',
            'freezeDays': 0,
            'frozenUntil': null,
          },
          where: 'id = ?',
          whereArgs: [memberId],
        );
      });

      await AuditLogService(database: database).log(
        action: 'تجديد اشتراك',
        entityType: 'subscription',
        entityId: '$memberId',
        details: '$memberName — $newType — $price — حتى $newEndDate',
      );
    } catch (e) {
      if (e is core.DatabaseException) rethrow;
      throw core.DatabaseException();
    }
  }

  @override
  Future<void> freezeSubscription(int memberId, int freezeDays, String reason) async {
    try {
      final memberMaps = await database.query('members', where: 'id = ?', whereArgs: [memberId]);
      if (memberMaps.isEmpty) throw core.DatabaseException();
      final member = memberMaps.first;
      final currentEndDateStr = member['endDate'] as String? ?? '';

      DateTime currentEndDate;
      try {
        currentEndDate = DateTime.parse(currentEndDateStr);
      } catch (_) {
        currentEndDate = DateTime.now();
      }

      final now = DateTime.now();
      final todayMidnight = DateTime(now.year, now.month, now.day);
      final baseDate = currentEndDate.isBefore(todayMidnight) ? todayMidnight : currentEndDate;
      final newEndDate = DateFormat('yyyy-MM-dd').format(baseDate.add(Duration(days: freezeDays)));
      final todayStr = DateFormat('yyyy-MM-dd').format(now);
      // تاريخ انتهاء فترة التجميد نفسه (من اليوم) — لا يُحسب من نهاية الاشتراك،
      // وإلا خُصمت أيام اشتراك العميل المدفوع عند فك التجميد مبكراً.
      final frozenUntil = DateFormat('yyyy-MM-dd').format(todayMidnight.add(Duration(days: freezeDays)));

      final existingNotes = member['notes'] as String? ?? '';
      final cleanReason = reason.trim();
      final freezeNote = '❄️ تم تجميد الاشتراك في $todayStr لمدة $freezeDays يوم (حتى $newEndDate)${cleanReason.isNotEmpty ? ' - السبب: $cleanReason' : ''}';
      final updatedNotes = existingNotes.isEmpty ? freezeNote : '$existingNotes\n$freezeNote';

      await database.transaction((txn) async {
        // Update member
        await txn.update(
          'members',
          {
            'endDate': newEndDate,
            'status': 'مجمد',
            'notes': updatedNotes,
            'freezeDays': freezeDays,
            'frozenUntil': frozenUntil,
          },
          where: 'id = ?',
          whereArgs: [memberId],
        );

        // Update latest subscription
        await txn.rawUpdate('''
          UPDATE subscriptions 
          SET endDate = ?, status = 'مجمد'
          WHERE memberId = ? AND id = (
            SELECT MAX(id) FROM subscriptions WHERE memberId = ?
          )
        ''', [newEndDate, memberId, memberId]);
      });

      await AuditLogService(database: database).log(
        action: 'تجميد اشتراك',
        entityType: 'subscription',
        entityId: '$memberId',
        details: '${member['name'] ?? ''} — $freezeDays يوم — حتى $newEndDate${cleanReason.isNotEmpty ? ' — $cleanReason' : ''}',
      );
    } catch (e) {
      if (e is core.DatabaseException) rethrow;
      throw core.DatabaseException();
    }
  }

  @override
  Future<void> unfreezeSubscription(int memberId) async {
    try {
      final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final memberMaps = await database.query('members', where: 'id = ?', whereArgs: [memberId]);
      if (memberMaps.isEmpty) throw core.DatabaseException();
      final member = memberMaps.first;
      final existingNotes = member['notes'] as String? ?? '';
      final unfreezeNote = '☀️ تم إلغاء تجميد الاشتراك واستئنافه في $todayStr';
      final updatedNotes = existingNotes.isEmpty ? unfreezeNote : '$existingNotes\n$unfreezeNote';

      final frozenUntilStr = member['frozenUntil'] as String?;
      final currentEndDateStr = member['endDate'] as String? ?? '';
      var newEndDate = currentEndDateStr;

      // خصم الأيام المتبقية من التجميد (إن كان الفك مبكراً)
      final frozenUntil = DateTime.tryParse(frozenUntilStr ?? '');
      if (frozenUntil != null) {
        final today = DateTime.parse(todayStr);
        final remainingDays = frozenUntil.difference(today).inDays;
        if (remainingDays > 0) {
          final currentEnd = DateTime.tryParse(currentEndDateStr);
          if (currentEnd != null) {
            newEndDate = DateFormat('yyyy-MM-dd')
                .format(currentEnd.subtract(Duration(days: remainingDays)));
          }
        }
      }

      await database.transaction((txn) async {
        await txn.update(
          'members',
          {
            'status': 'نشط',
            'notes': updatedNotes,
            'endDate': newEndDate,
            'freezeDays': 0,
            'frozenUntil': null,
          },
          where: 'id = ?',
          whereArgs: [memberId],
        );

        await txn.rawUpdate('''
          UPDATE subscriptions 
          SET status = 'نشط', endDate = ?
          WHERE memberId = ? AND id = (
            SELECT MAX(id) FROM subscriptions WHERE memberId = ?
          )
        ''', [newEndDate, memberId, memberId]);
      });

      await AuditLogService(database: database).log(
        action: 'إلغاء تجميد اشتراك',
        entityType: 'subscription',
        entityId: '$memberId',
        details: '${member['name'] ?? ''} — حتى $newEndDate',
      );
    } catch (e) {
      if (e is core.DatabaseException) rethrow;
      throw core.DatabaseException();
    }
  }
}
