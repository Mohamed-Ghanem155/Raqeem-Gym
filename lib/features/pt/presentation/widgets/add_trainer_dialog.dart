import 'package:flutter/material.dart';
import '../../domain/entities/trainer.dart';
import '../../../../core/theme/app_theme.dart';
import 'package:gym/core/utils/platform_utils.dart';

class AddTrainerDialog extends StatefulWidget {
  final Trainer? trainer;
  final Function(Trainer) onAdd;

  const AddTrainerDialog({super.key, this.trainer, required this.onAdd});

  @override
  State<AddTrainerDialog> createState() => _AddTrainerDialogState();
}

class _AddTrainerDialogState extends State<AddTrainerDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _specialtyController;
  late TextEditingController _commissionController;
  late TextEditingController _shiftStartController;
  late TextEditingController _shiftEndController;
  late TextEditingController _notesController;

  final List<String> _weekDays = [
    'السبت',
    'الأحد',
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
  ];
  final Set<String> _selectedDays = {};

  final List<String> _commonSpecialties = [
    'لياقة بدنية وكمال أجسام',
    'تخسيس وتغذية علاجية',
    'كروس فيت ولياقة عالية',
    'إعادة تأهيل وإصابات ملاعب',
    'كارديو وبوكسينج',
  ];

  @override
  void initState() {
    super.initState();
    final t = widget.trainer;
    _nameController = TextEditingController(text: t?.name ?? '');
    _phoneController = TextEditingController(text: t?.phone ?? '');
    _specialtyController = TextEditingController(text: t?.specialty ?? 'لياقة بدنية وكمال أجسام');
    _commissionController = TextEditingController(
      text: t != null ? (t.commissionRate * 100).toStringAsFixed(0) : '30',
    );
    _shiftStartController = TextEditingController(text: t?.shiftStart ?? '04:00 م');
    _shiftEndController = TextEditingController(text: t?.shiftEnd ?? '10:00 م');
    _notesController = TextEditingController(text: t?.notes ?? '');

    if (t?.workingDays != null && t!.workingDays!.isNotEmpty) {
      final days = t.workingDays!.split(',').map((e) => e.trim());
      _selectedDays.addAll(days);
    } else {
      _selectedDays.addAll(['السبت', 'الإثنين', 'الأربعاء']);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _specialtyController.dispose();
    _commissionController.dispose();
    _shiftStartController.dispose();
    _shiftEndController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      final commissionVal = double.tryParse(_commissionController.text.trim()) ?? 0.0;
      final trainer = Trainer(
        id: widget.trainer?.id,
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
        specialty: _specialtyController.text.trim(),
        commissionRate: commissionVal / 100.0,
        notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
        status: widget.trainer?.status ?? 'نشط',
        workingDays: _selectedDays.isEmpty ? null : _selectedDays.join(', '),
        shiftStart: _shiftStartController.text.trim().isEmpty ? null : _shiftStartController.text.trim(),
        shiftEnd: _shiftEndController.text.trim().isEmpty ? null : _shiftEndController.text.trim(),
      );

      widget.onAdd(trainer);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.trainer != null;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 520),
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Row(
                        children: [
                          const Icon(Icons.sports_rounded, color: AppTheme.accentColor, size: 26),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              isEditing ? 'تعديل بيانات وجدولة المدرب' : 'إضافة مدرب جديد (Trainer)',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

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

                // Phone & Commission row
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('رقم الهاتف', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            validator: (v) {
                              final text = v?.trim() ?? '';
                              if (text.isEmpty) return null;
                              final digits =
                                  text.replaceAll(RegExp(r'[\s\-()]'), '');
                              final valid =
                                  RegExp(r'^\+?\d{10,15}$').hasMatch(digits);
                              return valid
                                  ? null
                                  : 'رقم هاتف صحيح 10-15 رقم';
                            },
                            decoration: const InputDecoration(
                              hintText: '01xxxxxxxxx',
                              prefixIcon: Icon(Icons.phone_outlined),
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('نسبة العمولة (%)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _commissionController,
                            keyboardType: TextInputType.number,
                            validator: (v) {
                              final commission = double.tryParse(v?.trim() ?? '');
                              return (commission == null ||
                                      !commission.isFinite ||
                                      commission < 0 ||
                                      commission > 100)
                                  ? 'أدخل نسبة بين 0 و100'
                                  : null;
                            },
                            decoration: const InputDecoration(
                              hintText: '30',
                              suffixText: '%',
                              prefixIcon: Icon(Icons.percent_rounded),
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Specialty
                const Text('التخصص الرياضي', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: _commonSpecialties.map((s) {
                    final isSel = _specialtyController.text == s;
                    return ActionChip(
                      label: Text(s, style: TextStyle(fontSize: 11, color: isSel ? Colors.white : Colors.black87)),
                      backgroundColor: isSel ? AppTheme.accentColor : Colors.grey.shade100,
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
                const SizedBox(height: 16),

                // Schedule Section: Working Days
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.deepPurple.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.deepPurple.shade100),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.calendar_month_rounded, size: 18, color: Colors.deepPurple),
                          SizedBox(width: 6),
                          Text(
                            'جدولة مواعيد وشفت عمل الكابتن',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.deepPurple),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text('أيام العمل الأسبوعية:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: _weekDays.map((day) {
                          final isSelected = _selectedDays.contains(day);
                          return FilterChip(
                            label: Text(day, style: TextStyle(fontSize: 11, color: isSelected ? Colors.white : Colors.black87)),
                            selected: isSelected,
                            selectedColor: Colors.deepPurple,
                            checkmarkColor: Colors.white,
                            onSelected: (val) {
                              setState(() {
                                if (val) {
                                  _selectedDays.add(day);
                                } else {
                                  _selectedDays.remove(day);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('وقت بداية الشفت:', style: TextStyle(fontSize: 11, color: Colors.black87)),
                                const SizedBox(height: 4),
                                TextFormField(
                                  controller: _shiftStartController,
                                  decoration: const InputDecoration(
                                    hintText: '04:00 م',
                                    prefixIcon: Icon(Icons.access_time_rounded, size: 18),
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('وقت نهاية الشفت:', style: TextStyle(fontSize: 11, color: Colors.black87)),
                                const SizedBox(height: 4),
                                TextFormField(
                                  controller: _shiftEndController,
                                  decoration: const InputDecoration(
                                    hintText: '10:00 م',
                                    prefixIcon: Icon(Icons.access_time_filled_rounded, size: 18),
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Notes
                const Text('ملاحظات إضافية', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _notesController,
                  decoration: const InputDecoration(
                    hintText: 'ملاحظات الكابتن، الشهادات...',
                    prefixIcon: Icon(Icons.notes_rounded),
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Actions — مثبّتة برّه الـ scroll عشان زرار الحفظ ما ينزلش تحت الشاشة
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
                    label: Text(isEditing ? 'حفظ التعديلات' : 'حفظ المدرب'),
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
    );
  }
}
