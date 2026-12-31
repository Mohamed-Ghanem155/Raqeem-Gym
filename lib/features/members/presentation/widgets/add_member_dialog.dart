import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/entities/member.dart';
import '../../../../core/widgets/custom_text_field_widget.dart';
import '../../../../core/widgets/payment_method_field.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';
import 'package:gym/core/utils/input_validators.dart';
import 'package:gym/core/utils/platform_utils.dart';

class AddMemberDialog extends StatefulWidget {
  final Function(Member) onAdd;

  const AddMemberDialog({super.key, required this.onAdd});

  @override
  State<AddMemberDialog> createState() => _AddMemberDialogState();
}

class _AddMemberDialogState extends State<AddMemberDialog> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  final _trainingProgramController = TextEditingController();
  final _notesController = TextEditingController();
  final _priceController = TextEditingController(text: '200');

  String _subType = 'شهر';
  // مبلغ عدّله المستخدم بيده لا يُستبدل عند تغيير نوع الاشتراك.
  bool _priceEditedManually = false;
  String _paymentMethod = 'نقدي';
  final String _status = 'نشط';

  void _updateSuggestedPrice(String type) {
    switch (type) {
      case '3 شهور':
        _priceController.text = '800';
        break;
      case '6 شهور':
        _priceController.text = '1500';
        break;
      case 'سنة':
        _priceController.text = '2500';
        break;
      case 'شهر':
      default:
        _priceController.text = '200';
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _trainingProgramController.dispose();
    _notesController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      int days;
      switch (_subType) {
        case '3 شهور':
          days = 90;
          break;
        case '6 شهور':
          days = 180;
          break;
        case 'سنة':
          days = 365;
          break;
        case 'شهر':
        default:
          days = 30;
      }

      final newMember = Member(
        code: _codeController.text.trim().isNotEmpty
            ? _codeController.text.trim()
            : null,
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim().isNotEmpty
            ? _phoneController.text.trim()
            : null,
        height: _heightController.text.isNotEmpty
            ? double.tryParse(_heightController.text)
            : null,
        weight: _weightController.text.isNotEmpty
            ? double.tryParse(_weightController.text)
            : null,
        trainingProgram: _trainingProgramController.text.isNotEmpty
            ? _trainingProgramController.text
            : null,
        notes: _notesController.text.isNotEmpty ? _notesController.text : null,
        subscriptionType: _subType,
        startDate: DateFormat('yyyy-MM-dd').format(DateTime.now()),
        endDate: DateFormat(
          'yyyy-MM-dd',
        ).format(DateTime.now().add(Duration(days: days))),
        status: _status,
        initialPrice: double.tryParse(_priceController.text) ?? 0.0,
        paymentMethod: _paymentMethod,
      );
      widget.onAdd(newMember);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'إضافة عضو جديد',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      content: SizedBox(
        width: PlatformUtils.dialogWidth(context, 500),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      flex: 1,
                      child: CustomTextFieldWidget(
                        controller: _codeController,
                        labelText: 'كود العضو',
                        hintText: 'تلقائي إن ترك فارغاً',
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 2,
                      child: CustomTextFieldWidget(
                        controller: _nameController,
                        labelText: 'اسم العضو',
                        validator: (val) => val == null || val.trim().isEmpty
                            ? 'مطلوب إدخال الاسم'
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: CustomTextFieldWidget(
                        controller: _phoneController,
                        labelText: 'رقم الهاتف',
                        keyboardType: TextInputType.phone,
                        validator: InputValidators.phoneError,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _subType,
                        decoration: const InputDecoration(
                          labelText: 'نوع الاشتراك',
                          border: OutlineInputBorder(),
                        ),
                        items: ['شهر', '3 شهور', '6 شهور', 'سنة'].map((type) {
                          return DropdownMenuItem(
                            value: type,
                            child: Text(type),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() {
                              _subType = val;
                              if (!_priceEditedManually) {
                                _updateSuggestedPrice(val);
                              }
                            });
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: CustomTextFieldWidget(
                        controller: _priceController,
                        labelText:
                            'المبلغ المدفوع (${sl<GymProfileService>().profile.currency})',
                        keyboardType: TextInputType.number,
                        onChanged: (_) => _priceEditedManually = true,
                        validator: (val) =>
                            InputValidators.positiveAmountError(val),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: CustomTextFieldWidget(
                        controller: _heightController,
                        labelText: 'الطول (سم)',
                        keyboardType: TextInputType.number,
                        validator: (val) => InputValidators.rangeError(
                          val,
                          label: 'الطول',
                          min: 50,
                          max: 250,
                          unit: 'سم',
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: CustomTextFieldWidget(
                        controller: _weightController,
                        labelText: 'الوزن (كجم)',
                        keyboardType: TextInputType.number,
                        validator: (val) => InputValidators.rangeError(
                          val,
                          label: 'الوزن',
                          min: 20,
                          max: 400,
                          unit: 'كجم',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                PaymentMethodField(
                  value: _paymentMethod,
                  onChanged: (v) => setState(() => _paymentMethod = v),
                ),
                const SizedBox(height: 16),
                CustomTextFieldWidget(
                  controller: _trainingProgramController,
                  labelText: 'النظام التدريبي (تخسيس، ضخامة، إلخ)',
                ),
                const SizedBox(height: 16),
                CustomTextFieldWidget(
                  controller: _notesController,
                  labelText: 'البيانات الخاصة (ملاحظات طبية، إصابات)',
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء', style: TextStyle(color: Colors.red)),
        ),
        ElevatedButton(onPressed: _submit, child: const Text('حفظ وإضافة')),
      ],
    );
  }
}
