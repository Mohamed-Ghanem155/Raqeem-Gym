import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';
import '../../data/models/pt_package_model.dart';

class ManagePtPackagesDialog extends StatefulWidget {
  final VoidCallback onPackagesChanged;

  const ManagePtPackagesDialog({super.key, required this.onPackagesChanged});

  @override
  State<ManagePtPackagesDialog> createState() => _ManagePtPackagesDialogState();
}

class _ManagePtPackagesDialogState extends State<ManagePtPackagesDialog> {
  List<PtPackageModel> _packages = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadPackages();
  }

  Future<void> _loadPackages() async {
    try {
      final db = sl<Database>();
      final rows = await db.query(
        'pt_packages',
        where: "status = 'نشط'",
        orderBy: 'sessionsCount ASC',
      );
      setState(() {
        _packages = rows.map((r) => PtPackageModel.fromJson(r)).toList();
        _isLoading = false;
      });
    } catch (_) {
      setState(() => _isLoading = false);
    }
  }

  void _showAddEditPackageDialog([PtPackageModel? pkg]) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: pkg?.name ?? '');
    final sessionsCtrl = TextEditingController(text: pkg?.sessionsCount.toString() ?? '12');
    final priceCtrl = TextEditingController(text: pkg?.price.toStringAsFixed(2) ?? '850');
    final daysCtrl = TextEditingController(text: pkg?.validityDays.toString() ?? '30');
    final commCtrl = TextEditingController(text: pkg?.trainerCommission.toStringAsFixed(2) ?? '250');
    final notesCtrl = TextEditingController(text: pkg?.notes ?? '');
    bool isSingle = pkg?.isSingleSession ?? false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(pkg == null ? 'إضافة باقة تدريب خاص جديدة' : 'تعديل الباقة'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CheckboxListTile(
                    title: const Text('حضور بالسيشن (حصة واحدة فردية)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    value: isSingle,
                    activeColor: Colors.deepPurple,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (val) {
                      setDialogState(() {
                        isSingle = val ?? false;
                        if (isSingle) {
                          sessionsCtrl.text = '1';
                          daysCtrl.text = '7';
                          if (nameCtrl.text.isEmpty || nameCtrl.text.contains('باقة')) {
                            nameCtrl.text = 'حصة فردية (بالسيشن)';
                          }
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'اسم الباقة / السيشن *',
                      hintText: 'مثال: باقة 12 حصة، حصة فردية...',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => v == null || v.trim().isEmpty ? 'يرجى إدخال اسم الباقة' : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: sessionsCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'عدد الحصص *',
                            suffixText: 'حصة',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) => (v == null || int.tryParse(v) == null || int.parse(v) <= 0) ? 'أدخل عدداً صحيحاً' : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: priceCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'سعر الباقة *',
                            suffixText: sl<GymProfileService>().profile.currency,
                            isDense: true,
                            border: const OutlineInputBorder(),
                          ),
                          validator: (v) => (v == null || double.tryParse(v) == null) ? 'أدخل السعر' : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: daysCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'صلاحية الباقة *',
                            suffixText: 'يوم',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) => (v == null || int.tryParse(v) == null) ? 'أدخل الأيام' : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: commCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'عمولة المدرب',
                            suffixText: sl<GymProfileService>().profile.currency,
                            isDense: true,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'ملاحظات وتفاصيل الباقة',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () async {
                if (formKey.currentState!.validate()) {
                  final db = sl<Database>();
                  final data = {
                    'name': nameCtrl.text.trim(),
                    'sessionsCount': int.parse(sessionsCtrl.text.trim()),
                    'price': double.parse(priceCtrl.text.trim()),
                    'validityDays': int.tryParse(daysCtrl.text.trim()) ?? 30,
                    'trainerCommission': double.tryParse(commCtrl.text.trim()) ?? 0.0,
                    'isSingleSession': isSingle ? 1 : 0,
                    'notes': notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                    'status': 'نشط',
                  };

                  if (pkg == null) {
                    await db.insert('pt_packages', data);
                  } else {
                    await db.update('pt_packages', data, where: 'id = ?', whereArgs: [pkg.id]);
                  }

                  if (ctx.mounted) {
                    Navigator.pop(ctx);
                  }
                  if (mounted) {
                    _loadPackages();
                    widget.onPackagesChanged();
                  }
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.deepPurple, foregroundColor: Colors.white),
              child: const Text('حفظ الباقة'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deletePackage(PtPackageModel pkg) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الباقة'),
        content: Text('هل أنت متأكد من حذف "${pkg.name}"؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirm == true && pkg.id != null) {
      final db = sl<Database>();
      await db.update('pt_packages', {'status': 'غير نشط'}, where: 'id = ?', whereArgs: [pkg.id]);
      _loadPackages();
      widget.onPackagesChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = sl<GymProfileService>().profile.currency;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 650),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.price_change_rounded, color: Colors.deepPurple, size: 28),
                    SizedBox(width: 10),
                    Text(
                      'إدارة باقات وتسعير التدريب الخاص (PT)',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'حدد أسعار الحصص الفردية (بالسيشن) أو الباقات الشهرية والمكثفة ونسب عمولات المدربين',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                ElevatedButton.icon(
                  onPressed: () => _showAddEditPackageDialog(),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('إضافة باقة جديدة'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepPurple,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_isLoading)
              const Center(heightFactor: 3, child: CircularProgressIndicator())
            else if (_packages.isEmpty)
              const Center(
                heightFactor: 3,
                child: Text('لا توجد باقات مسجلة حالياً', style: TextStyle(color: Colors.grey)),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 380),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _packages.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final pkg = _packages[index];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      leading: CircleAvatar(
                        backgroundColor: pkg.isSingleSession
                            ? Colors.orange.withValues(alpha: 0.15)
                            : Colors.deepPurple.withValues(alpha: 0.15),
                        child: Icon(
                          pkg.isSingleSession ? Icons.timer_outlined : Icons.fitness_center_rounded,
                          color: pkg.isSingleSession ? Colors.orange.shade800 : Colors.deepPurple,
                          size: 20,
                        ),
                      ),
                      title: Row(
                        children: [
                          Text(pkg.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          if (pkg.isSingleSession) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.orange.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text('حضور بالسيشن', style: TextStyle(fontSize: 10, color: Colors.orange, fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ],
                      ),
                      subtitle: Text(
                        '${pkg.sessionsCount} حصة • صلاحية ${pkg.validityDays} يوم • عمولة المدرب: ${pkg.trainerCommission.toStringAsFixed(2)} $currency',
                        style: const TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${pkg.price.toStringAsFixed(2)} $currency',
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Colors.deepPurple),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.blue),
                            tooltip: 'تعديل',
                            onPressed: () => _showAddEditPackageDialog(pkg),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                            tooltip: 'حذف',
                            onPressed: () => _deletePackage(pkg),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('إغلاق'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
