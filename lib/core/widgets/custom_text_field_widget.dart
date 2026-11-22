import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CustomTextFieldWidget extends StatelessWidget {
  final TextEditingController controller;
  final String labelText;
  final String? hintText;
  final TextInputType keyboardType;
  final Widget? prefixIcon;
  final String? Function(String?)? validator;
  final Function(String)? onSubmitted;
  final int maxLines;

  /// الإجراء المرتبط بمفتاح "التالي/الإدخال" في لوحة المفاتيح (للتنقل بين الحقول).
  final TextInputAction? textInputAction;

  /// يُستدعى عند إنهاء التحرير (ضغط المستخدم على زر "تم" أو Enter).
  final VoidCallback? onEditingComplete;

  /// عقدة التركيز لتمرير التركيز برمجياً إلى هذا الحقل.
  final FocusNode? focusNode;

  /// هل يكتسب الحقل التركيز تلقائياً عند فتح الشاشة؟
  final bool autofocus;

  /// تعطيل/تفعيل الحقل.
  final bool enabled;

  /// إخفاء النص (مثال: كلمات المرور).
  final bool obscureText;

  /// حد أقصى لعدد الأحرف.
  final int? maxLength;

  /// أيقونة لاحقة (مثال: إظهار/إخفاء كلمة المرور).
  final Widget? suffixIcon;

  /// استدعاء عند تغيّر قيمة الحقل.
  final void Function(String)? onChanged;

  /// قيود إدخال (تنسيق الأرقام، إلخ).
  final List<TextInputFormatter>? inputFormatters;

  const CustomTextFieldWidget({
    super.key,
    required this.controller,
    required this.labelText,
    this.hintText,
    this.keyboardType = TextInputType.text,
    this.prefixIcon,
    this.validator,
    this.onSubmitted,
    this.maxLines = 1,
    this.textInputAction,
    this.onEditingComplete,
    this.focusNode,
    this.autofocus = false,
    this.enabled = true,
    this.obscureText = false,
    this.maxLength,
    this.suffixIcon,
    this.onChanged,
    this.inputFormatters,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      enabled: enabled,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onEditingComplete: onEditingComplete,
      onChanged: onChanged,
      inputFormatters: inputFormatters,
      maxLength: maxLength,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: labelText,
        hintText: hintText,
        prefixIcon: prefixIcon,
        suffixIcon: suffixIcon,
      ),
      validator: validator,
      onFieldSubmitted: onSubmitted,
    );
  }
}
