import 'package:intl/intl.dart';

/// أدوات تنسيق موحّدة للواجهة العربية (أرقام، تواريخ، عملة، عدّ).
class AppFormat {
  AppFormat._();

  static const String locale = 'ar_AE';

  /// تنسيق مبلغ مع فواصل الآلاف وثانتين عشريتين.
  static String money(double value, String currency) {
    final f = NumberFormat('#,##0.00', locale);
    return '${f.format(value)} $currency';
  }

  /// تنسيق مبلغ بدون رمز العملة.
  static String amount(double value) => NumberFormat('#,##0.00', locale).format(value);

  /// تنسيق عدد صحيح مع فواصل الآلاف.
  static String number(num value) => NumberFormat('#,##0', locale).format(value);

  /// تاريخ بصيغة يوم/شهر/سنة.
  static String date(String? isoDate) {
    if (isoDate == null || isoDate.trim().isEmpty) return '—';
    final parsed = DateTime.tryParse(isoDate.trim());
    if (parsed == null) return isoDate;
    return DateFormat('dd/MM/yyyy', locale).format(parsed);
  }

  /// تاريخ ووقت بصيغة عربية (ب meridiam عربي).
  static String dateTime(DateTime value) =>
      DateFormat('dd/MM/yyyy - hh:mm a', locale).format(value);

  /// وقت فقط بصيغة عربية (ص/م).
  static String time(DateTime value) => DateFormat('hh:mm a', locale).format(value);

  /// وقت من نص ISO/ساعة مخزّنة.
  static String timeFromIso(String? isoTime) {
    if (isoTime == null || isoTime.trim().isEmpty) return '—';
    final parsed = DateTime.tryParse(isoTime.trim());
    if (parsed != null) return time(parsed);
    return isoTime;
  }

  /// عدّ عربي سليم: 1 → «يوم واحد»، 2 → «يومان»، 3-10 → «أيام»، 11+ → «يوماً».
  static String count(int n, String singular, String plural, String dual) {
    if (n == 0) return 'لا $plural';
    if (n == 1) return '$singular واحد';
    if (n == 2) return dual;
    if (n <= 10) return '$n $plural';
    return '$n $singular';
  }

  /// «أيام/يوم» لعرض مدة (مثال: 7 → «7 أيام»، 20 → «20 يوماً»).
  static String days(int n) {
    if (n <= 0) return 'انتهى';
    if (n == 1) return 'يوم واحد';
    if (n == 2) return 'يومان';
    if (n <= 10) return '$n أيام';
    return '$n يوماً';
  }

  /// «عضو/أعضاء» مع العدد.
  static String members(int n) =>
      n == 0 ? 'لا أعضاء' : (n == 1 ? 'عضو واحد' : (n == 2 ? 'عضوان' : (n <= 10 ? '$n أعضاء' : '$n عضواً')));

  /// «عميل/عملاء» مع العدد.
  static String customers(int n) =>
      n == 0 ? 'لا عملاء' : (n == 1 ? 'عميل واحد' : (n == 2 ? 'عميلان' : (n <= 10 ? '$n عملاء' : '$n عميلاً')));
}
