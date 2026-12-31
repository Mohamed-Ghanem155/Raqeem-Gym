import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart';
import '../../domain/entities/trainer.dart';
import '../../domain/entities/pt_subscription.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/payment_method_field.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';
import 'manage_pt_packages_dialog.dart';
import '../../data/models/pt_package_model.dart';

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
  int? _selectedMemberId;
  int? _selectedTrainerId;

  String _packageType = '12 حصة';
  int _packageSessions = 12;
  String _paymentMethod = 'نقدي';
  late TextEditingController _sessionsController;
  late TextEditingController _priceController;
  late TextEditingController _notesController;

  final DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now().add(const Duration(days: 35));

  List<PtPackageModel> _dbPackages = [];

  Future<void> _loadPackages() async {
    try {
      final db = sl<Database>();
      final rows = await db.query(
        'pt_packages',
        where: "status = 'نشط'",
        orderBy: 'sessionsCount ASC',
      );
      if (rows.isNotEmpty) {
        setState(() {
          _dbPackages = rows.map((r) => PtPackageModel.fromJson(r)).toList();
        });
      }
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    _sessionsController = TextEditingController(text: '12');
    _priceController = TextEditingController(text: '850');
    _notesController = TextEditingController();

    if (widget.trainers.isNotEmpty) {
      _selectedTrainerId = widget.trainers.first.id;
    }
    _loadMembers();
    _loadPackages();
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
          final exists = _members.any((m) => m['id'] == _selectedMemberId);
          if (!exists) {
            _selectedMemberId = _members.first['id'] as int?;
          }
        } else {
          _selectedMemberId = null;
        }
        _isLoadingMembers = false;
      });
    } catch (_) {
      setState(() => _isLoadingMembers = false);
    }
  }

  void _onPackageSelected(PtPackageModel pkg) {
    setState(() {
      _packageType = pkg.name;
      _packageSessions = pkg.sessionsCount;
      _sessionsController.text = pkg.sessionsCount.toString();
      _priceController.text = pkg.price.toStringAsFixed(2);
      _endDate = _startDate.add(Duration(days: pkg.validityDays));
    });
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      if (_selectedMemberId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('يرجى اختيار المشترك'), backgroundColor: Colors.red),
        );
        return;
      }
      if (_selectedTrainerId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('يرجى اختيار المدرب'), backgroundColor: Colors.red),
        );
        return;
      }

      final selectedMember = _members.firstWhere(
        (m) => m['id'] == _selectedMemberId,
        orElse: () => {},
      );
      if (selectedMember.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('بيانات المشترك غير صحيحة'), backgroundColor: Colors.red),
        );
        return;
      }

      final selectedTrainer = widget.trainers.cast<Trainer?>().firstWhere(
        (t) => t?.id == _selectedTrainerId,
        orElse: () => null,
      );
      if (selectedTrainer == null || selectedTrainer.id == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('بيانات المدرب غير صحيحة'), backgroundColor: Colors.red),
        );
        return;
      }

      final sessions = int.tryParse(_sessionsController.text.trim()) ?? 12;
      final price = double.tryParse(_priceController.text.trim()) ?? 0.0;
      // الوسم يعكس العدد الفعلي المخصص: تخصيص 10 من باقة 12 ما يتسجلش «12 حصة».
      final packageType =
          sessions == _packageSessions ? _packageType : '$sessions حصة';

      final sub = PtSubscription(
        memberId: selectedMember['id'] as int,
        memberName: selectedMember['name'] as String,
        memberPhone: selectedMember['phone'] as String?,
        memberCode: (selectedMember['code'] as String?) ?? selectedMember['id'].toString(),
        trainerId: selectedTrainer.id!,
        trainerName: selectedTrainer.name,
        packageType: packageType,
        totalSessions: sessions,
        completedSessions: 0,
        price: price,
        startDate: DateFormat('yyyy-MM-dd').format(_startDate),
        endDate: DateFormat('yyyy-MM-dd').format(_endDate),
        status: 'نشط',
        notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
        paymentMethod: _paymentMethod,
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
                          const Flexible(
                            child: Row(
                              children: [
                                Icon(Icons.fitness_center_rounded, color: Colors.deepPurple, size: 26),
                                SizedBox(width: 10),
                                Flexible(
                                  child: Text(
                                    'اشتراك تدريب خاص جديد (PT)',
                                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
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

                      // Member Dropdown
                      const Text('اختر المشترك *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<int>(
                        initialValue: _members.any((m) => m['id'] == _selectedMemberId)
                            ? _selectedMemberId
                            : null,
                        hint: const Text('اختر المشترك'),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.person_outline),
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        items: _members.map((m) {
                          final code = m['code'] != null ? ' (${m['code']})' : '';
                          return DropdownMenuItem<int>(
                            value: m['id'] as int,
                            child: Text('${m['name']}$code'),
                          );
                        }).toList(),
                        onChanged: (val) => setState(() => _selectedMemberId = val),
                        validator: (val) => val == null ? 'يرجى اختيار المشترك' : null,
                      ),
                      const SizedBox(height: 14),

                      // Trainer Dropdown
                      const Text('اختر المدرب (Trainer) *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<int>(
                        initialValue: widget.trainers.any((t) => t.id == _selectedTrainerId)
                            ? _selectedTrainerId
                            : null,
                        hint: const Text('اختر المدرب'),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.sports_rounded),
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        items: widget.trainers.map((t) {
                          final spec = (t.specialty != null && t.specialty!.isNotEmpty) ? ' - ${t.specialty}' : '';
                          return DropdownMenuItem<int>(
                            value: t.id,
                            child: Text('${t.name}$spec'),
                          );
                        }).toList(),
                        onChanged: (val) => setState(() => _selectedTrainerId = val),
                        validator: (val) => val == null ? 'يرجى اختيار المدرب' : null,
                      ),
                      const SizedBox(height: 16),

                      // Preset Packages
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Flexible(child: Text('باقة الحصص أو السيشن *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
                          TextButton.icon(
                            onPressed: () {
                              showDialog(
                                context: context,
                                builder: (_) => ManagePtPackagesDialog(
                                  onPackagesChanged: _loadPackages,
                                ),
                              );
                            },
                            icon: const Icon(Icons.settings_outlined, size: 16),
                            label: const Text('إدارة وتعديل الأسعار', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: _dbPackages.map((pkg) {
                          final isSelected = _packageType == pkg.name;
                          return ChoiceChip(
                            avatar: pkg.isSingleSession
                                ? const Icon(Icons.timer_outlined, size: 16, color: Colors.orange)
                                : const Icon(Icons.fitness_center_rounded, size: 16, color: Colors.deepPurple),
                            label: Text('${pkg.name} (${pkg.price.toStringAsFixed(2)} ${sl<GymProfileService>().profile.currency})'),
                            selected: isSelected,
                            selectedColor: pkg.isSingleSession
                                ? Colors.orange.withValues(alpha: 0.2)
                                : Colors.deepPurple.withValues(alpha: 0.2),
                            labelStyle: TextStyle(
                              color: isSelected
                                  ? (pkg.isSingleSession ? Colors.orange.shade900 : Colors.deepPurple)
                                  : Colors.black87,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              fontSize: 12,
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
                                  validator: (v) {
                                    final sessions = int.tryParse(v?.trim() ?? '');
                                    return (sessions == null || sessions <= 0)
                                        ? 'أدخل عدد حصص أكبر من صفر'
                                        : null;
                                  },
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
                                  validator: (v) {
                                    final price = double.tryParse(v?.trim() ?? '');
                                    return (price == null || !price.isFinite || price < 0)
                                        ? 'أدخل سعراً صحيحاً صفراً أو أكثر'
                                        : null;
                                  },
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
                      PaymentMethodField(
                        value: _paymentMethod,
                        onChanged: (v) => setState(() => _paymentMethod = v),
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
                          Flexible(
                            child: ElevatedButton.icon(
                            onPressed: _submit,
                            icon: const Icon(Icons.check_circle_outline, size: 18),
                            label: const Text('تسجيل الباقة وتحصيل المبلغ', overflow: TextOverflow.ellipsis),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.deepPurple,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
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
