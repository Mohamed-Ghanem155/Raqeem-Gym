import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../../../core/services/gym_branches_service.dart';
import '../../../../core/services/audit_log_service.dart';
import '../../../../core/utils/input_validators.dart';
import '../../../../core/widgets/dialog_error_text.dart';
import '../../../../injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';

/// مصدر واحد لأسماء أنواع الصالات — يُستخدم في القائمة وفي العرض.
const Map<String, String> kHallTypeLabels = {
  'fitness': 'حديد وأجهزة كمال أجسام',
  'cardio': 'كارديو ولياقة بدنية',
  'studio': 'قاعة تمارين جماعية (Studio)',
  'boxing': 'ملاكمة وفنون قتالية (CrossFit)',
  'lockers': 'غرفة دواليب وخزائن المشتركين',
  'spa': 'ساونا وسبا وجاكوزي',
};

class BranchesAndHallsCard extends StatefulWidget {
  const BranchesAndHallsCard({super.key});

  @override
  State<BranchesAndHallsCard> createState() => _BranchesAndHallsCardState();
}

class _BranchesAndHallsCardState extends State<BranchesAndHallsCard> {
  final _service = sl<GymBranchesService>();
  List<GymBranch> _branches = [];
  List<GymHall> _halls = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final branches = await _service.getBranches();
      final halls = await _service.getHalls();
      if (mounted) {
        setState(() {
          _branches = branches;
          _halls = halls;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(InputValidators.friendlyError(e, fallback: 'تعذّر تحميل الفروع والصالات — أعد فتح الصفحة وحاول مرة أخرى')), backgroundColor: Colors.red),
        );
      }
    }
  }

  IconData _getHallIcon(String type) {
    switch (type) {
      case 'cardio':
        return Icons.directions_run_rounded;
      case 'studio':
        return Icons.groups_rounded;
      case 'boxing':
        return Icons.sports_mma_rounded;
      case 'lockers':
        return Icons.lock_outline_rounded;
      case 'spa':
        return Icons.hot_tub_rounded;
      case 'fitness':
      default:
        return Icons.fitness_center_rounded;
    }
  }

  String _getHallTypeName(String type) => kHallTypeLabels[type] ?? kHallTypeLabels['fitness']!;

  MaterialColor _getHallColor(String type) {
    switch (type) {
      case 'cardio':
        return Colors.orange;
      case 'studio':
        return Colors.purple;
      case 'boxing':
        return Colors.red;
      case 'lockers':
        return Colors.blue;
      case 'spa':
        return Colors.teal;
      case 'fitness':
      default:
        return Colors.indigo;
    }
  }

  void _showBranchDialog({GymBranch? branchToEdit}) {
    final isEditing = branchToEdit != null;
    final nameCtrl = TextEditingController(text: branchToEdit?.name ?? '');
    final phoneCtrl = TextEditingController(text: branchToEdit?.phone ?? '');
    final addressCtrl = TextEditingController(text: branchToEdit?.address ?? '');
    final notesCtrl = TextEditingController(text: branchToEdit?.notes ?? '');
    bool isMain = branchToEdit?.isMain ?? (_branches.isEmpty);
    String? error;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(isEditing ? Icons.edit_location_alt_rounded : Icons.add_business_rounded, color: Colors.teal),
              const SizedBox(width: 8),
              Text(isEditing ? 'تعديل بيانات الفرع' : 'إضافة فرع جديد للجيم'),
            ],
          ),
          content: SingleChildScrollView(
            child: SizedBox(
              width: PlatformUtils.dialogWidth(context, 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'اسم الفرع *',
                      hintText: 'مثال: الفرع الرئيسي، فرع المعادي...',
                      prefixIcon: Icon(Icons.storefront_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'رقم هاتف الفرع',
                      prefixIcon: Icon(Icons.phone_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: addressCtrl,
                    decoration: const InputDecoration(
                      labelText: 'عنوان الفرع',
                      prefixIcon: Icon(Icons.location_on_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    title: const Text('تعيين كفرع رئيسي بالجيم ⭐'),
                    subtitle: const Text('سيظهر كفرع افتراضي في التقارير والعمليات اليومية'),
                    value: isMain,
                    activeThumbColor: Colors.teal,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (val) => setDialogState(() => isMain = val),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'ملاحظات إضافية (اختياري)',
                      prefixIcon: Icon(Icons.notes_rounded),
                    ),
                  ),
                  DialogErrorText(message: error),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white),
              onPressed: () async {
                final name = nameCtrl.text.trim();
                final validation = name.isEmpty
                    ? 'يرجى كتابة اسم الفرع'
                    : InputValidators.phoneError(phoneCtrl.text);
                if (validation != null) {
                  setDialogState(() => error = validation);
                  return;
                }
                final duplicate = _branches.any(
                  (b) => b.id != branchToEdit?.id && b.name.trim().toLowerCase() == name.toLowerCase(),
                );
                if (duplicate) {
                  setDialogState(
                      () => error = 'يوجد فرع بنفس الاسم بالفعل');
                  return;
                }
                final mainCount = _branches.where((b) => b.isMain).length;
                if (isEditing && branchToEdit.isMain && !isMain && mainCount <= 1) {
                  setDialogState(() => error =
                      'لا يمكن إلغاء الفرع الرئيسي الوحيد — عيّن فرعًا آخر رئيسيًا أولًا');
                  return;
                }

                try {
                if (isEditing) {
                  await _service.updateBranch(
                    GymBranch(
                      id: branchToEdit.id,
                      name: name,
                      phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
                      address: addressCtrl.text.trim().isEmpty ? null : addressCtrl.text.trim(),
                      isMain: isMain,
                      notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                    ),
                  );
                } else {
                  await _service.addBranch(
                    name: name,
                    phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
                    address: addressCtrl.text.trim().isEmpty ? null : addressCtrl.text.trim(),
                    isMain: isMain,
                    notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                  );
                }

                } catch (e) {
                  setDialogState(() => error = InputValidators.friendlyError(e,
                      fallback: 'تعذّر حفظ الفرع — راجع البيانات وحاول مرة أخرى'));
                  return;
                }
                await sl<AuditLogService>().log(
                  action: isEditing ? 'branch_update' : 'branch_create',
                  entityType: 'branch',
                  entityId: isEditing ? branchToEdit.id?.toString() : null,
                  details: 'الفرع: $name${isMain ? ' (رئيسي)' : ''}',
                );
                if (ctx.mounted) Navigator.pop(ctx);
                _loadData();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(isEditing
                        ? 'تم حفظ بيانات الفرع "$name" بنجاح'
                        : 'تمت إضافة الفرع "$name" بنجاح'),
                    backgroundColor: Colors.teal,
                  ));
                }
              },
              child: Text(isEditing ? 'حفظ التعديلات' : 'إضافة الفرع'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      nameCtrl.dispose();
      phoneCtrl.dispose();
      addressCtrl.dispose();
      notesCtrl.dispose();
    });
  }

  void _showHallDialog({required int branchId, required String branchName, GymHall? hallToEdit}) {
    final isEditing = hallToEdit != null;
    final nameCtrl = TextEditingController(text: hallToEdit?.name ?? '');
    final capCtrl = TextEditingController(text: (hallToEdit?.capacity ?? 30).toString());
    final notesCtrl = TextEditingController(text: hallToEdit?.notes ?? '');
    String selectedType = hallToEdit?.type ?? 'fitness';
    String? error;

    final types = kHallTypeLabels.entries
        .map((e) => <String, String>{'key': e.key, 'label': e.value})
        .toList();

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(isEditing ? Icons.edit_rounded : Icons.add_rounded, color: Colors.teal),
              const SizedBox(width: 8),
              Text(isEditing ? 'تعديل الصالة / القاعة' : 'إضافة صالة / قاعة جديدة'),
            ],
          ),
          content: SingleChildScrollView(
            child: SizedBox(
              width: PlatformUtils.dialogWidth(context, 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.teal.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.teal.shade200),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.storefront_rounded, size: 18, color: Colors.teal),
                        const SizedBox(width: 8),
                        Text('الفرع: $branchName', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'اسم الصالة أو القاعة *',
                      hintText: 'مثال: صالة اللياقة 1، قاعة الزومبا، صالة الأيروبكس...',
                      prefixIcon: Icon(Icons.fitness_center_rounded),
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    key: ValueKey('hall-type-$selectedType'),
                    initialValue: selectedType,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'نوع وتخصص الصالة',
                      prefixIcon: Icon(Icons.category_rounded),
                    ),
                    items: types.map((t) {
                      return DropdownMenuItem(value: t['key'] as String, child: Text(t['label'] as String));
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setDialogState(() => selectedType = val);
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: capCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'الطاقة الاستيعابية القصوى (عدد المتدربين)',
                      prefixIcon: Icon(Icons.people_alt_rounded),
                      suffixText: 'شخص',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'ملاحظات وتجهيزات الصالة (اختياري)',
                      prefixIcon: Icon(Icons.notes_rounded),
                    ),
                  ),
                  DialogErrorText(message: error),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white),
              onPressed: () async {
                final name = nameCtrl.text.trim();
                final capacity = int.tryParse(capCtrl.text.trim()) ?? 30;
                if (name.isEmpty) {
                  setDialogState(() => error = 'يرجى إدخال اسم الصالة');
                  return;
                }
                if (capacity <= 0) {
                  setDialogState(() => error =
                      'الطاقة الاستيعابية يجب أن تكون أكبر من صفر');
                  return;
                }
                final duplicate = _halls.any(
                  (h) => h.id != hallToEdit?.id && h.branchId == branchId && h.name.trim().toLowerCase() == name.toLowerCase(),
                );
                if (duplicate) {
                  setDialogState(() =>
                      error = 'توجد صالة بنفس الاسم في هذا الفرع بالفعل');
                  return;
                }

                try {
                if (isEditing) {
                  await _service.updateHall(
                    GymHall(
                      id: hallToEdit.id,
                      branchId: branchId,
                      branchName: branchName,
                      name: name,
                      type: selectedType,
                      capacity: capacity,
                      notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                    ),
                  );
                } else {
                  await _service.addHall(
                    branchId: branchId,
                    branchName: branchName,
                    name: name,
                    type: selectedType,
                    capacity: capacity,
                    notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                  );
                }

                } catch (e) {
                  setDialogState(() => error = InputValidators.friendlyError(e,
                      fallback: 'تعذّرت إضافة الصالة — راجع البيانات وحاول مرة أخرى'));
                  return;
                }
                await sl<AuditLogService>().log(
                  action: isEditing ? 'hall_update' : 'hall_create',
                  entityType: 'hall',
                  entityId: isEditing ? hallToEdit.id?.toString() : null,
                  details: '$branchName / $name — ${kHallTypeLabels[selectedType] ?? selectedType}',
                );
                if (ctx.mounted) Navigator.pop(ctx);
                _loadData();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(isEditing
                        ? 'تم حفظ الصالة "$name" في فرع $branchName بنجاح'
                        : 'تمت إضافة الصالة "$name" إلى فرع $branchName بنجاح'),
                    backgroundColor: Colors.teal,
                  ));
                }
              },
              child: Text(isEditing ? 'حفظ الصالة' : 'إضافة الصالة'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      nameCtrl.dispose();
      capCtrl.dispose();
      notesCtrl.dispose();
    });
  }

  Future<void> _deleteBranch(GymBranch branch) async {
    if (_branches.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لا يمكن حذف الفرع الوحيد بالجيم!'), backgroundColor: Colors.orange),
      );
      return;
    }

    if (branch.isMain && !_branches.any((b) => b.id != branch.id && b.isMain)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('عيّن فرعاً آخر رئيسياً قبل حذف الفرع الرئيسي'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الفرع'),
        content: Text('هل أنت متأكد من حذف فرع "${branch.name}" وجميع الصالات التابعة له؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('تأكيد الحذف'),
          ),
        ],
      ),
    );

    if (confirmed == true && branch.id != null) {
      await _service.deleteBranch(branch.id!);
      await sl<AuditLogService>().log(
        action: 'branch_delete',
        entityType: 'branch',
        entityId: branch.id.toString(),
        details: 'حذف الفرع "${branch.name}" وكل صالاته',
      );
      _loadData();
    }
  }

  Future<void> _deleteHall(GymHall hall) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الصالة'),
        content: Text('هل أنت متأكد من حذف صالة "${hall.name}"؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('تأكيد الحذف'),
          ),
        ],
      ),
    );

    if (confirmed == true && hall.id != null) {
      await _service.deleteHall(hall.id!);
      await sl<AuditLogService>().log(
        action: 'hall_delete',
        entityType: 'hall',
        entityId: hall.id.toString(),
        details: 'حذف الصالة "${hall.name}"',
      );
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const CustomCardWidget(
        child: Center(heightFactor: 3, child: CircularProgressIndicator()),
      );
    }

    return CustomCardWidget(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.apartment_rounded, color: Colors.teal, size: 26),
                  SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'إدارة فروع الجيم والصالات الرياضية (Branches & Halls) 🏢🏋️',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'تحديد الفروع والصالات المتاحة لحصص التمارين الجماعية والخزائن ومنع تعارض الحجوزات',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
              ElevatedButton.icon(
                icon: const Icon(Icons.add_business_rounded, size: 18),
                label: const Text('إضافة فرع جديد'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => _showBranchDialog(),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Branches List
          if (_branches.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('لا توجد فروع مسجلة حالياً', style: TextStyle(color: Colors.grey)),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _branches.length,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final branch = _branches[index];
                // صالة قديمة بلا فرع أو بفرع محذوف تظهر تحت الفرع الرئيسي
                // بدل أن تختفي من الواجهة (C-D5).
                final branchIds = _branches.map((b) => b.id).toSet();
                final branchHalls = _halls
                    .where((h) =>
                        h.branchId == branch.id ||
                        (branch.isMain && !branchIds.contains(h.branchId)))
                    .toList();

                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: branch.isMain ? Colors.teal.shade300 : Colors.grey.withValues(alpha: 0.2),
                      width: branch.isMain ? 1.5 : 1.0,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Branch title bar
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Text(
                                branch.name,
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(width: 8),
                              if (branch.isMain)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.teal.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.star_rounded, size: 14, color: Colors.teal),
                                      SizedBox(width: 4),
                                      Text(
                                        'الفرع الرئيسي',
                                        style: TextStyle(color: Colors.teal, fontSize: 11, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                          Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit_rounded, size: 18, color: Colors.blue),
                                tooltip: 'تعديل بيانات الفرع',
                                onPressed: () => _showBranchDialog(branchToEdit: branch),
                              ),
                              if (_branches.length > 1)
                                IconButton(
                                  icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.red),
                                  tooltip: 'حذف الفرع',
                                  onPressed: () => _deleteBranch(branch),
                                ),
                            ],
                          ),
                        ],
                      ),

                      // Branch meta (phone, address)
                      if (branch.phone != null || branch.address != null) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            if (branch.phone != null) ...[
                              const Icon(Icons.phone_rounded, size: 13, color: Colors.grey),
                              const SizedBox(width: 4),
                              Text(branch.phone!, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                              const SizedBox(width: 14),
                            ],
                            if (branch.address != null) ...[
                              const Icon(Icons.location_on_rounded, size: 13, color: Colors.grey),
                              const SizedBox(width: 4),
                              Text(branch.address!, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                            ],
                          ],
                        ),
                      ],

                      const Divider(height: 24),

                      // Halls Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.meeting_room_rounded, size: 18, color: AppTheme.primaryColor),
                              const SizedBox(width: 6),
                              Text(
                                'الصالات والقاعات الرياضية (${branchHalls.length} صالة)',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                            ],
                          ),
                          TextButton.icon(
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('إضافة صالة للفرع'),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.teal,
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () => _showHallDialog(branchId: branch.id!, branchName: branch.name),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Halls List / Chips
                      if (branchHalls.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text('لم يتم تعريف صالات بعد لهذا الفرع', style: TextStyle(color: Colors.grey, fontSize: 12)),
                        )
                      else
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: branchHalls.map((hall) {
                            final color = _getHallColor(hall.type);
                            final icon = _getHallIcon(hall.type);

                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: color.withValues(alpha: 0.25)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(icon, size: 18, color: color),
                                  const SizedBox(width: 8),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        hall.name,
                                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color.shade900),
                                      ),
                                      Text(
                                        '${_getHallTypeName(hall.type)} • سعة ${hall.capacity} شخص',
                                        style: TextStyle(fontSize: 10, color: Colors.grey.shade700),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(width: 8),
                                  InkWell(
                                    onTap: () => _showHallDialog(
                                      branchId: branch.id!,
                                      branchName: branch.name,
                                      hallToEdit: hall,
                                    ),
                                    child: Icon(Icons.edit_rounded, size: 14, color: color.shade700),
                                  ),
                                  const SizedBox(width: 6),
                                  InkWell(
                                    onTap: () => _deleteHall(hall),
                                    child: const Icon(Icons.close_rounded, size: 15, color: Colors.red),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
