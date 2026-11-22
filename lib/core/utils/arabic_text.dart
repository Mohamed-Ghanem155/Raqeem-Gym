/// تشكيل الحروف العربية (Contextual Forms) قبل إدراجها في ملفات PDF.
///
/// السبب: خط TrueType يعرض الحروف حسبlymбли الس主动性 (منفصلة/أول/وسط/آخر)،
/// وخطوط PDF لا تنفّذ التشكيل تلقائياً، لذا نحوّل الحروف إلى صورها السياقية
/// (Unicode Arabic Presentation Forms-B) قبل الطباعة.
class ArabicText {
  /// جدول الأشكال: [منفصلة، أخيرة، أولية، وسطية] (null = لا يوجد شكل INITIAL/MEDIAL)
  static const Map<int, List<int?>> _forms = {
    0x0621: [0xFE80, null, null, null], // ء
    0x0622: [0xFE81, 0xFE82, null, null], // آ
    0x0623: [0xFE83, 0xFE84, null, null], // أ
    0x0624: [0xFE85, 0xFE86, null, null], // ؤ
    0x0625: [0xFE87, 0xFE88, null, null], // إ
    0x0626: [0xFE89, 0xFE8A, 0xFE8B, 0xFE8C], // ئ
    0x0627: [0xFE8D, 0xFE8E, null, null], // ا
    0x0628: [0xFE8F, 0xFE90, 0xFE91, 0xFE92], // ب
    0x0629: [0xFE93, 0xFE94, null, null], // ة
    0x062A: [0xFE95, 0xFE96, 0xFE97, 0xFE98], // ت
    0x062B: [0xFE99, 0xFE9A, 0xFE9B, 0xFE9C], // ث
    0x062C: [0xFE9D, 0xFE9E, 0xFE9F, 0xFEA0], // ج
    0x062D: [0xFEA1, 0xFEA2, 0xFEA3, 0xFEA4], // ح
    0x062E: [0xFEA5, 0xFEA6, 0xFEA7, 0xFEA8], // خ
    0x062F: [0xFEA9, 0xFEAA, null, null], // د
    0x0630: [0xFEAB, 0xFEAC, null, null], // ذ
    0x0631: [0xFEAD, 0xFEAE, null, null], // ر
    0x0632: [0xFEAF, 0xFEB0, null, null], // ز
    0x0633: [0xFEB1, 0xFEB2, 0xFEB3, 0xFEB4], // س
    0x0634: [0xFEB5, 0xFEB6, 0xFEB7, 0xFEB8], // ش
    0x0635: [0xFEB9, 0xFEBA, 0xFEBB, 0xFEBC], // ص
    0x0636: [0xFEBD, 0xFEBE, 0xFEBF, 0xFEC0], // ض
    0x0637: [0xFEC1, 0xFEC2, 0xFEC3, 0xFEC4], // ط
    0x0638: [0xFEC5, 0xFEC6, 0xFEC7, 0xFEC8], // ظ
    0x0639: [0xFEC9, 0xFECA, 0xFECB, 0xFECC], // ع
    0x063A: [0xFECD, 0xFECE, 0xFECF, 0xFED0], // غ
    0x0641: [0xFED1, 0xFED2, 0xFED3, 0xFED4], // ف
    0x0642: [0xFED5, 0xFED6, 0xFED7, 0xFED8], // ق
    0x0643: [0xFED9, 0xFEDA, 0xFEDB, 0xFEDC], // ك
    0x0644: [0xFEDD, 0xFEDE, 0xFEDF, 0xFEE0], // ل
    0x0645: [0xFEE1, 0xFEE2, 0xFEE3, 0xFEE4], // م
    0x0646: [0xFEE5, 0xFEE6, 0xFEE7, 0xFEE8], // ن
    0x0647: [0xFEE9, 0xFEEA, 0xFEEB, 0xFEEC], // ه
    0x0648: [0xFEED, 0xFEEE, null, null], // و
    0x0649: [0xFEEF, 0xFEF0, null, null], // ى
    0x064A: [0xFEF1, 0xFEF2, 0xFEF3, 0xFEF4], // ي
    0x0671: [0xFB50, 0xFB51, null, null], // ٱ
    0x0679: [0xFB66, 0xFB67, 0xFB68, 0xFB69], // ٹ
    0x067E: [0xFB56, 0xFB57, 0xFB58, 0xFB59], // پ
    0x0686: [0xFB7A, 0xFB7B, 0xFB7C, 0xFB7D], // چ
    0x0688: [0xFB88, 0xFB89, null, null], // ڈ
    0x0691: [0xFB8C, 0xFB8D, null, null], // ڑ
    0x0698: [0xFB8A, 0xFB8B, null, null], // ژ
    0x06A4: [0xFB6A, 0xFB6B, 0xFB6C, 0xFB6D], // ڤ
    0x06AF: [0xFB92, 0xFB93, 0xFB94, 0xFB95], // گ
    0x06BA: [0xFB9E, 0xFB9F, null, null], // ں
    0x06BE: [0xFBAA, 0xFBAB, 0xFBAC, 0xFBAD], // ھ
    0x06CC: [0xFBFC, 0xFBFD, 0xFBFE, 0xFBFF], // ی
    0x06D2: [0xFBAE, 0xFBAF, null, null], // ے
  };

  /// لام + ألف: [منفصل، نهائي]
  static const Map<int, List<int>> _lamAlef = {
    0x0622: [0xFEF5, 0xFEF6], // آ
    0x0623: [0xFEF7, 0xFEF8], // أ
    0x0625: [0xFEF9, 0xFEFA], // إ
    0x0627: [0xFEFB, 0xFEFC], // ا
  };

  /// حروف لا تتصل بما بعدها (Right-joining فقط).
  static const Set<int> _nonJoiningFollowing = {
    0x0621, 0x0622, 0x0623, 0x0624, 0x0625, 0x0627, 0x0629, //
    0x062F, 0x0630, 0x0631, 0x0632, 0x0648, 0x0649, 0x0688, 0x0691, 0x0698,
  };

  /// تشكيل نص عربي (يترك الأرقام والرموز كما هي).
  static String shape(String input) {
    if (input.isEmpty) return input;

    final units = input.runes.toList();
    final result = <int>[];

    for (var i = 0; i < units.length; i++) {
      final code = units[i];

      // لام + ألف → رباط
      if (code == 0x0644 && i + 1 < units.length && _lamAlef.containsKey(units[i + 1])) {
        final connectsBack = i > 0 && _joinsForward(units[i - 1]);
        final lig = _lamAlef[units[i + 1]]!;
        result.add(connectsBack ? lig[1] : lig[0]);
        i++; // تخطي الألف
        continue;
      }

      final forms = _forms[code];
      if (forms == null) {
        result.add(code);
        continue;
      }

      final connectsBack = i > 0 && _joinsForward(units[i - 1]);
      var connectsForward = false;
      if (i + 1 < units.length) {
        final next = units[i + 1];
        connectsForward = _forms.containsKey(next) && !_nonJoiningFollowing.contains(next);
      }

      int? shape;
      if (connectsBack && connectsForward) {
        shape = forms[3] ?? forms[1] ?? forms[0];
      } else if (connectsBack) {
        shape = forms[1] ?? forms[0];
      } else if (connectsForward) {
        shape = forms[2] ?? forms[0];
      } else {
        shape = forms[0];
      }
      result.add(shape ?? code);
    }

    return String.fromCharCodes(result);
  }

  /// هل يستطيع الحرف الاتصال بما بعده؟
  static bool _joinsForward(int code) {
    if (!_forms.containsKey(code)) return false;
    return !_nonJoiningFollowing.contains(code);
  }

  /// هل يحتوي النص على حروف عربية؟
  static bool containsArabic(String input) {
    for (final r in input.runes) {
      if (r >= 0x0600 && r <= 0x06FF) return true;
    }
    return false;
  }
}
