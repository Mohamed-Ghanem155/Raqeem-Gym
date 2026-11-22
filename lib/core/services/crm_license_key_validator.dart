/// التحقق من مفاتيح ترخيص موديول CRM.
///
/// الصيغة: `CRM-XXXX-XXXX-XXXC` أو `VIP-XXXX-XXXX-XXXC`
/// حيث последний حرف (C) هو رقم تحقق (checksum) محسوب من باقي الأحرف،
/// مما يمنع تفعيل الموديول بأي مفتاح عشوائي.
class CrmLicenseKeyValidator {
  static final RegExp keyPattern = RegExp(r'^(CRM|VIP)-[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$');

  /// يحسب حرف التحقق من نص المفتاح بدون الحرف الأخير.
  static String computeCheckChar(String body) {
    var sum = 0;
    for (final code in body.codeUnits) {
      sum += code;
    }
    final mod = sum % 36;
    return String.fromCharCode(mod < 10 ? 48 + mod : 55 + (mod - 10));
  }

  /// يتحقق من صحة المفتاح (الصيغة + رقم التحقق).
  static bool isValid(String rawKey) {
    final key = rawKey.trim().toUpperCase();
    if (!keyPattern.hasMatch(key)) return false;
    final body = key.split('-').sublist(1).join();
    final withoutCheck = body.substring(0, body.length - 1);
    final checkChar = body.substring(body.length - 1);
    return checkChar == computeCheckChar(withoutCheck);
  }

  /// يبني مفتاحاً صحيحاً من جزء عشوائي (للاستخدام عند إصدار التراخيص).
  static String build(String prefix, String randomBody) {
    final upper = randomBody.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final body = upper.padRight(12, 'X').substring(0, 12);
    final check = computeCheckChar(body.substring(0, 11));
    final p = prefix.toUpperCase() == 'VIP' ? 'VIP' : 'CRM';
    return '$p-${body.substring(0, 4)}-${body.substring(4, 8)}-${body.substring(8, 11)}$check';
  }
}
