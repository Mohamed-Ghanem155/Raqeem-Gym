/// تحقق موحّد من مدخلات المشغّل ورسائل عربية بسيطة.
///
/// كل دالة ترجع `null` لو القيمة سليمة، أو رسالة عربية واضحة لو غلط.
/// الحقول الاختيارية الفارغة سليمة (لا نمنع الحفظ بسبب حقل اختياري).
class InputValidators {
  InputValidators._();

  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');

  /// بريد إلكتروني اختياري: فارغ مقبول، ومكتوب لازم يكون بصيغة صحيحة.
  static String? emailError(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return null;
    if (!_emailPattern.hasMatch(v)) {
      return 'البريد الإلكتروني غير صحيح — اكتبه بصيغة name@example.com أو اتركه فارغًا';
    }
    return null;
  }

  /// هاتف اختياري: أرقام فقط (يسمح بـ + في الأول ومسافات/شرطات)،
  /// وعدد الأرقام من 10 إلى 15.
  static String? phoneError(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return null;
    final digits = v.replaceAll(RegExp(r'[\s\-()]'), '');
    if (!RegExp(r'^\+?\d+$').hasMatch(digits)) {
      return 'رقم الهاتف يجب أن يكون أرقامًا فقط';
    }
    final count = digits.replaceAll('+', '').length;
    if (count < 10 || count > 15) {
      return 'رقم الهاتف يجب أن يكون من 10 إلى 15 رقمًا';
    }
    return null;
  }

  /// رمز PIN: 4 أرقام بالضبط، بلا حروف.
  static String? pinError(String? value) {
    final v = (value ?? '').trim();
    if (!RegExp(r'^\d{4}$').hasMatch(v)) {
      return 'رمز PIN يجب أن يكون 4 أرقام فقط';
    }
    return null;
  }

  static bool _isIpv4(String host) {
    final parts = host.split('.');
    if (parts.length != 4) return false;
    for (final part in parts) {
      if (!RegExp(r'^\d{1,3}$').hasMatch(part)) return false;
      final n = int.parse(part);
      if (n > 255) return false;
    }
    return true;
  }

  static bool _isHostname(String host) {
    if (host == 'localhost') return true;
    // اسم مضيف حقيقي فيه نقطة وامتداد حروف (printer.local) —
    // كلمة واحدة مثل badhost ليست عنوان طابعة شبكة صالحًا عندنا.
    if (!host.contains('.')) return false;
    final labels = host.split('.');
    if (labels.any((l) => l.isEmpty || l.length > 63)) return false;
    if (!RegExp(r'^[a-zA-Z]{2,}$').hasMatch(labels.last)) return false;
    return labels.every(
      (l) => RegExp(r'^[a-zA-Z0-9]([a-zA-Z0-9\-]*[a-zA-Z0-9])?$').hasMatch(l),
    );
  }

  /// عنوان طابعة شبكة اختياري: فارغ = طابعة محلية.
  /// الصيغة المقبولة: `192.168.1.50` أو `192.168.1.50:9100`
  /// أو `printer.local:9100`.
  static String? networkPrinterError(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return null;
    final parts = v.split(':');
    if (parts.length > 2) {
      return 'عنوان الطابعة غير صحيح — اكتبه مثل 192.168.1.50:9100';
    }
    final host = parts.first.trim();
    if (!_isIpv4(host) && !_isHostname(host)) {
      return 'عنوان الطابعة غير صحيح — اكتب عنوان IP أو اسم مضيف كامل مثل 192.168.1.50:9100';
    }
    if (parts.length == 2) {
      final port = int.tryParse(parts[1].trim());
      if (port == null || port < 1 || port > 65535) {
        return 'منفذ الطابعة غير صحيح — المنفذ المعتاد 9100';
      }
    }
    return null;
  }

  /// يوحّد عنوان طابعة الشبكة بصيغة host:port (المنفذ الافتراضي 9100).
  static String normalizeNetworkPrinter(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return '';
    return v.contains(':') ? v : '$v:9100';
  }

  /// مبلغ مدفوع: رقم أكبر من صفر (بالقرش، لا تقريب).
  static String? positiveAmountError(String? value, {String label = 'المبلغ'}) {
    final raw = value?.trim() ?? '';
    if (raw.isEmpty) return 'مطلوب إدخال $label';
    final amount = double.tryParse(raw);
    if (amount == null || !amount.isFinite || amount <= 0) {
      return 'أدخل $label صحيحًا أكبر من صفر';
    }
    return null;
  }

  /// قيمة رقمية داخل نطاق معقول (طول/وزن/قياسات). فارغ اختياري = مقبول.
  static String? rangeError(
    String? value, {
    required String label,
    required double min,
    required double max,
    required String unit,
    bool requiredField = false,
  }) {
    final raw = value?.trim() ?? '';
    if (raw.isEmpty) {
      return requiredField ? 'مطلوب إدخال $label' : null;
    }
    final parsed = double.tryParse(raw);
    if (parsed == null || !parsed.isFinite || parsed < min || parsed > max) {
      return 'أدخل $label صحيحًا بين ${_fmtNum(min)} و${_fmtNum(max)} $unit';
    }
    return null;
  }

  static String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  /// يحوّل أي خطأ خام (DBus/FormatException/Exception إنجليزي) إلى
  /// رسالة عربية مفهومة للمشغّل، بلا تسريب نص تقني خام.
  static String friendlyError(Object? error, {required String fallback}) {
    final raw = error?.toString() ?? '';
    final lower = raw.toLowerCase();
    if (lower.contains('dbus') ||
        lower.contains('portal') ||
        lower.contains('filechooser') ||
        lower.contains('file_picker') ||
        lower.contains('filepicker')) {
      return 'تعذّر فتح نافذة اختيار الملف على هذا الجهاز — '
          'استخدم المسار البديل داخل التطبيق (سجل النسخ المحفوظة أو التصدير التلقائي لمجلد المستندات)';
    }
    if (error is FormatException || lower.contains('formatexception')) {
      return fallback;
    }
    // رسالة عربية جاهزة من الخدمة: اعرضها كما هي بعد نزع أي بادئة/ذيل
    // تقني إنجليزي (Exception / Invalid argument(s) من ArgumentError).
    if (error is ArgumentError) {
      final message = '${error.message ?? ''}'.trim();
      if (RegExp(r'[\u0600-\u06FF]').hasMatch(message)) return message;
      return fallback;
    }
    final cleaned = raw
        .replaceFirst(
          RegExp(
            r'^(Exception|StateError|ArgumentError|Invalid argument\(s\)):\s*',
            caseSensitive: false,
          ),
          '',
        )
        .replaceFirst(
          RegExp(r'\s*\(invalid argument\(s\)\)\s*$', caseSensitive: false),
          '',
        )
        .trim();
    if (RegExp(r'[\u0600-\u06FF]').hasMatch(cleaned) &&
        !cleaned.contains('Exception')) {
      return cleaned;
    }
    return fallback;
  }
}
