import 'package:flutter/material.dart';
import '../../domain/entities/subscription.dart';
import '../../../../core/widgets/custom_text_field_widget.dart';
import '../../../../core/widgets/payment_method_field.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';

import 'package:intl/intl.dart';
import 'package:gym/core/utils/platform_utils.dart';

class RenewSubscriptionDialog extends StatefulWidget {
  final Subscription subscription;
  final Function(
    String newType,
    double price,
    String newEndDate,
    String paymentMethod,
  )
  onRenew;

  const RenewSubscriptionDialog({
    super.key,
    required this.subscription,
    required this.onRenew,
  });

  @override
  State<RenewSubscriptionDialog> createState() =>
      _RenewSubscriptionDialogState();
}

class _RenewSubscriptionDialogState extends State<RenewSubscriptionDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _priceController;
  String _subType = 'شهر';
  bool _priceEditedManually = false;
  String _paymentMethod = 'نقدي';

  @override
  void initState() {
    super.initState();
    final types = ['شهر', '3 شهور', '6 شهور', 'سنة'];
    _subType = types.contains(widget.subscription.type)
        ? widget.subscription.type
        : 'شهر';
    final initialPrice = widget.subscription.price > 0
        ? widget.subscription.price.toStringAsFixed(2)
        : _suggestPrice(_subType);
    _priceController = TextEditingController(text: initialPrice);
  }

  String _suggestPrice(String type) {
    switch (type) {
      case '3 شهور':
        return '800';
      case '6 شهور':
        return '1500';
      case 'سنة':
        return '2500';
      case 'شهر':
      default:
        return '300';
    }
  }

  String _computeNewEndDate() {
    DateTime baseDate;
    try {
      final currentEndDate = DateTime.parse(widget.subscription.endDate);
      if (currentEndDate.isAfter(DateTime.now())) {
        baseDate = currentEndDate; // تمديد من تاريخ الانتهاء الحالي
      } else {
        baseDate = DateTime.now(); // بدء من اليوم
      }
    } catch (_) {
      baseDate = DateTime.now();
    }

    DateTime newEndDate;
    if (_subType == 'شهر') {
      newEndDate = baseDate.add(const Duration(days: 30));
    } else if (_subType == '3 شهور') {
      newEndDate = baseDate.add(const Duration(days: 90));
    } else if (_subType == '6 شهور') {
      newEndDate = baseDate.add(const Duration(days: 180));
    } else {
      newEndDate = baseDate.add(const Duration(days: 365));
    }
    return DateFormat('yyyy-MM-dd').format(newEndDate);
  }

  @override
  void dispose() {
    _priceController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      final price = double.tryParse(_priceController.text) ?? 0.0;
      final newEndDate = _computeNewEndDate();
      widget.onRenew(_subType, price, newEndDate, _paymentMethod);
      // الإيصال يُرسل بعد نجاح حفظ التجديد (داخل member_profile_dialog)
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        'تجديد اشتراك - ${widget.subscription.memberName}',
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      content: SizedBox(
        width: PlatformUtils.dialogWidth(context, 440),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _subType,
                decoration: const InputDecoration(
                  labelText: 'نوع الاشتراك الجديد',
                  border: OutlineInputBorder(),
                ),
                items: ['شهر', '3 شهور', '6 شهور', 'سنة'].map((type) {
                  return DropdownMenuItem(value: type, child: Text(type));
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _subType = val;
                      if (!_priceEditedManually) {
                        _priceController.text = _suggestPrice(val);
                      }
                    });
                  }
                },
              ),
              const SizedBox(height: 16),
              CustomTextFieldWidget(
                controller: _priceController,
                labelText:
                    'المبلغ المدفوع (${sl<GymProfileService>().profile.currency})',
                keyboardType: TextInputType.number,
                onChanged: (_) => _priceEditedManually = true,
                validator: (val) {
                  if (val == null || val.isEmpty) return 'الرجاء إدخال المبلغ';
                  final parsed = double.tryParse(val);
                  if (parsed == null || parsed <= 0)
                    return 'الرجاء إدخال مبلغ صحيح أكبر من صفر';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              PaymentMethodField(
                value: _paymentMethod,
                onChanged: (v) => setState(() => _paymentMethod = v),
              ),
              const SizedBox(height: 16),
              // Dynamic Expiry Calculation Preview
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.withValues(alpha: 0.2)),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'الانتهاء الحالي:',
                          style: TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                        Text(
                          widget.subscription.endDate,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'الانتهاء الجديد بعد التمديد:',
                          style: TextStyle(
                            color: Colors.blue,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          _computeNewEndDate(),
                          style: const TextStyle(
                            color: Colors.green,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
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
        ElevatedButton(onPressed: _submit, child: const Text('تأكيد التجديد')),
      ],
    );
  }
}
