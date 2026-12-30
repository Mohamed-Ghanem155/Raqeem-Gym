import 'package:flutter/material.dart';
import '../../../../core/models/app_user.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/services/shift_service.dart';
import '../../../../injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';

class OpenShiftDialog extends StatefulWidget {
  final VoidCallback? onOpened;

  const OpenShiftDialog({super.key, this.onOpened});

  @override
  State<OpenShiftDialog> createState() => _OpenShiftDialogState();
}

class _OpenShiftDialogState extends State<OpenShiftDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _cashierController;
  late final TextEditingController _phoneController;
  final TextEditingController _openingCashController =
      TextEditingController(text: '0.0');

  int? _cashierId;
  AppUser? _currentUser;
  List<AppUser> _users = [];
  bool _manualName = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _currentUser = sl<AuthService>().currentUser;
    _cashierController = TextEditingController(
      text: _currentUser?.displayName ?? 'كاشير الاستقبال',
    );
    _phoneController = TextEditingController(
      text: _currentUser?.phone ?? '',
    );
    _cashierId = _currentUser?.id;
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    try {
      final users = await sl<AuthService>().getAllUsers();
      if (!mounted) return;
      setState(() {
        _users = users.where((u) => u.isActive && u.id != null).toList();
      });
    } catch (_) {
      // لو فشل التحميل يفضل الإدخال اليدوي شغال زي ما هو.
    }
  }

  void _selectCashier(int? value) {
    setState(() {
      if (value == null || value == -1) {
        _manualName = true;
        _cashierId = null;
        return;
      }
      _manualName = false;
      final selected = _users.firstWhere((u) => u.id == value);
      _cashierId = selected.id;
      _cashierController.text = selected.displayName;
      _phoneController.text = selected.phone ?? '';
    });
  }

  @override
  void dispose() {
    _cashierController.dispose();
    _phoneController.dispose();
    _openingCashController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      final openingCash =
          double.tryParse(_openingCashController.text.trim()) ?? 0.0;
      final phone = _phoneController.text.trim();
      await sl<ShiftService>().openShift(
        cashierName: _cashierController.text.trim(),
        cashierId: _cashierId,
        cashierPhone: phone.isEmpty ? null : phone,
        openingCash: openingCash,
      );

      if (mounted) {
        Navigator.pop(context);
        widget.onOpened?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم فتح الوردية وتفعيل تسجيل الخزينة بنجاح! 🟢'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('فشل فتح الوردية: $e'),
              backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = sl<GymProfileService>().profile.currency;
    final user = _currentUser;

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
              // ─── Header ───────────────────────────────────────────────────
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.point_of_sale,
                        color: Colors.green, size: 28),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('بدء وردية جديدة',
                            style: TextStyle(
                                fontSize: 20, fontWeight: FontWeight.bold)),
                        Text('تسجيل رصيد بداية الدرج واسم مستلم الشيفت',
                            style:
                                TextStyle(fontSize: 12, color: Colors.grey)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // ─── Logged-in user info chip ──────────────────────────────────
              if (user != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: Colors.blue.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        user.isAdmin
                            ? Icons.admin_panel_settings
                            : user.isTrainer
                                ? Icons.fitness_center
                                : Icons.support_agent,
                        color: Colors.blue.shade700,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${user.roleText}  •  ${user.username}',
                          style: TextStyle(
                            color: Colors.blue.shade800,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Icon(Icons.verified_user,
                          color: Colors.green, size: 16),
                    ],
                  ),
                ),
              const SizedBox(height: 16),

              // ─── Cashier name (choices from system users) ─────────────────
              if (_users.isNotEmpty) ...[
                DropdownButtonFormField<int>(
                  initialValue: _manualName ? -1 : _cashierId,
                  decoration: const InputDecoration(
                    labelText: 'اسم الكاشير أو مستلم الوردية *',
                    prefixIcon: Icon(Icons.person),
                    border: OutlineInputBorder(),
                    helperText: 'اختار من مستخدمي النظام',
                  ),
                  items: [
                    ..._users.map(
                      (u) => DropdownMenuItem<int>(
                        value: u.id,
                        child: Text('${u.displayName} — ${u.roleText}'),
                      ),
                    ),
                    const DropdownMenuItem<int>(
                      value: -1,
                      child: Text('اسم تاني (كتابة يدوية)'),
                    ),
                  ],
                  onChanged: _selectCashier,
                  validator: (v) =>
                      v == null ? 'يرجى اختيار الكاشير' : null,
                ),
                if (_manualName) ...[
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _cashierController,
                    decoration: const InputDecoration(
                      labelText: 'اكتب اسم الكاشير *',
                      prefixIcon: Icon(Icons.edit),
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty)
                            ? 'يرجى إدخال اسم الكاشير'
                            : null,
                  ),
                ],
              ] else
                TextFormField(
                  controller: _cashierController,
                  decoration: const InputDecoration(
                    labelText: 'اسم الكاشير أو مستلم الوردية *',
                    prefixIcon: Icon(Icons.person),
                    border: OutlineInputBorder(),
                    helperText: 'مُعبَّأ تلقائياً من حسابك — يمكنك التعديل',
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty)
                          ? 'يرجى إدخال اسم الكاشير'
                          : null,
                ),
              const SizedBox(height: 14),

              // ─── Cashier phone ────────────────────────────────────────────
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'رقم هاتف الكاشير (اختياري)',
                  prefixIcon: Icon(Icons.phone_android),
                  border: OutlineInputBorder(),
                  helperText: 'يُطبع في تقرير Z-Report لتسهيل التواصل',
                ),
              ),
              const SizedBox(height: 14),

              // ─── Opening cash ─────────────────────────────────────────────
              TextFormField(
                controller: _openingCashController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'رصيد بداية الدرج (العهدة النقدية) *',
                  suffixText: currency,
                  prefixIcon: const Icon(Icons.money),
                  border: const OutlineInputBorder(),
                  helperText:
                      'المبلغ النقدي الموجود فعلياً داخل الدرج قبل بدء المعاملات',
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'يرجى إدخال المبلغ';
                  final amount = double.tryParse(v.trim());
                  if (amount == null || !amount.isFinite || amount < 0) {
                    return 'أدخل مبلغاً صحيحاً صفراً أو أكثر';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),

              // ─── Actions ──────────────────────────────────────────────────
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('إلغاء'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isLoading ? null : _submit,
                      icon: _isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.check_circle_outline),
                      label: const Text('بدء الوردية الآن'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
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
