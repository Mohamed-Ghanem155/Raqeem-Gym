import 'dart:math';
import 'package:sqflite/sqflite.dart';
import 'package:intl/intl.dart';
import 'gym_profile_service.dart';
import 'package:gym/core/utils/external_launcher.dart';

class DayPassService {
  final Database database;
  final GymProfileService? gymProfileService;

  DayPassService({required this.database, this.gymProfileService});

  /// إطلاق تذكرة دخول يومي فوري (تسجيل العضو المؤقت، الاشتراك، التحصيل في الخزينة، وإثبات الحضور)
  Future<Map<String, dynamic>> issueDayPass({
    required String visitorName,
    String? phone,
    required double price,
    String? locker,
    String? notes,
    String? paymentMethod,
    int? branchId,
  }) async {
    final now = DateTime.now();
    final today = DateFormat('yyyy-MM-dd').format(now);
    final time = DateFormat('hh:mm a').format(now);

    final cleanName = visitorName.trim().isEmpty
        ? 'زائر حر'
        : visitorName.trim();
    final cleanPhone = phone?.trim();
    final cleanLocker = locker?.trim();
    final cleanNotes = notes?.trim();

    String fullNotes = 'تذكرة دخول يومي (Day Pass)';
    if (cleanLocker != null && cleanLocker.isNotEmpty) {
      fullNotes += ' | دولاب: $cleanLocker';
    }
    if (cleanNotes != null && cleanNotes.isNotEmpty) {
      fullNotes += ' | $cleanNotes';
    }

    // كل العمليات في معاملة واحدة: لا يبقى عضو بلا اشتراك أو بلا قيد مالي
    final result = await database.transaction((txn) async {
      // كود تذكرة فريد (توقيت + عشوائية) مع إعادة المحاولة عند التارض
      final passCode = await _generateUniquePassCode(txn, now);

      // إذا كان الرقم مسجلاً لمشترك قائم → نستخدم سجله بدل تكرار العضو
      int memberId;
      var createdNewMember = false;
      if (cleanPhone != null && cleanPhone.isNotEmpty) {
        final existing = await txn.query(
          'members',
          where: 'phone = ?',
          whereArgs: [cleanPhone],
          limit: 1,
        );
        if (existing.isNotEmpty) {
          memberId = (existing.first['id'] as num).toInt();
        } else {
          memberId = await txn.insert('members', {
            'code': passCode,
            'name': cleanName,
            'phone': cleanPhone,
            'subscriptionType': 'دخول يومي',
            'startDate': today,
            'endDate': today,
            'status': 'نشط',
            'notes': fullNotes,
          });
          createdNewMember = true;
        }
      } else {
        memberId = await txn.insert('members', {
          'code': passCode,
          'name': cleanName,
          'phone': null,
          'subscriptionType': 'دخول يومي',
          'startDate': today,
          'endDate': today,
          'status': 'نشط',
          'notes': fullNotes,
        });
        createdNewMember = true;
      }

      // 2. تسجيل اشتراك تذكرة اليوم
      await txn.insert('subscriptions', {
        'memberId': memberId,
        'type': 'دخول يومي',
        'startDate': today,
        'endDate': today,
        'price': price,
        'status': 'نشط',
      });

      // 3. تحصيل المبلغ في الخزينة كإيراد
      if (price > 0) {
        await txn.insert('payments', {
          'memberId': memberId,
          'description': 'تذكرة دخول يومي - $cleanName',
          'amount': price,
          'date': today,
          'createdAt': DateTime.now().toIso8601String(),
          'paymentMethod': paymentMethod ?? 'نقدي',
          'branchId': branchId,
          'type': 'إيراد',
        });
      }

      // 4. تسجيل الحضور فوراً
      final attendanceId = await txn.insert('attendance', {
        'memberId': memberId,
        'date': today,
        'time': time,
        'branchId': branchId,
      });

      // 5. سجل مستقل لتذاكر اليوم (للتقارير) — لا يُفشل العملية إن كان الجدول غير موجود
      int? dayPassId;
      try {
        dayPassId = await txn.insert('day_passes', {
          'memberId': memberId,
          'memberName': cleanName,
          'passDate': today,
          'price': price,
          'paymentMethod': paymentMethod ?? 'نقدي',
          'notes': fullNotes,
          'branchId': branchId,
          'createdAt': DateTime.now().toIso8601String(),
        });
      } catch (_) {}

      return {
        'memberId': memberId,
        'passCode': passCode,
        'dayPassId': dayPassId,
        'attendanceId': attendanceId,
        'createdNewMember': createdNewMember,
      };
    });

    return {
      'memberId': result['memberId'],
      'passCode': result['passCode'],
      'visitorName': cleanName,
      'phone': cleanPhone,
      'price': price,
      'locker': cleanLocker,
      'date': today,
      'time': time,
      'attendanceId': result['attendanceId'],
      'dayPassId': result['dayPassId'],
      'isExistingMember': result['createdNewMember'] == false,
    };
  }

  /// يولّد كود تذكرة فريداً (توقيت + عشوائية) ويتحقق من عدم تكراره.
  Future<String> _generateUniquePassCode(Transaction txn, DateTime now) async {
    final random = Random.secure();
    for (var attempt = 0; attempt < 12; attempt++) {
      final stamp = now.millisecondsSinceEpoch.toString().padLeft(13, '0');
      final suffix = random
          .nextInt(0x10000)
          .toRadixString(16)
          .toUpperCase()
          .padLeft(4, '0');
      final code = 'PASS-${stamp.substring(stamp.length - 6)}-$suffix';
      final existing = await txn.query(
        'members',
        where: 'code = ?',
        whereArgs: [code],
        limit: 1,
      );
      if (existing.isEmpty) return code;
    }
    // حل احتياطي مضمون الفريدة
    return 'PASS-${now.microsecondsSinceEpoch}-${random.nextInt(0xFFFFFF).toRadixString(16).toUpperCase()}';
  }

  /// إرسال تفاصيل التذكرة للزائر عبر واتساب
  Future<bool> sendWhatsAppTicket({
    required String phone,
    required String visitorName,
    required String passCode,
    required double price,
    required String date,
    required String time,
    String? locker,
  }) async {
    try {
      var clean = phone.replaceAll(RegExp(r'[^0-9]'), '');
      if (clean.startsWith('0')) {
        clean = '2$clean';
      } else if (!clean.startsWith('2')) {
        clean = '2$clean';
      }

      final gymName = gymProfileService?.current.gymName ?? 'Raqeem Gym';
      final currency = gymProfileService?.current.currency ?? 'ج.م';

      final buffer = StringBuffer();
      buffer.writeln('مرحباً بك في $gymName! 🏋️‍♂️💪');
      buffer.writeln('تم تأكيد دخولك اليومي بنجاح:');
      buffer.writeln('🎟️ رقم التذكرة: $passCode');
      buffer.writeln('👤 اسم الزائر: $visitorName');
      buffer.writeln('📅 التاريخ والوقت: $date ($time)');
      buffer.writeln(
        '💰 المبلغ المدفوع: ${price.toStringAsFixed(0)} $currency',
      );
      if (locker != null && locker.isNotEmpty) {
        buffer.writeln('🔑 رقم الدولاب (Locker): $locker');
      }
      buffer.writeln('\nنتمنى لك تمريناً ممتعاً وقوياً! 🔥');

      final encoded = Uri.encodeComponent(buffer.toString());
      final url = 'https://wa.me/$clean?text=$encoded';

      await ExternalLauncher.openUrl(url);
      return true;
    } catch (_) {
      return false;
    }
  }
}
