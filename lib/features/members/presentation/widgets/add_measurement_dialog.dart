import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/external_scanner_service.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/body_measurement.dart';
import 'package:gym/core/utils/input_validators.dart';
import 'package:gym/core/utils/platform_utils.dart';

class AddMeasurementDialog extends StatefulWidget {
  final int memberId;
  final double? initialHeight;
  final double? initialWeight;
  final Function(BodyMeasurement) onSave;

  const AddMeasurementDialog({
    super.key,
    required this.memberId,
    this.initialHeight,
    this.initialWeight,
    required this.onSave,
  });

  @override
  State<AddMeasurementDialog> createState() => _AddMeasurementDialogState();
}

class _AddMeasurementDialogState extends State<AddMeasurementDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _dateController;
  late TextEditingController _weightController;
  late TextEditingController _heightController;
  final _fatController = TextEditingController();
  final _muscleController = TextEditingController();
  final _waterController = TextEditingController();
  final _chestController = TextEditingController();
  final _waistController = TextEditingController();
  final _armsController = TextEditingController();
  final _thighsController = TextEditingController();
  final _notesController = TextEditingController();

  double _calculatedBmi = 0.0;
  StreamSubscription<double>? _scaleSub;

  @override
  void initState() {
    super.initState();
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    _dateController = TextEditingController(text: today);
    _weightController = TextEditingController(
      text: widget.initialWeight != null ? widget.initialWeight.toString() : '',
    );
    _heightController = TextEditingController(
      text: widget.initialHeight != null ? widget.initialHeight.toString() : '',
    );

    // الميزان المتصل (Serial/Bluetooth) بيحدّث الوزن تلقائيًا.
    _scaleSub = sl<ExternalScannerService>().weights.listen((weight) {
      if (!mounted) return;
      setState(() {
        _weightController.text = weight.toStringAsFixed(1);
        _updateBmi();
      });
    });

    _updateBmi();
  }

  @override
  void dispose() {
    _scaleSub?.cancel();
    _dateController.dispose();
    _weightController.dispose();
    _heightController.dispose();
    _fatController.dispose();
    _muscleController.dispose();
    _waterController.dispose();
    _chestController.dispose();
    _waistController.dispose();
    _armsController.dispose();
    _thighsController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _updateBmi() {
    final w = double.tryParse(_weightController.text.trim()) ?? 0;
    final h = double.tryParse(_heightController.text.trim()) ?? 0;
    if (w > 0 && h > 0) {
      setState(() {
        _calculatedBmi = BodyMeasurement.calculateBmi(w, h);
      });
    } else {
      setState(() {
        _calculatedBmi = 0.0;
      });
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final weight = double.parse(_weightController.text.trim());
    final height = double.tryParse(_heightController.text.trim());
    final fat = double.tryParse(_fatController.text.trim());
    final muscle = double.tryParse(_muscleController.text.trim());
    final water = double.tryParse(_waterController.text.trim());
    final chest = double.tryParse(_chestController.text.trim());
    final waist = double.tryParse(_waistController.text.trim());
    final arms = double.tryParse(_armsController.text.trim());
    final thighs = double.tryParse(_thighsController.text.trim());
    final notes = _notesController.text.trim();

    final measurement = BodyMeasurement(
      memberId: widget.memberId,
      date: _dateController.text.trim(),
      weight: weight,
      height: height,
      bodyFatPercentage: fat,
      muscleMass: muscle,
      waterPercentage: water,
      chest: chest,
      waist: waist,
      arms: arms,
      thighs: thighs,
      bmi: height != null && height > 0
          ? BodyMeasurement.calculateBmi(weight, height)
          : null,
      bmr: height != null && height > 0
          ? BodyMeasurement.calculateBmr(weightKg: weight, heightCm: height)
          : null,
      notes: notes.isNotEmpty ? notes : null,
    );

    widget.onSave(measurement);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 600),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.accessibility_new_rounded,
                          color: AppTheme.primaryColor,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'تسجيل فحص InBody وقياسات جديدة',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'سجل قياسات المشترك لتتبع تطوره البدني',
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        ],
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(height: 24),

              // Form fields in scrollable area
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Date & Weight & Height
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _dateController,
                              decoration: const InputDecoration(
                                labelText: 'تاريخ القياس *',
                                prefixIcon: Icon(
                                  Icons.calendar_today,
                                  size: 18,
                                ),
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              validator: (v) =>
                                  v == null || v.isEmpty ? 'مطلوب' : null,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _weightController,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => _updateBmi(),
                              decoration: const InputDecoration(
                                labelText: 'الوزن (كجم) *',
                                prefixIcon: Icon(Icons.scale_rounded, size: 18),
                                suffixText: 'كجم',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              validator: (v) => InputValidators.rangeError(
                                v,
                                label: 'الوزن',
                                min: 20,
                                max: 400,
                                unit: 'كجم',
                                requiredField: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _heightController,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => _updateBmi(),
                              decoration: const InputDecoration(
                                labelText: 'الطول (سم)',
                                prefixIcon: Icon(
                                  Icons.height_rounded,
                                  size: 18,
                                ),
                                suffixText: 'سم',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              validator: (v) => InputValidators.rangeError(
                                v,
                                label: 'الطول',
                                min: 50,
                                max: 250,
                                unit: 'سم',
                              ),
                            ),
                          ),
                        ],
                      ),

                      // BMI Indicator Card if calculated
                      if (_calculatedBmi > 0) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.blue.shade200),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.info_outline_rounded,
                                color: Colors.blue,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'مؤشر كتلة الجسم (BMI): ${_calculatedBmi.toStringAsFixed(1)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: Colors.blue,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                BodyMeasurement(
                                  memberId: 0,
                                  date: '',
                                  weight: 0,
                                  bmi: _calculatedBmi,
                                ).bmiCategory,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue.shade800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 16),
                      const Text(
                        'مؤشرات تحليل الجسم (InBody Analysis)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Fat %, Muscle, Water
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _fatController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'نسبة الدهون (%)',
                                prefixIcon: Icon(
                                  Icons.local_fire_department_rounded,
                                  size: 18,
                                  color: Colors.deepOrange,
                                ),
                                suffixText: '%',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              validator: (v) => InputValidators.rangeError(
                                v,
                                label: 'نسبة الدهون',
                                min: 0,
                                max: 100,
                                unit: '%',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _muscleController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'الكتلة العضلية (كجم)',
                                prefixIcon: Icon(
                                  Icons.fitness_center_rounded,
                                  size: 18,
                                  color: Colors.purple,
                                ),
                                suffixText: 'كجم',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              validator: (v) => InputValidators.rangeError(
                                v,
                                label: 'الكتلة العضلية',
                                min: 0,
                                max: 100,
                                unit: 'كجم',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _waterController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'نسبة الماء والسوائل (%)',
                                prefixIcon: Icon(
                                  Icons.water_drop_rounded,
                                  size: 18,
                                  color: Colors.blue,
                                ),
                                suffixText: '%',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              validator: (v) => InputValidators.rangeError(
                                v,
                                label: 'نسبة الماء',
                                min: 0,
                                max: 100,
                                unit: '%',
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),
                      const Text(
                        'القياسات بالسنتيمتر (Circumferences)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Chest, Waist, Arms, Thighs
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _chestController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'الصدر (سم)',
                                suffixText: 'سم',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              validator: (v) => InputValidators.rangeError(
                                v,
                                label: 'الصدر',
                                min: 10,
                                max: 300,
                                unit: 'سم',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _waistController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'الوسط / البطن (سم)',
                                suffixText: 'سم',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              validator: (v) => InputValidators.rangeError(
                                v,
                                label: 'الوسط',
                                min: 10,
                                max: 300,
                                unit: 'سم',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _armsController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'الذراع (سم)',
                                suffixText: 'سم',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              validator: (v) => InputValidators.rangeError(
                                v,
                                label: 'الذراع',
                                min: 10,
                                max: 300,
                                unit: 'سم',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _thighsController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'الفخذ (سم)',
                                suffixText: 'سم',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              validator: (v) => InputValidators.rangeError(
                                v,
                                label: 'الفخذ',
                                min: 10,
                                max: 300,
                                unit: 'سم',
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _notesController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText:
                              'ملاحظات وتوصيات المدرب (النظام الغذائي / التمارين)',
                          prefixIcon: Icon(Icons.note_alt_outlined),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),
              // Action Buttons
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
                    icon: const Icon(
                      Icons.check_circle_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                    label: const Text(
                      'حفظ القياسات',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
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
