import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/fitness_class_service.dart';
import '../../../../core/services/gym_branches_service.dart';
import '../../../../injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';

class AddClassDialog extends StatefulWidget {
  final VoidCallback? onAdded;

  const AddClassDialog({super.key, this.onAdded});

  @override
  State<AddClassDialog> createState() => _AddClassDialogState();
}

class _AddClassDialogState extends State<AddClassDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _guestInstructorController = TextEditingController();
  final _startTimeController = TextEditingController(text: '10:00 ص');
  final _endTimeController = TextEditingController(text: '11:00 ص');
  final _capacityController = TextEditingController(text: '20');
  final _notesController = TextEditingController();

  String _selectedDay = 'السبت';
  bool _isLoading = false;

  // Trainers & Visiting Trainer
  List<Map<String, dynamic>> _trainers = [];
  String? _selectedTrainerName;
  bool _isGuestTrainer = false;

  // Halls / Rooms
  List<GymHall> _halls = [];
  String? _selectedRoomName;

  final List<String> _days = [
    'السبت',
    'الأحد',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
  ];

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    try {
      final db = sl<Database>();
      final trainersList = await db.query('trainers', where: 'status = ?', whereArgs: ['نشط'], orderBy: 'name ASC');
      final hallsList = await sl<GymBranchesService>().getHalls();

      if (mounted) {
        setState(() {
          _trainers = trainersList;
          if (_trainers.isNotEmpty) {
            _selectedTrainerName = _trainers.first['name'] as String?;
          }

          _halls = hallsList;
          if (_halls.isNotEmpty) {
            _selectedRoomName = _halls.first.name;
            _capacityController.text = _halls.first.capacity.toString();
          } else {
            _selectedRoomName = 'صالة اللياقة 1';
          }
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _titleController.dispose();
    _guestInstructorController.dispose();
    _startTimeController.dispose();
    _endTimeController.dispose();
    _capacityController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickTime(TextEditingController controller) async {
    final now = TimeOfDay.now();
    final picked = await showTimePicker(
      context: context,
      initialTime: now,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false),
          child: child ?? const SizedBox(),
        );
      },
    );

    if (picked != null) {
      final period = picked.period == DayPeriod.am ? 'ص' : 'م';
      final hour = picked.hourOfPeriod == 0 ? 12 : picked.hourOfPeriod;
      final minute = picked.minute.toString().padLeft(2, '0');
      controller.text = '$hour:$minute $period';
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final instructor = _isGuestTrainer
        ? _guestInstructorController.text.trim()
        : (_selectedTrainerName ?? '');

    if (instructor.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى اختيار أو كتابة اسم المدرب / الكابتن'), backgroundColor: Colors.red),
      );
      return;
    }

    final room = _selectedRoomName ?? 'صالة اللياقة 1';
    final startTime = _startTimeController.text.trim();
    final endTime = _endTimeController.text.trim();

    // Check Room Conflict (منع تعارض الحجوزات في نفس الصالة ونفس التوقيت)
    final conflict = await sl<FitnessClassService>().checkRoomConflict(
      room: room,
      dayOfWeek: _selectedDay,
      startTime: startTime,
      endTime: endTime,
    );

    if (conflict != null && mounted) {
      final override = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 28),
              SizedBox(width: 8),
              Text('تنبيه: تعارض في حجز الصالة! ⚠️'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'صالة "$room" محجوزة بالفعل يوم "$_selectedDay" في نفس هذا التوقيت!',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.orange.shade300),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الحصة المتعارضة: ${conflict.title}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text('الكابتن: ${conflict.instructor}'),
                    Text('التوقيت: من ${conflict.startTime} إلى ${conflict.endTime}'),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text('هل تريد تعديل الموعد / الصالة أم تريد حفظ الحصة رغم التعارض؟', style: TextStyle(fontSize: 12)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('تعديل التوقيت أو الصالة'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange.shade800, foregroundColor: Colors.white),
              child: const Text('حفظ رغم ذلك (تجاوز)'),
            ),
          ],
        ),
      );

      if (override != true) {
        return; // User decided to change time/room
      }
    }

    setState(() => _isLoading = true);

    try {
      final capacity = int.tryParse(_capacityController.text.trim()) ?? 20;

      await sl<FitnessClassService>().addClass(
        title: _titleController.text.trim(),
        instructor: instructor,
        dayOfWeek: _selectedDay,
        startTime: startTime,
        endTime: endTime,
        capacity: capacity,
        room: room,
        notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
      );

      if (mounted) {
        Navigator.pop(context);
        widget.onAdded?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت إضافة الحصة التدريبية بنجاح! 🏋️'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل إضافة الحصة: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 540),
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.accentColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.group_work_rounded, color: AppTheme.accentColor, size: 26),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('إضافة حصة تمارين جماعية جديدة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          Text('جدولة التمارين، الكابتن، وتحديد القاعة ومنع التعارض', style: TextStyle(fontSize: 12, color: Colors.grey)),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Class Title & Day
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _titleController,
                        decoration: const InputDecoration(
                          labelText: 'اسم الحصة أو النشاط *',
                          hintText: 'مثال: كروس فيت، زومبا، كيك بوكسينج',
                          prefixIcon: Icon(Icons.fitness_center),
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedDay,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'يوم الحصة *',
                          prefixIcon: Icon(Icons.calendar_today),
                          border: OutlineInputBorder(),
                        ),
                        items: _days.map((d) => DropdownMenuItem(value: d, child: Text(d))).toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedDay = val);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Hall / Room Selector (from Gym Branches & Halls)
                DropdownButtonFormField<String>(
                  initialValue: _selectedRoomName,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'القاعة أو الصالة المحددة للتدريب *',
                    prefixIcon: Icon(Icons.meeting_room_rounded),
                    border: OutlineInputBorder(),
                  ),
                  items: _halls.isNotEmpty
                      ? _halls.map((h) {
                          return DropdownMenuItem(
                            value: h.name,
                            child: Text(
                              '${h.name} (${h.branchName} • سعة ${h.capacity} شخص)',
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList()
                      : [
                          const DropdownMenuItem(
                            value: 'صالة اللياقة 1',
                            child: Text('صالة اللياقة 1'),
                          ),
                          const DropdownMenuItem(
                            value: 'قاعة التمارين الجماعية',
                            child: Text('قاعة التمارين الجماعية'),
                          ),
                        ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedRoomName = val;
                        final hall = _halls.where((h) => h.name == val).firstOrNull;
                        if (hall != null) {
                          _capacityController.text = hall.capacity.toString();
                        }
                      });
                    }
                  },
                ),
                const SizedBox(height: 14),

                // Instructor Section: Toggle between Gym Trainers and Guest Trainer
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                _isGuestTrainer ? Icons.star_border_rounded : Icons.person_rounded,
                                color: _isGuestTrainer ? Colors.purple : AppTheme.primaryColor,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _isGuestTrainer ? 'مدرب زائر / كابتن خارجي 🌟' : 'اختيار من مدربي الجيم المعتمدين 🏋️',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('مدرب زائر', style: TextStyle(fontSize: 12)),
                              const SizedBox(width: 4),
                              Switch(
                                value: _isGuestTrainer,
                                activeThumbColor: Colors.purple,
                                onChanged: (val) {
                                  setState(() => _isGuestTrainer = val);
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      if (_isGuestTrainer)
                        TextFormField(
                          controller: _guestInstructorController,
                          decoration: const InputDecoration(
                            labelText: 'اسم المدرب الزائر *',
                            hintText: 'اكتب اسم الكابتن الخارجي أو المحاضر',
                            prefixIcon: Icon(Icons.person_add_alt_1_rounded),
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          validator: (v) => _isGuestTrainer && (v == null || v.trim().isEmpty)
                              ? 'يرجى إدخال اسم المدرب الزائر'
                              : null,
                        )
                      else if (_trainers.isNotEmpty)
                        DropdownButtonFormField<String>(
                          initialValue: _selectedTrainerName,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'اختر الكابتن من الفريق *',
                            prefixIcon: Icon(Icons.sports_rounded),
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: _trainers.map((t) {
                            final name = t['name'] as String;
                            final phone = t['phone'] as String?;
                            return DropdownMenuItem(
                              value: name,
                              child: Text(
                                phone != null && phone.isNotEmpty ? '$name ($phone)' : name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _selectedTrainerName = val);
                          },
                        )
                      else
                        TextFormField(
                          controller: _guestInstructorController,
                          decoration: const InputDecoration(
                            labelText: 'اسم الكابتن *',
                            hintText: 'لم يتم تسجيل مدربين بعد بالجيم، اكتب الاسم هنا',
                            prefixIcon: Icon(Icons.person),
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Times & Capacity
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => _pickTime(_startTimeController),
                        child: IgnorePointer(
                          child: TextFormField(
                            controller: _startTimeController,
                            decoration: const InputDecoration(
                              labelText: 'وقت البداية *',
                              prefixIcon: Icon(Icons.access_time),
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: () => _pickTime(_endTimeController),
                        child: IgnorePointer(
                          child: TextFormField(
                            controller: _endTimeController,
                            decoration: const InputDecoration(
                              labelText: 'وقت النهاية *',
                              prefixIcon: Icon(Icons.access_time_filled),
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _capacityController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'الحد الأقصى *',
                          prefixIcon: Icon(Icons.groups),
                          suffixText: 'مشترك',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                TextFormField(
                  controller: _notesController,
                  decoration: const InputDecoration(
                    labelText: 'ملاحظات وتوجيهات الحصة (اختياري)',
                    prefixIcon: Icon(Icons.note_alt_outlined),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 24),

                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('إلغاء'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _isLoading ? null : _submit,
                        icon: _isLoading
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.check_circle),
                        label: const Text('حفظ وجدولة الحصة'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.accentColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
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
