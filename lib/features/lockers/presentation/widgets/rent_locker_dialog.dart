import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/services/locker_service.dart';
import '../../../../core/widgets/payment_method_field.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/locker.dart';
import 'package:gym/core/utils/platform_utils.dart';

class RentLockerDialog extends StatefulWidget {
  final Locker locker;
  final VoidCallback? onRented;

  const RentLockerDialog({
    super.key,
    required this.locker,
    this.onRented,
  });

  @override
  State<RentLockerDialog> createState() => _RentLockerDialogState();
}

class _RentLockerDialogState extends State<RentLockerDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _feeController = TextEditingController(text: '150');
  final _depositController = TextEditingController(text: '50');
  final _notesController = TextEditingController();

  int _selectedDurationMonths = 1;
  String _paymentMethod = 'نقدي';
  bool _isLoading = false;

  // Member selection
  List<Map<String, dynamic>> _members = [];
  int? _selectedMemberId;

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  Future<void> _loadMembers() async {
    try {
      final db = sl<Database>();
      final rows = await db.query(
        'members',
        columns: ['id', 'name', 'phone', 'code', 'status'],
        orderBy: 'name ASC',
      );
      if (mounted) {
        setState(() {
          _members = rows;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _feeController.dispose();
    _depositController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _onDurationChanged(int months) {
    setState(() {
      _selectedDurationMonths = months;
      if (months == 1) _feeController.text = '150';
      if (months == 3) _feeController.text = '400';
      if (months == 6) _feeController.text = '750';
      if (months == 12) _feeController.text = '1400';
    });
  }

  void _selectMember(Map<String, dynamic> member) {
    setState(() {
      _selectedMemberId = member['id'] as int?;
      _nameController.text = (member['name'] as String? ?? '').trim();
      _phoneController.text = (member['phone'] as String? ?? '').trim();
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      final now = DateTime.now();
      final endDate = DateTime(now.year, now.month + _selectedDurationMonths, now.day);
      final fee = double.tryParse(_feeController.text.trim()) ?? 0.0;
      final deposit = double.tryParse(_depositController.text.trim()) ?? 0.0;

      await sl<LockerService>().rentLocker(
        lockerId: widget.locker.id!,
        lockerNumber: widget.locker.lockerNumber,
        memberId: _selectedMemberId,
        memberName: _nameController.text.trim(),
        memberPhone: _phoneController.text.trim(),
        startDate: now,
        endDate: endDate,
        rentalFee: fee,
        depositFee: deposit,
        notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
        paymentMethod: _paymentMethod,
      );

      if (mounted) {
        Navigator.pop(context);
        widget.onRented?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم تأجير الدولاب ${widget.locker.lockerNumber} وتسجيل الإيراد بالخزينة بنجاح! 🔑'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل تأجير الدولاب: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = sl<GymProfileService>().profile.currency;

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
                      child: const Icon(Icons.vpn_key_rounded, color: AppTheme.accentColor, size: 28),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'تأجير دولاب #${widget.locker.lockerNumber}',
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'القسم: ${widget.locker.section} • اختيار العضو وحفظ السجل بالخزينة',
                            style: const TextStyle(fontSize: 12, color: Colors.grey),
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
                const SizedBox(height: 20),

                // Duration selector chips
                const Text('مدة الحجز:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _buildDurationChip('شهر (30 يوم)', 1),
                    const SizedBox(width: 8),
                    _buildDurationChip('3 شهور', 3),
                    const SizedBox(width: 8),
                    _buildDurationChip('6 شهور', 6),
                    const SizedBox(width: 8),
                    _buildDurationChip('سنة كاملة', 12),
                  ],
                ),
                const SizedBox(height: 18),

                // Member Search / Select Dropdown
                if (_members.isNotEmpty) ...[
                  DropdownButtonFormField<int>(
                    initialValue: _selectedMemberId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'اختر المشترك بالبحث أو الكود (اختياري وسريع) 🔍',
                      prefixIcon: Icon(Icons.person_search_rounded),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem<int>(
                        value: null,
                        child: Text('-- كتابة يدوية (زائر أو عضو غير مسجل) --', style: TextStyle(color: Colors.grey)),
                      ),
                      ..._members.map((m) {
                        final id = m['id'] as int;
                        final name = m['name'] as String? ?? '';
                        final code = m['code'] as String? ?? '';
                        final phone = m['phone'] as String? ?? '';
                        return DropdownMenuItem<int>(
                          value: id,
                          child: Text(
                            code.isNotEmpty ? '$name [كود: $code] - $phone' : '$name - $phone',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        final m = _members.firstWhere((e) => e['id'] == val, orElse: () => {});
                        if (m.isNotEmpty) _selectMember(m);
                      } else {
                        setState(() => _selectedMemberId = null);
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                ],

                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: 'اسم المشترك *',
                    prefixIcon: const Icon(Icons.person),
                    suffixIcon: _selectedMemberId != null
                        ? Container(
                            margin: const EdgeInsets.all(8),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text('عضو مسجل ✅', style: TextStyle(color: Colors.green, fontSize: 11, fontWeight: FontWeight.bold)),
                          )
                        : null,
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'يرجى إدخال اسم المشترك' : null,
                ),
                const SizedBox(height: 14),

                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'رقم هاتف المشترك *',
                    prefixIcon: Icon(Icons.phone),
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'يرجى إدخال رقم الهاتف' : null,
                ),
                const SizedBox(height: 14),

                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _feeController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          labelText: 'رسوم الإيجار *',
                          suffixText: currency,
                          prefixIcon: const Icon(Icons.attach_money),
                          border: const OutlineInputBorder(),
                        ),
                        validator: (v) {
                          final fee = double.tryParse(v?.trim() ?? '');
                          return (fee == null || !fee.isFinite || fee < 0)
                              ? 'أدخل رسوماً صحيحة صفراً أو أكثر'
                              : null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _depositController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        validator: (v) {
                          final depositText = v?.trim() ?? '';
                          if (depositText.isEmpty) return null;
                          final deposit = double.tryParse(depositText);
                          return (deposit == null || !deposit.isFinite || deposit < 0)
                              ? 'أدخل تأميناً صحيحاً صفراً أو أكثر'
                              : null;
                        },
                        decoration: InputDecoration(
                          labelText: 'تأمين المفتاح المسترد',
                          suffixText: currency,
                          prefixIcon: const Icon(Icons.security),
                          border: const OutlineInputBorder(),
                          helperText: 'أمانة تُرد عند تسليم المفتاح، مش إيراد',
                        ),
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

                TextFormField(
                  controller: _notesController,
                  decoration: const InputDecoration(
                    labelText: 'ملاحظات إضافية (اختياري)',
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
                        label: const Text('تأكيد الحجز والخزينة'),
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

  Widget _buildDurationChip(String label, int months) {
    final isSelected = _selectedDurationMonths == months;
    return Expanded(
      child: InkWell(
        onTap: () => _onDurationChanged(months),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.accentColor : Colors.grey.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? AppTheme.accentColor : Colors.grey.shade300,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isSelected ? Colors.white : Colors.black87,
            ),
          ),
        ),
      ),
    );
  }
}
