/// فلوس POS لحد القرش: تحويل إدخال الكاشير وتقريب صريح لأقرب قرش.
///
/// القاعدة: مفيش تحويل صامت. النص الغلط يرجع برسالة عربي بسيطة،
/// والمبلغ اللي فيه أكتر من قرشين (3 خانات عشرية) يترفض بدل ما يتقرب
/// من ورا الكاشير.
class PosMoney {
  PosMoney._();

  /// تقريب لأقرب قرش (خانتين عشريتين) — للعمليات الحسابية الداخلية بس،
  /// مش لإدخال الكاشير (ده بيترفض لو فيه أكتر من قرشين).
  static double round(double value) => (value * 100).round() / 100;

  static String format(double value) => round(value).toStringAsFixed(2);

  /// مبلغ بإشارة واحدة صحيحة وبالقرش: «+ 15.50» / «- 10.00» / «0.00».
  /// (قبل كده الهامش السالب كان بيظهر «+ -10.0» بإشارتين.)
  static String signed(double value) {
    final v = round(value);
    if (v > 0) return '+ ${format(v)}';
    if (v < 0) return '- ${format(-v)}';
    return format(0);
  }

  /// هل المبلغ مظبوط لحد القرش؟
  static bool isExact(double value) =>
      value.isFinite && (value - round(value)).abs() < 0.0000001;

  /// تحويل نص الكاشير لمبلغ. يقبل الأرقام العربية (٣٠٠٫٥٠) والفاصلة
  /// العشرية (300,50). الفارغ يرجع [PosMoneyParse.isEmpty] من غير قيمة —
  /// اللي بيستدعي هو اللي يقرر معناه ويعرضه للكاشير صراحة.
  static PosMoneyParse parse(String raw) {
    var text = raw.trim();
    if (text.isEmpty) return const PosMoneyParse.empty();

    // أرقام عربية مشرقية ومغربية → لاتينية، وفواصل عشرية عربية → نقطة.
    const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
    const easternDigits = '۰۱۲۳۴۵۶۷۸۹';
    final buffer = StringBuffer();
    for (final ch in text.split('')) {
      final a = arabicDigits.indexOf(ch);
      final e = easternDigits.indexOf(ch);
      if (a >= 0) {
        buffer.write(a);
      } else if (e >= 0) {
        buffer.write(e);
      } else if (ch == '٫' || ch == ',') {
        buffer.write('.');
      } else if (ch == '٬' || ch == ' ' || ch == '_') {
        // فاصل آلاف — يتجاهل.
      } else {
        buffer.write(ch);
      }
    }
    text = buffer.toString();

    if (text.startsWith('-')) {
      return const PosMoneyParse.error('المبلغ مينفعش يبقى بالسالب');
    }
    if (RegExp(r'^\d+\.\d{3,}$').hasMatch(text)) {
      return const PosMoneyParse.error(
          'اكتب المبلغ بالقرش بس — خانتين بعد العلامة بالكتير');
    }
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) {
      return const PosMoneyParse.error(
          'المبلغ مش مظبوط — اكتبه أرقام بس، زي 150 أو 150.50');
    }
    final value = double.parse(text);
    if (!value.isFinite) {
      return const PosMoneyParse.error('المبلغ كبير زيادة عن اللزوم');
    }
    return PosMoneyParse.value(round(value));
  }
}

class PosMoneyParse {
  final double? value;
  final String? error;
  final bool isEmpty;

  const PosMoneyParse.value(this.value)
      : error = null,
        isEmpty = false;

  const PosMoneyParse.error(this.error)
      : value = null,
        isEmpty = false;

  const PosMoneyParse.empty()
      : value = null,
        error = null,
        isEmpty = true;

  bool get isValid => error == null;
}
