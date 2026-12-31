import 'package:sqflite/sqflite.dart';
import '../../../../core/error/exceptions.dart' as core;
import '../../../../core/services/audit_log_service.dart';
import '../../../../core/services/branch_scope_service.dart';
import '../models/payment_model.dart';

abstract class PaymentsLocalDataSource {
  Future<List<PaymentModel>> getPayments();
  Future<void> addPayment(PaymentModel payment);
  Future<void> deletePayment(int id);
}

class PaymentsLocalDataSourceImpl implements PaymentsLocalDataSource {
  final Database database;

  PaymentsLocalDataSourceImpl({required this.database});

  @override
  Future<List<PaymentModel>> getPayments() async {
    try {
      final branchId =
          await BranchScopeService(database: database).activeBranchId();
      final List<Map<String, dynamic>> maps = await database.query(
        'payments',
        where: branchId == null ? null : '(branchId IS NULL OR branchId = ?)',
        whereArgs: branchId == null ? null : [branchId],
        orderBy: 'id DESC', // Latest first
      );

      return maps.map((map) => PaymentModel.fromJson(map)).toList();
    } catch (e) {
      throw core.DatabaseException();
    }
  }

  @override
  Future<void> addPayment(PaymentModel payment) async {
    try {
      final data = payment.toJson()..remove('id');
      data['branchId'] ??=
          await BranchScopeService(database: database).activeBranchId();
      await database.insert(
        'payments',
        data,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      throw core.DatabaseException();
    }
  }

  @override
  Future<void> deletePayment(int id) async {
    try {
      final rows = await database.query('payments', where: 'id = ?', whereArgs: [id], limit: 1);
      final desc = rows.isNotEmpty ? (rows.first['description'] as String?) : null;
      await database.delete('payments', where: 'id = ?', whereArgs: [id]);
      try {
        await AuditLogService(database: database).log(
          action: 'حذف دفعة',
          entityType: 'payment',
          entityId: '$id',
          details: desc,
        );
      } catch (_) {}
    } catch (e) {
      throw core.DatabaseException();
    }
  }
}
