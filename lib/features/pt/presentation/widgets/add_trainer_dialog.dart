import 'package:flutter/material.dart';
import '../../domain/entities/trainer.dart';
import '../../../../core/theme/app_theme.dart';
import 'package:gym/core/utils/platform_utils.dart';

class AddTrainerDialog extends StatefulWidget {
  final Function(Trainer) onAdd;

  const AddTrainerDialog({super.key, required this.onAdd});

  @override
  State<AddTrainerDialog> createState() => _AddTrainerDialogState();
}

class _AddTrainerDialogState extends State<AddTrainerDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _specialtyController = TextEditingController(text: 'لياقة بدنية وكمال أجسام');
  final _commissionController = TextEditingController(text: '30');
  final _notesController = TextEditingController();

  final List<String> _commonSpecialties = [
    'لياقة بدنية وكمال أجسام',
    'تخسيس وتغذية علاجية',
    'كروس فيت ولياقة عالية',
    'إعادة تأهيل وإصابات ملاعب',
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _specialtyController.dispose();
    _commissionController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      final commissionVal = double.tryParse(_commissionController.text.trim()) ?? 0.0;
      final trainer = Trainer(
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
        specialty: _specialtyController.text.trim(),
        commissionRate: commissionVal / 100.0,
        notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
      );

      widget.onAdd(trainer);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 480),
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.sports_rounded, color: AppTheme.accentColor, size: 26),
                        SizedBox(width: 10),
                        Text(
                          'إضافة مدرب جديد (Trainer)',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Trainer Name
                const Text('اسم الكابتن / المدرب *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _nameController,
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'يرجى إدخال اسم المدرب' : null,
                  decoration: const InputDecoration(
                    hintText: 'مثال: كابتن محمود إبراهيم',
                    prefixIcon: Icon(Icons.person_outline),
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),

                // Phone
                const Text('رقم الهاتف', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    hintText: '01xxxxxxxxx',
                    prefixIcon: Icon(Icons.phone_outlined),
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),

                // Specialty
                const Text('التخصص الرياضي', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: _commonSpecialties.map((s) {
                    return ActionChip(
                      label: Text(s, style: const TextStyle(fontSize: 11)),
                      onPressed: () => setState(() => _specialtyController.text = s),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _specialtyController,
                  decoration: const InputDecoration(
                    hintText: 'اكتب التخصص...',
                    prefixIcon: Icon(Icons.fitness_center),
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),

                // Commission Rate
                const Text('نسبة المدرب من الحصة (%)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _commissionController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    hintText: 'مثال: 30',
                    suffixText: '%',
                    prefixIcon: Icon(Icons.percent_rounded),
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),

                // Notes
                const Text('ملاحظات', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _notesController,
                  decoration: const InputDecoration(
                    hintText: 'مواعيد العمل، الشهادات، إلخ...',
                    prefixIcon: Icon(Icons.notes_rounded),
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 24),

                // Actions
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('إلغاء'),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: _submit,
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('حفظ المدرب'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accentColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
