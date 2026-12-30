import 'package:flutter/material.dart';

/// طرق الدفع الموجودة في البرنامج كله (مدفوعات/POS/ERP).
/// «نقدي» بس هو اللي يدخل درج الوردية، والباقي يبان منفصل عند التقفيل.
const List<String> kPaymentMethods = ['نقدي', 'انستاباي', 'محفظة'];

/// اختيار بسيط لطريقة الدفع يُستخدم في كل واجهة بتحصّل فلوس
/// (اشتراك/تجديد/PT/لوكر/حصة/تذكرة يوم) عشان الإيراد يتسجل بطريقته الحقيقية.
class PaymentMethodField extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  final String label;

  const PaymentMethodField({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'طريقة الدفع',
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: kPaymentMethods.contains(value) ? value : 'نقدي',
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        prefixIcon: const Icon(Icons.payments_outlined),
      ),
      items: kPaymentMethods
          .map((m) => DropdownMenuItem(value: m, child: Text(m)))
          .toList(),
      onChanged: (val) {
        if (val != null) onChanged(val);
      },
    );
  }
}
