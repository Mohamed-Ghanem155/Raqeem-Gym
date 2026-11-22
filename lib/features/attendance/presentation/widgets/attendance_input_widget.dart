import 'package:flutter/material.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../../../core/widgets/custom_text_field_widget.dart';
import '../../../../core/widgets/custom_button_widget.dart';

class AttendanceInputWidget extends StatefulWidget {
  final Function(String) onRegister;

  const AttendanceInputWidget({super.key, required this.onRegister});

  @override
  State<AttendanceInputWidget> createState() => _AttendanceInputWidgetState();
}

class _AttendanceInputWidgetState extends State<AttendanceInputWidget> {
  final _controller = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return CustomCardWidget(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'تسجيل الحضور السريع',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final field = CustomTextFieldWidget(
                controller: _controller,
                labelText: 'كود العضو أو رقم الهاتف',
                hintText: 'امسح الباركود أو أدخل كود العضو أو رقم الهاتف...',
                keyboardType: TextInputType.text,
                prefixIcon: const Icon(Icons.qr_code_scanner),
                onSubmitted: (_) => _submit(),
              );
              final button = CustomButtonWidget(
                text: 'تسجيل حضور',
                icon: Icons.check_circle_outline,
                onPressed: _submit,
              );

              // موبايل: الحقل فوق والزر بعرض كامل تحته
              if (constraints.maxWidth < 560) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    field,
                    const SizedBox(height: 12),
                    button,
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: field),
                  const SizedBox(width: 16),
                  button,
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isNotEmpty) {
      widget.onRegister(text);
      _controller.clear();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
