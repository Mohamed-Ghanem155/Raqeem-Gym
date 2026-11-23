import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/locker_service.dart';
import '../../../../core/services/gym_branches_service.dart';
import '../../../../injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';

class AddLockerDialog extends StatefulWidget {
  final VoidCallback? onAdded;

  const AddLockerDialog({super.key, this.onAdded});

  @override
  State<AddLockerDialog> createState() => _AddLockerDialogState();
}

class _AddLockerDialogState extends State<AddLockerDialog> {
  final _formKey = GlobalKey<FormState>();
  final _numberController = TextEditingController();
  String _selectedSection = 'صالة رجال';
  List<String> _availableSections = ['صالة رجال', 'صالة سيدات', 'قسم VIP', 'عام'];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    try {
      final db = sl<Database>();
      // 1. Get Next Locker Number automatically
      final rows = await db.query('lockers', columns: ['lockerNumber']);
      int maxNum = 0;
      for (final r in rows) {
        final str = (r['lockerNumber'] as String? ?? '').trim();
        final numPart = int.tryParse(str.replaceAll(RegExp(r'[^0-9]'), ''));
        if (numPart != null && numPart > maxNum) {
          maxNum = numPart;
        }
      }
      final nextNumber = maxNum > 0 ? maxNum + 1 : 101;

      // 2. Load configured Halls from branches
      final halls = await sl<GymBranchesService>().getHalls();
      final hallNames = halls.map((h) => h.name).toList();

      if (mounted) {
        setState(() {
          _numberController.text = nextNumber.toString();
          final mergedSections = {..._availableSections, ...hallNames}.toList();
          _availableSections = mergedSections;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _numberController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      await sl<LockerService>().addLocker(
        lockerNumber: _numberController.text.trim(),
        section: _selectedSection,
      );

      if (mounted) {
        Navigator.pop(context);
        widget.onAdded?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت إضافة الدولاب بنجاح! 🔑'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل إضافة الدولاب: $e'), backgroundColor: Colors.red),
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
        width: PlatformUtils.dialogWidth(context, 440),
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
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
                    child: const Icon(Icons.add_circle_outline, color: AppTheme.accentColor, size: 26),
                  ),
                  const SizedBox(width: 12),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('إضافة دولاب / خزانة جديدة', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      Text('تم تحديد الرقم التسلسلي التالي تلقائياً', style: TextStyle(fontSize: 11, color: Colors.grey)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Locker Number (Auto generated)
              TextFormField(
                controller: _numberController,
                keyboardType: TextInputType.text,
                decoration: InputDecoration(
                  labelText: 'رقم أو كود الدولاب *',
                  hintText: 'يتم احتسابه تلقائياً ويمكن تعديله',
                  prefixIcon: const Icon(Icons.pin),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                    tooltip: 'إعادة احتساب الرقم التلقائي',
                    onPressed: _loadInitialData,
                  ),
                  border: const OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'مطلوب إدخال رقم الدولاب' : null,
              ),
              const SizedBox(height: 16),

              // Section / Hall Selector
              DropdownButtonFormField<String>(
                initialValue: _selectedSection,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'القسم أو الصالة *',
                  prefixIcon: Icon(Icons.room_preferences),
                  border: OutlineInputBorder(),
                ),
                items: _availableSections.map((sec) {
                  return DropdownMenuItem(value: sec, child: Text(sec, overflow: TextOverflow.ellipsis));
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedSection = val);
                },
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
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accentColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('حفظ الدولاب'),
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
