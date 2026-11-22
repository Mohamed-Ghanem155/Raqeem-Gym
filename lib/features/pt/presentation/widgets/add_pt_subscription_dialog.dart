import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart';
import '../../domain/entities/trainer.dart';
import '../../domain/entities/pt_subscription.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';

class AddPtSubscriptionDialog extends StatefulWidget {
  final List<Trainer> trainers;
  final Function(PtSubscription) onAdd;

  const AddPtSubscriptionDialog({
    super.key,
    required this.trainers,
    required this.onAdd,
  });

  @override
  State<AddPtSubscriptionDialog> createState() => _AddPtSubscriptionDialogState();
}

class _AddPtSubscriptionDialogState extends State<AddPtSubscriptionDialog> {
  final _formKey = GlobalKey<FormState>();

  List<Map<String, dynamic>> _members = [];
  bool _isLoadingMembers = true;
  Map<String, dynamic>? _selectedMember;
  Trainer? _selectedTrainer;

  String _packageType = '12 حصة';
  late TextEditingController _sessionsController;
  late TextEditingController _priceController;
  late TextEditingController _notesController;

  final DateTime _startDate = DateTime.now();
  final DateTime _endDate = DateTime.now().add(const Duration(days: 35));

  final List<Map<String, dynamic>> _presetPackages = [
    {'name': '8 حصص', 'sessions': 8, 'price': 600.0},
    {'name': '12 حصة', 'sessions': 12, 'price': 850.0},
    {'name': '16 حصة', 'sessions': 16, 'price': 1100.0},
    {'name': '24 حصة', 'sessions': 24, 'price': 1500.0},
  ];

  @override
  void initState() {
    super.initState();
    _sessionsController = TextEditingController(text: '12');
    _priceController = TextEditingController(text: '850');
    _notesController = TextEditingController();

    if (widget.trainers.isNotEmpty) {
      _selectedTrainer = widget.trainers.first;
    }
    _loadMembers();
  }

  @override
  void dispose() {
    _sessionsController.dispose();
    _priceController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadMembers() async {
    try {
      final db = sl<Database>();
      final res = await db.query(
        'members',
        columns: ['id', 'name', 'phone', 'code'],
        where: "status = 'نشط'",
        orderBy: 'name ASC',
      );
      setState(() {
        _members = res;
        if (_members.isNotEmpty) {
          _selectedMember = _members.first;
        }
        _isLoadingMembers = false;
      });
    } catch (_) {
      setState(() => _isLoadingMembers = false);
    }
  }

  void _onPackageSelected(Map<String, dynamic> pkg) {
    setState(() {
      _packageType = pkg['name'] as String;
      _sessionsController.text = (pkg['sessions'] as int).toString();
      _priceController.text = (pkg['price'] as double).toStringAsFixed(0);
    });
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      if (_selectedMember == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('يرجى اختيار المشترك'), backgroundColor: Colors.red),
        );
        return;
      }
      if (_selectedTrainer == null || _selectedTrainer!.id == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('يرجى اختيار المدرب'), backgroundColor: Colors.red),
        );
        return;
      }

      final sessions = int.tryParse(_sessionsController.text.trim()) ?? 12;
      final price = double.tryParse(_priceController.text.trim()) ?? 0.0;

      final sub = PtSubscription(
        memberId: _selectedMember!['id'] as int,
        memberName: _selectedMember!['name'] as String,
        memberPhone: _selectedMember!['phone'] as String?,
        memberCode: (_selectedMember!['code'] as String?) ?? _selectedMember!['id'].toString(),
        trainerId: _selectedTrainer!.id!,
        trainerName: _selectedTrainer!.name,
        packageType: _packageType,
        totalSessions: sessions,
        completedSessions: 0,
        price: price,
        startDate: DateFormat('yyyy-MM-dd').format(_startDate),
        endDate: DateFormat('yyyy-MM-dd').format(_endDate),
        status: 'نشط',
        notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
      );

      widget.onAdd(sub);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final startStr = DateFormat('yyyy-MM-dd').format(_startDate);
    final endStr = DateFormat('yyyy-MM-dd').format(_endDate);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 520),
        padding: const EdgeInsets.all(24),
        child: _isLoadingMembers
            ? const Center(heightFactor: 4, child: CircularProgressIndicator())
            : Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.fitness_center_rounded, color: Colors.deepPurple, size: 26),
                              SizedBox(width: 10),
                              Text(
                                'اشتراك تدريب خاص جديد (PT)',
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
                      const SizedBox(height: 18),

                      // Member Dropdown
                      const Text('اختر المشترك *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<Map<String, dynamic>>(
                        initialValue: _selectedMember,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.person_outline),
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        items: _members.map((m) {
                          final code = m['code'] != null ? ' (${m['code']})' : '';
                          return DropdownMenuItem(
                            value: m,
                            child: Text('${m['name']}$code'),
                          );
                        }).toList(),
                        onChanged: (val) => setState(() => _selectedMember = val),
                      ),
                      const SizedBox(height: 14),

                      // Trainer Dropdown
                      const Text('اختر المدرب (Trainer) *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<Trainer>(
                        initialValue: _selectedTrainer,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.sports_rounded),
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        items: widget.trainers.map((t) {
                          return DropdownMenuItem(
                            value: t,
                            child: Text('${t.name} - ${t.specialty ?? ''}'),
                          );
                        }).toList(),
                        onChanged: (val) => setState(() => _selectedTrainer = val),
                      ),
                      const SizedBox(height: 16),

                      // Preset Packages
                      const Text('باقة الحصص', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: _presetPackages.map((pkg) {
                          final isSelected = _packageType == pkg['name'];
                          return ChoiceChip(
                            label: Text('${pkg['name']} (${pkg['price']} ${sl<GymProfileService>().profile.currency})'),
                            selected: isSelected,
                            selectedColor: Colors.deepPurple.withValues(alpha: 0.2),
                            labelStyle: TextStyle(
                              color: isSelected ? Colors.deepPurple : Colors.black87,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            ),
                            onSelected: (_) => _onPackageSelected(pkg),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),

                      // Sessions and Price row
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('عدد الحصص الإجمالي *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: _sessionsController,
                                  keyboardType: TextInputType.number,
                                  validator: (v) => (v == null || int.tryParse(v) == null) ? 'أدخل عدداً صحيحاً' : null,
                                  decoration: const InputDecoration(
                                    suffixText: 'حصة',
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('سعر الباقة (إيراد) *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: _priceController,
                                  keyboardType: TextInputType.number,
                                  validator: (v) => (v == null || double.tryParse(v) == null) ? 'أدخل السعر' : null,
                                  decoration: InputDecoration(
                                    suffixText: sl<GymProfileService>().profile.currency,
                                    isDense: true,
                                    border: const OutlineInputBorder(),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Dates row
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.grey.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('تاريخ البداية:', style: TextStyle(fontSize: 11, color: AppTheme.textLightColor)),
                                  Text(startStr, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.grey.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('تاريخ الانتهاء المرجعي:', style: TextStyle(fontSize: 11, color: AppTheme.textLightColor)),
                                  Text(endStr, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Notes
                      const Text('ملاحظات', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _notesController,
                        decoration: const InputDecoration(
                          hintText: 'الهدف من التمرين، قياسات العضو، إلخ...',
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
                            icon: const Icon(Icons.check_circle_outline, size: 18),
                            label: const Text('تسجيل الباقة وتحصيل المبلغ'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.deepPurple,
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
