import 'package:flutter/material.dart';
import '../../domain/entities/member.dart';
import '../../../../core/widgets/custom_text_field_widget.dart';
import 'package:gym/core/utils/input_validators.dart';
import 'package:gym/core/utils/platform_utils.dart';

class EditMemberDialog extends StatefulWidget {
  final Member member;
  final Function(Member) onEdit;

  const EditMemberDialog({
    super.key,
    required this.member,
    required this.onEdit,
  });

  @override
  State<EditMemberDialog> createState() => _EditMemberDialogState();
}

class _EditMemberDialogState extends State<EditMemberDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _codeController;
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _heightController;
  late TextEditingController _weightController;
  late TextEditingController _trainingProgramController;
  late TextEditingController _notesController;

  late String _subType;
  late String _status;

  @override
  void initState() {
    super.initState();
    _codeController = TextEditingController(text: widget.member.code ?? '');
    _nameController = TextEditingController(text: widget.member.name);
    _phoneController = TextEditingController(text: widget.member.phone ?? '');
    _heightController = TextEditingController(
      text: widget.member.height?.toString() ?? '',
    );
    _weightController = TextEditingController(
      text: widget.member.weight?.toString() ?? '',
    );
    _trainingProgramController = TextEditingController(
      text: widget.member.trainingProgram ?? '',
    );
    _notesController = TextEditingController(text: widget.member.notes ?? '');

    final availableSubTypes = ['شهر', '3 شهور', '6 شهور', 'سنة'];
    _subType = availableSubTypes.contains(widget.member.subscriptionType)
        ? widget.member.subscriptionType
        : 'شهر';

    final availableStatuses = ['نشط', 'مجمد', 'منتهي'];
    _status = availableStatuses.contains(widget.member.status)
        ? widget.member.status
        : 'نشط';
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
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      final updatedMember = Member(
        id: widget.member.id,
        code: _codeController.text.isNotEmpty ? _codeController.text : null,
        name: _nameController.text,
        phone: _phoneController.text.isNotEmpty ? _phoneController.text : null,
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
        startDate: widget.member.startDate,
        endDate: widget.member.endDate,
        status: _status,
      );
      widget.onEdit(updatedMember);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'تعديل بيانات العضو',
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
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 2,
                      child: CustomTextFieldWidget(
                        controller: _nameController,
                        labelText: 'اسم العضو',
                        validator: (val) => val != null && val.isEmpty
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
                          if (val != null) setState(() => _subType = val);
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
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _status,
                  decoration: const InputDecoration(
                    labelText: 'الحالة',
                    border: OutlineInputBorder(),
                  ),
                  items: ['نشط', 'مجمد', 'منتهي'].map((type) {
                    return DropdownMenuItem(value: type, child: Text(type));
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _status = val);
                  },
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
        ElevatedButton(onPressed: _submit, child: const Text('حفظ التعديلات')),
      ],
    );
  }
}
