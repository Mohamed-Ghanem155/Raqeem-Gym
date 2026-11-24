import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/entities/payment.dart';
import '../../../../core/widgets/custom_text_field_widget.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';

class AddPaymentDialog extends StatefulWidget {
  final Function(Payment) onAdd;

  const AddPaymentDialog({super.key, required this.onAdd});

  @override
  State<AddPaymentDialog> createState() => _AddPaymentDialogState();
}

class _AddPaymentDialogState extends State<AddPaymentDialog> {
  final _formKey = GlobalKey<FormState>();
  final _descController = TextEditingController();
  final _amountController = TextEditingController();
  
  String _type = 'إيراد';
  String _paymentMethod = 'نقدي';
  static const _paymentMethods = ['نقدي', 'فيزا', 'انستاباي', 'محفظة'];

  @override
  void dispose() {
    _descController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      final amount = double.tryParse(_amountController.text) ?? 0.0;
      
      final newPayment = Payment(
        description: _descController.text,
        amount: amount,
        type: _type,
        date: DateFormat('yyyy-MM-dd').format(DateTime.now()),
        paymentMethod: _paymentMethod,
      );
      
      widget.onAdd(newPayment);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('إضافة معاملة مالية', style: TextStyle(fontWeight: FontWeight.bold)),
      content: SizedBox(
        width: PlatformUtils.dialogWidth(context, 400),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'نوع المعاملة', border: OutlineInputBorder()),
                items: ['إيراد', 'مصروف'].map((type) {
                  return DropdownMenuItem(value: type, child: Text(type));
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _type = val);
                },
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _paymentMethod,
                decoration: const InputDecoration(labelText: 'طريقة الدفع', border: OutlineInputBorder()),
                items: _paymentMethods.map((m) {
                  return DropdownMenuItem(value: m, child: Text(m));
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _paymentMethod = val);
                },
              ),
              const SizedBox(height: 16),
              CustomTextFieldWidget(
                controller: _descController,
                labelText: 'الوصف (مثال: تجديد اشتراك محمد، أو فاتورة كهرباء)',
                validator: (val) => val != null && val.isEmpty ? 'الرجاء إدخال الوصف' : null,
              ),
              const SizedBox(height: 16),
              CustomTextFieldWidget(
                controller: _amountController,
                labelText: 'المبلغ (${sl<GymProfileService>().profile.currency})',
                keyboardType: TextInputType.number,
                validator: (val) {
                  if (val == null || val.isEmpty) return 'الرجاء إدخال المبلغ';
                  final parsed = double.tryParse(val);
                  if (parsed == null || parsed <= 0) return 'الرجاء إدخال مبلغ صحيح أكبر من صفر';
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء', style: TextStyle(color: Colors.red)),
        ),
        ElevatedButton(
          onPressed: _submit,
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}
