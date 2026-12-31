import 'package:shared_preferences/shared_preferences.dart';

/// بوابة «بدء العمل اليومي»: تظهر مرة واحدة في اليوم التقويمي فقط.
///
/// الحالة محفوظة دائمًا في SharedPreferences (تنجو من إغلاق التطبيق
/// وإعادة فتحه أي عدد من المرات في نفس اليوم)، وتظهر من جديد في
/// اليوم التالي. تغيير ساعة الجهاز للخلف لا يعيد إظهارها: لا تظهر
/// إلا إذا كان اليوم الحالي بعد آخر يوم عُرضت فيه فعلًا.
class MorningBriefGate {
  static const String prefsKey = 'morning_brief_last_shown_day';

  static String dayKey(DateTime now) =>
      '${now.year.toString().padLeft(4, '0')}-'
      '${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}';

  /// قرار خالص قابل للاختبار: هل تُعرض الشاشة الآن؟
  static bool shouldShow({
    required String? lastShownDay,
    required DateTime now,
  }) {
    if (lastShownDay == null || lastShownDay.isEmpty) return true;
    final last = DateTime.tryParse(lastShownDay);
    if (last == null) return true;
    final today = DateTime(now.year, now.month, now.day);
    final lastDay = DateTime(last.year, last.month, last.day);
    // نفس اليوم: لا. ساعة الجهاز رجعت للخلف: لا (لا نعيد العرض ولا
    // نمسح الحالة). يوم جديد بعد آخر عرض: نعم.
    return today.isAfter(lastDay);
  }

  /// يفحص الحالة المحفوظة، وإن كان العرض مستحقًا يسجّل اليوم الحالي
  /// قبل العرض حتى لا يتكرر ولو أُغلق التطبيق أثناء الشاشة.
  static Future<bool> claimShowForToday({
    DateTime? now,
    SharedPreferences? prefs,
  }) async {
    final p = prefs ?? await SharedPreferences.getInstance();
    final current = now ?? DateTime.now();
    if (!shouldShow(lastShownDay: p.getString(prefsKey), now: current)) {
      return false;
    }
    await p.setString(prefsKey, dayKey(current));
    return true;
  }

  /// تسجيل عرض يدوي (زر «بدء العمل اليومي») حتى لا تظهر تلقائيًا
  /// مرة أخرى في نفس اليوم.
  static Future<void> markShownToday({
    DateTime? now,
    SharedPreferences? prefs,
  }) async {
    final p = prefs ?? await SharedPreferences.getInstance();
    final current = now ?? DateTime.now();
    final existing = p.getString(prefsKey);
    // لا نرجع بالحالة للخلف إن كانت ساعة الجهاز متأخرة عن آخر عرض.
    if (existing != null &&
        !shouldShow(lastShownDay: existing, now: current) &&
        existing.compareTo(dayKey(current)) > 0) {
      return;
    }
    await p.setString(prefsKey, dayKey(current));
  }
}
