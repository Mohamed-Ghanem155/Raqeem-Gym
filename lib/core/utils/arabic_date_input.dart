/// قراءة تاريخ مكتوب يدويًا بأرقام إنجليزية (0-9) أو عربية (٠-٩)
/// أو فارسية (۰-۹). منتقي التاريخ المدمج بلغة عربية كان يرفض
/// الأرقام الإنجليزية بـ«التنسيق غير صالح»، فالإدخال اليدوي هنا
/// يقبل الكل. الصيغ المقبولة: 2026-12-23 أو 23/12/2026 أو 23-12-2026.
DateTime? parseManualDate(String input) {
  final normalized = String.fromCharCodes(
    input.trim().runes.map((r) {
      if (r >= 0x660 && r <= 0x669) return 0x30 + (r - 0x660); // ٠-٩
      if (r >= 0x6F0 && r <= 0x6F9) return 0x30 + (r - 0x6F0); // ۰-۹
      return r;
    }),
  );
  final parts = normalized.split(RegExp(r'[-/]'));
  if (parts.length != 3) return null;
  final nums = parts.map(int.tryParse).toList();
  if (nums.any((n) => n == null)) return null;
  int year, month, day;
  if (parts[0].length == 4) {
    year = nums[0]!;
    month = nums[1]!;
    day = nums[2]!;
  } else {
    day = nums[0]!;
    month = nums[1]!;
    year = nums[2]!;
    if (year < 100) year += 2000;
  }
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final date = DateTime(year, month, day);
  // DateTime يرحّل الفائض (31 فبراير → مارس)؛ نرفض ما لا يطابق الإدخال.
  if (date.year != year || date.month != month || date.day != day) {
    return null;
  }
  return date;
}
