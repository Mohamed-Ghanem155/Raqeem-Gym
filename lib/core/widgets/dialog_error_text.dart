import 'package:flutter/material.dart';

/// رسالة خطأ داخل الديالوج نفسه.
///
/// SnackBar يظهر خلف حاجز الديالوج فلا يراه المشغّل ويظن أن الحفظ تم
/// أو أن الزر لا يعمل (سبب اختفاء EmpC/HallC ظاهريًا في تجربة قسم C).
/// هذه الرسالة داخل الديالوج فتظهر فورًا ولا يُغلق الديالوج عند الرفض.
class DialogErrorText extends StatelessWidget {
  final String? message;

  const DialogErrorText({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    if (message == null || message!.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.red.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.red.shade200),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message!,
                style: const TextStyle(
                  color: Colors.red,
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
