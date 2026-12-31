import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import 'package:intl/intl.dart';
import 'gym_profile_service.dart';
import '../../injection_container.dart';
import 'package:gym/core/utils/external_launcher.dart';

class FollowUpAutomationService {
  final Database database;

  FollowUpAutomationService({required this.database});

  /// 1. تنبيهات انتهاء العضوية: استرجاع الأعضاء الذين تنتهي اشتراكاتهم خلال عدد معين من الأيام أو اليوم
  Future<List<Map<String, dynamic>>> getExpiringMembers({int days = 7}) async {
    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    final limitDateStr = DateFormat(
      'yyyy-MM-dd',
    ).format(now.add(Duration(days: days)));

    final results = await database.rawQuery(
      '''
      SELECT id, name, phone, code, subscriptionType, startDate, endDate, status
      FROM members
      WHERE endDate >= ? AND endDate <= ? AND status = 'نشط' AND (subscriptionType IS NULL OR subscriptionType != 'دخول يومي')
      ORDER BY endDate ASC
    ''',
      [todayStr, limitDateStr],
    );

    return results.map((m) {
      final endDate = m['endDate'] as String;
      final daysDiff = DateTime.parse(
        endDate,
      ).difference(DateTime(now.year, now.month, now.day)).inDays;
      return {...m, 'remainingDays': daysDiff, 'isToday': daysDiff == 0};
    }).toList();
  }

  /// 2. متابعة المدفوعات والاشتراكات المنتهية: استرجاع الأعضاء الذين انتهت عضويتهم ولم يقوموا بالتجديد
  Future<List<Map<String, dynamic>>> getExpiredMembers({int limit = 20}) async {
    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);

    final results = await database.rawQuery(
      '''
      SELECT id, name, phone, code, subscriptionType, startDate, endDate, status
      FROM members
      WHERE (endDate < ? OR status = 'منتهي')
        AND (subscriptionType IS NULL OR subscriptionType != 'دخول يومي')
      ORDER BY endDate DESC
      LIMIT ?
    ''',
      [todayStr, limit],
    );

    return results.map((m) {
      final endDate = m['endDate'] as String;
      int daysSinceExpiry = 0;
      try {
        daysSinceExpiry = DateTime(
          now.year,
          now.month,
          now.day,
        ).difference(DateTime.parse(endDate)).inDays;
      } catch (_) {}
      return {
        ...m,
        'daysSinceExpiry': daysSinceExpiry > 0 ? daysSinceExpiry : 0,
      };
    }).toList();
  }

  /// 2.1 زوار التذاكر اليومية كفرص تسويقية للتحويل لاشتراكات كاملة (Day Pass Leads)
  Future<List<Map<String, dynamic>>> getDayPassLeads({int limit = 50}) async {
    final results = await database.rawQuery(
      '''
      SELECT m.id, m.name, m.phone, m.code, m.startDate, m.notes
      FROM members m
      WHERE m.subscriptionType = 'دخول يومي' OR m.notes LIKE '%تذكرة دخول يومي%'
      ORDER BY m.id DESC
      LIMIT ?
    ''',
      [limit],
    );
    return results;
  }

  /// 3. متابعة العملاء المنقطعين (غياب أكثر من 7 أيام): لتعزيز الاحتفاظ بالمشتركين
  Future<List<Map<String, dynamic>>> getInactiveMembers({
    int absentDays = 7,
  }) async {
    final now = DateTime.now();
    final cutoffDate = DateFormat(
      'yyyy-MM-dd',
    ).format(now.subtract(Duration(days: absentDays)));

    final results = await database.rawQuery(
      '''
      SELECT m.id, m.name, m.phone, m.code, m.subscriptionType, m.startDate, m.endDate, m.status,
             MAX(a.date) as lastAttendanceDate
      FROM members m
      LEFT JOIN attendance a ON m.id = a.memberId
      WHERE m.status = 'نشط'
        AND (m.subscriptionType IS NULL OR m.subscriptionType != 'دخول يومي')
        AND m.startDate <= ?
      GROUP BY m.id
      HAVING lastAttendanceDate IS NULL OR lastAttendanceDate <= ?
      ORDER BY lastAttendanceDate ASC
      LIMIT 20
    ''',
      [cutoffDate, cutoffDate],
    );

    return results.map((m) {
      // الغياب من آخر حضور فعلي، أو من تاريخ إنشاء العضوية لو لم يحضر أبدًا.
      final lastDate =
          m['lastAttendanceDate'] as String? ?? m['startDate'] as String?;
      int absentCount = absentDays;
      if (lastDate != null) {
        try {
          absentCount = DateTime(
            now.year,
            now.month,
            now.day,
          ).difference(DateTime.parse(lastDate)).inDays;
        } catch (_) {}
      }
      return {...m, 'absentDays': absentCount};
    }).toList();
  }

  /// 4. إحصائيات التنبيهات المجمعة لمركز الإشعارات والداشبورد
  Future<Map<String, int>> getAutomationCounters() async {
    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    final weekStr = DateFormat(
      'yyyy-MM-dd',
    ).format(now.add(const Duration(days: 7)));

    // ينتهي اليوم
    final todayRes = await database.rawQuery(
      "SELECT COUNT(*) as count FROM members WHERE endDate = ? AND status = 'نشط' AND (subscriptionType IS NULL OR subscriptionType != 'دخول يومي')",
      [todayStr],
    );
    final expiringToday = Sqflite.firstIntValue(todayRes) ?? 0;

    // ينتهي هذا الأسبوع
    final weekRes = await database.rawQuery(
      "SELECT COUNT(*) as count FROM members WHERE endDate > ? AND endDate <= ? AND status = 'نشط' AND (subscriptionType IS NULL OR subscriptionType != 'دخول يومي')",
      [todayStr, weekStr],
    );
    final expiringThisWeek = Sqflite.firstIntValue(weekRes) ?? 0;

    // منتهي (بدون اشتراك نشط وبدون تذاكر دخول يومي)
    final expiredRes = await database.rawQuery(
      """SELECT COUNT(*) as count FROM members m
         WHERE (m.status = 'منتهي' OR (m.endDate IS NOT NULL AND m.endDate < ?))
           AND (m.subscriptionType IS NULL OR m.subscriptionType != 'دخول يومي')
           AND NOT EXISTS (
             SELECT 1 FROM subscriptions s
             WHERE s.memberId = m.id AND s.status = 'نشط'
           )""",
      [todayStr],
    );
    final expired = Sqflite.firstIntValue(expiredRes) ?? 0;

    // منقطع عن التمرين (لم يحضر منذ 7 أيام)
    final cutoffDate = DateFormat(
      'yyyy-MM-dd',
    ).format(now.subtract(const Duration(days: 7)));
    final inactiveRes = await database.rawQuery(
      '''
      SELECT COUNT(*) as count FROM (
        SELECT m.id, MAX(a.date) as lastAttendanceDate
        FROM members m
        LEFT JOIN attendance a ON m.id = a.memberId
        WHERE m.status = 'نشط' AND (m.subscriptionType IS NULL OR m.subscriptionType != 'دخول يومي')
        GROUP BY m.id
        HAVING (lastAttendanceDate IS NOT NULL AND lastAttendanceDate <= ?)
            OR (lastAttendanceDate IS NULL AND m.startDate <= ?)
      )
    ''',
      [cutoffDate, cutoffDate],
    );
    final inactive = Sqflite.firstIntValue(inactiveRes) ?? 0;

    return {
      'expiringToday': expiringToday,
      'expiringThisWeek': expiringThisWeek,
      'expired': expired,
      'inactive': inactive,
      'totalAlerts': expiringToday + expiringThisWeek + expired + inactive,
    };
  }

  /// 5. توليد وإرسال رسالة واتساب آلية للمشترك
  String generateReminderMessage({
    required String memberName,
    required String endDate,
    required String type, // 'expiring', 'expired', 'absent'
    int? days,
  }) {
    final gymName = sl<GymProfileService>().current.gymName;
    final signOff = '\n\nتحياتنا، إدارة $gymName 🏋️‍♂️💪';

    if (type == 'expiring') {
      if (days == 0) {
        return 'مرحباً كابتن $memberName 🏋️‍♂️\nنود تذكيرك بأن اشتراكك في $gymName ينتهي *اليوم*. برجاء التجديد للاستمرار في تدريبك والحفاظ على فورمتك!$signOff';
      }
      return 'مرحباً كابتن $memberName 🏋️‍♂️\nنود تذكيرك بأن اشتراكك في $gymName سينتهي خلال $days أيام (بتاريخ $endDate).\nمنتظرينك لتجديد الاشتراك ومواصلة التقدم!$signOff';
    } else if (type == 'expired') {
      return 'مرحباً كابتن $memberName 🏋️‍♂️\nاشتراكك في $gymName انتهى بتاريخ $endDate.\nمنتظرين تنورنا لتجديد الاشتراك واستكمال خطتك التدريبية، صحتك وفورمتك تهمنا!$signOff';
    } else if (type == 'absent') {
      return 'عاش يا كابتن $memberName 💪🏋️‍♂️\nلاحظنا غيابك عن التمرين في $gymName منذ $days يوم، وحشتنا وعايزين نطمن عليك.\nمستنيين عودتك بقوة لتكسر الأوزان!$signOff';
    }
    return 'مرحباً كابتن $memberName، تحياتنا من إدارة $gymName! 💪';
  }

  /// 6. فتح واتساب مباشرة مع حفظ في الحافظة
  Future<void> sendWhatsApp({
    required String? rawPhone,
    required String message,
  }) async {
    // 1. نسخ الرسالة أولاً للحافظة لضمان توفرها للمستخدم
    await Clipboard.setData(ClipboardData(text: message));

    if (rawPhone == null || rawPhone.trim().isEmpty) return;

    // تنظيف رقم الهاتف وإضافة مفتاح الدولة (افتراضياً مصر 20 إن بدأ بـ 01)
    String phone = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (phone.startsWith('01')) {
      phone = '2$phone';
    }

    final encodedMsg = Uri.encodeComponent(message);
    final url = 'https://wa.me/$phone?text=$encodedMsg';

    await ExternalLauncher.openUrl(url);
  }

  /// 7. أوتوميشن التجديد السريع بنقرة واحدة (Quick 1-Click Renewal)
  Future<void> quickRenewSubscription({
    required int memberId,
    required String memberName,
    required String subscriptionType,
    required double price,
    String paymentMethod = 'نقدي',
  }) async {
    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);

    // حساب المدة
    int days = 30;
    if (subscriptionType == '3 شهور') {
      days = 90;
    } else if (subscriptionType == '6 شهور') {
      days = 180;
    } else if (subscriptionType == 'سنة') {
      days = 365;
    }

    // حساب تاريخ البداية والنهاية: إن كان الاشتراك سارياً، نمدد من تاريخ انتهائه السابق
    final memberQuery = await database.query(
      'members',
      where: 'id = ?',
      whereArgs: [memberId],
    );
    DateTime baseDate = now;
    if (memberQuery.isNotEmpty) {
      final currentEndDateStr = memberQuery.first['endDate'] as String?;
      if (currentEndDateStr != null) {
        try {
          final currentEnd = DateTime.parse(currentEndDateStr);
          if (currentEnd.isAfter(now)) {
            baseDate = currentEnd;
          }
        } catch (_) {}
      }
    }

    final newEndDate = DateFormat(
      'yyyy-MM-dd',
    ).format(baseDate.add(Duration(days: days)));

    // 1. تسجيل في جدول الاشتراكات + إغلاق الاشتراك السابق (معاملة ذرية)
    final createdAt = DateTime.now().toIso8601String();
    await database.transaction((txn) async {
      await txn.rawUpdate(
        "UPDATE subscriptions SET status = 'منتهي' WHERE memberId = ? AND status = 'نشط'",
        [memberId],
      );

      await txn.insert('subscriptions', {
        'memberId': memberId,
        'type': subscriptionType,
        'startDate': todayStr,
        'endDate': newEndDate,
        'price': price,
        'status': 'نشط',
      });

      // 2. تسجيل إيراد في الخزينة
      await txn.insert('payments', {
        'memberId': memberId,
        'description': 'تجديد اشتراك سريع ($subscriptionType) - $memberName',
        'amount': price,
        'date': todayStr,
        'createdAt': createdAt,
        'paymentMethod': paymentMethod,
        'type': 'إيراد',
      });

      // 3. تحديث جدول الأعضاء (دون المساس بتاريخ الانضمام)
      await txn.update(
        'members',
        {
          'subscriptionType': subscriptionType,
          'endDate': newEndDate,
          'status': 'نشط',
          'freezeDays': 0,
          'frozenUntil': null,
        },
        where: 'id = ?',
        whereArgs: [memberId],
      );
    });
  }

  /// 8. بيانات الملخص الصباحي الذكي عند الإقلاع
  Future<MorningBriefData> getMorningBriefData() async {
    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    final yesterdayStr = DateFormat(
      'yyyy-MM-dd',
    ).format(now.subtract(const Duration(days: 1)));
    final next2DaysStr = DateFormat(
      'yyyy-MM-dd',
    ).format(now.add(const Duration(days: 2)));

    // 1. Expiring Today
    final expiringTodayRes = await database.rawQuery(
      "SELECT COUNT(*) as count FROM members WHERE endDate = ? AND status = 'نشط' AND (subscriptionType IS NULL OR subscriptionType != 'دخول يومي')",
      [todayStr],
    );
    final expiringToday = Sqflite.firstIntValue(expiringTodayRes) ?? 0;

    // 2. Expiring in 48 hours
    final expiringSoonRes = await database.rawQuery(
      "SELECT COUNT(*) as count FROM members WHERE endDate > ? AND endDate <= ? AND status = 'نشط' AND (subscriptionType IS NULL OR subscriptionType != 'دخول يومي')",
      [todayStr, next2DaysStr],
    );
    final expiringSoon = Sqflite.firstIntValue(expiringSoonRes) ?? 0;

    // 3. Expired
    final expiredRes = await database.rawQuery(
      "SELECT COUNT(*) as count FROM members WHERE (endDate < ? OR status = 'منتهي') AND (subscriptionType IS NULL OR subscriptionType != 'دخول يومي')",
      [todayStr],
    );
    final expiredCount = Sqflite.firstIntValue(expiredRes) ?? 0;

    // 4. Inactive 7+ days
    final cutoffDate = DateFormat(
      'yyyy-MM-dd',
    ).format(now.subtract(const Duration(days: 7)));
    final inactiveRes = await database.rawQuery(
      '''
      SELECT COUNT(*) as count FROM (
        SELECT m.id, MAX(a.date) as lastAttendanceDate
        FROM members m
        LEFT JOIN attendance a ON m.id = a.memberId
        WHERE m.status = 'نشط'
          AND (m.subscriptionType IS NULL OR m.subscriptionType != 'دخول يومي')
        GROUP BY m.id
        HAVING (lastAttendanceDate IS NOT NULL AND lastAttendanceDate <= ?)
            OR (lastAttendanceDate IS NULL AND m.startDate <= ?)
      )
    ''',
      [cutoffDate, cutoffDate],
    );
    final inactiveCount = Sqflite.firstIntValue(inactiveRes) ?? 0;

    // 5. Yesterday's Income
    final yesterdayIncomeRes = await database.rawQuery(
      "SELECT SUM(amount) as total FROM payments WHERE (date = ? OR date LIKE ?) AND type = 'إيراد'",
      [yesterdayStr, '$yesterdayStr%'],
    );
    final yesterdayIncome =
        (yesterdayIncomeRes.first['total'] as num?)?.toDouble() ?? 0.0;

    // 6. Today's Income
    final todayIncomeRes = await database.rawQuery(
      "SELECT SUM(amount) as total FROM payments WHERE (date = ? OR date LIKE ?) AND type = 'إيراد'",
      [todayStr, '$todayStr%'],
    );
    final todayIncome =
        (todayIncomeRes.first['total'] as num?)?.toDouble() ?? 0.0;

    // 7. Today's Attendance
    final todayAttendanceRes = await database.rawQuery(
      "SELECT COUNT(*) as count FROM attendance WHERE date = ?",
      [todayStr],
    );
    final todayAttendance = Sqflite.firstIntValue(todayAttendanceRes) ?? 0;

    // 8. Urgent Focus Members (up to 4 members)
    final urgentMembersRes = await database.rawQuery(
      '''
      SELECT id, name, phone, code, subscriptionType, endDate, status
      FROM members
      WHERE (endDate >= ? AND endDate <= ? AND status = 'نشط')
         OR (status = 'منتهي' OR endDate < ?)
      ORDER BY 
        CASE 
          WHEN endDate = ? THEN 1
          WHEN endDate < ? THEN 2
          ELSE 3
        END,
        endDate ASC
      LIMIT 4
    ''',
      [todayStr, next2DaysStr, todayStr, todayStr, todayStr],
    );

    return MorningBriefData(
      expiringToday: expiringToday,
      expiringSoon: expiringSoon,
      expiredCount: expiredCount,
      inactiveCount: inactiveCount,
      yesterdayIncome: yesterdayIncome,
      todayIncome: todayIncome,
      todayAttendance: todayAttendance,
      urgentMembers: urgentMembersRes,
    );
  }
}

class MorningBriefData {
  final int expiringToday;
  final int expiringSoon;
  final int expiredCount;
  final int inactiveCount;
  final double yesterdayIncome;
  final double todayIncome;
  final int todayAttendance;
  final List<Map<String, dynamic>> urgentMembers;

  const MorningBriefData({
    required this.expiringToday,
    required this.expiringSoon,
    required this.expiredCount,
    required this.inactiveCount,
    required this.yesterdayIncome,
    required this.todayIncome,
    required this.todayAttendance,
    required this.urgentMembers,
  });
}
