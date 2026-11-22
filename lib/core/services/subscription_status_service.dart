import 'dart:async';
import 'package:sqflite/sqflite.dart';
import 'package:intl/intl.dart';

class SubscriptionStatusService {
  final Database database;
  Timer? _timer;

  SubscriptionStatusService({required this.database});

  /// Checks all active members and marks those with expired subscriptions as 'منتهي'
  Future<int> updateExpiredSubscriptions() async {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    
    // Update members whose endDate is past today and status is still 'نشط'
    final count = await database.rawUpdate(
      "UPDATE members SET status = 'منتهي' WHERE endDate < ? AND status = 'نشط'",
      [today],
    );
    
    // Also update the subscriptions table
    await database.rawUpdate(
      "UPDATE subscriptions SET status = 'منتهي' WHERE endDate < ? AND status = 'نشط'",
      [today],
    );
    
    return count; // Return number of members updated
  }

  /// أوتوميشن فحص وتحديث دوري في الخلفية كل 15 دقيقة
  void startPeriodicStatusCheck({Duration interval = const Duration(minutes: 15)}) {
    _timer?.cancel();
    _timer = Timer.periodic(interval, (_) async {
      await updateExpiredSubscriptions();
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }
}
