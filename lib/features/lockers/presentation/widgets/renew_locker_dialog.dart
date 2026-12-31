import 'package:flutter/material.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/services/locker_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/payment_method_field.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/locker.dart';
import 'package:gym/core/utils/platform_utils.dart';

/// تجديد حجز دولاب محجوز: مدة + رسوم + تأمين إضافي اختياري + طريقة دفع.
/// التمديد بيتحسب من نهاية الحجز الحالية (أو من النهاردة لو الحجز انتهى)،
/// والتأمين الإضافي أمانة تُرد عند الإخلاء، مش إيراد.
class RenewLockerDialog extends StatefulWidget {
  final Locker locker;
  final VoidCallback? onRenewed;

  const RenewLockerDialog({
    super.key,
    required this.locker,
    this.onRenewed,
  });

  static Future<void> show(
    BuildContext context, {
    required Locker locker,
    VoidCallback? onRenewed,
  }) {
    return showDialog(
      context: context,
      builder: (_) => RenewLockerDialog(locker: locker, onRenewed: onRenewed),
    );
  }

  @override
  State<RenewLockerDialog> createState() => _RenewLockerDialogState();
}

class _RenewLockerDialogState extends State<RenewLockerDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _feeController;
  final _depositController = TextEditingController(text: '0');
  int _months = 1;
  String _paymentMethod = 'نقدي';
  bool _isLoading = false;
  String? _error;

  DateTime get _baseDate {
    final end = DateTime.tryParse(widget.locker.rentalEndDate ?? '');
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (end == null) return today;
    final endDay = DateTime(end.year, end.month, end.day);
    return endDay.isAfter(today) ? endDay : today;
  }

  DateTime get _newEndDate {
    final base = _baseDate;
    return DateTime(base.year, base.month + _months, base.day);
  }

  String _fmt(DateTime d) => d.toIso8601String().substring(0, 10);

  @override
  void initState() {
    super.initState();
    _feeController = TextEditingController(
      text: widget.locker.rentalFee > 0
          ? widget.locker.rentalFee.toStringAsFixed(2)
          : '',
    );
  }

  @override
  void dispose() {
    _feeController.dispose();
    _depositController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final fee = double.parse(_feeController.text.trim());
      final depositText = _depositController.text.trim();
      final deposit = depositText.isEmpty ? 0.0 : double.parse(depositText);
      await sl<LockerService>().renewLocker(
        lockerId: widget.locker.id!,
        lockerNumber: widget.locker.lockerNumber,
        newEndDate: _newEndDate,
        renewalFee: fee,
        additionalDeposit: deposit,
        memberId: widget.locker.currentMemberId,
        memberName: widget.locker.currentMemberName,
        paymentMethod: _paymentMethod,
      );
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      widget.onRenewed?.call();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
              'تم تجديد الدولاب #${widget.locker.lockerNumber} حتى ${_fmt(_newEndDate)} ✅'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.toString().replaceFirst('Bad state: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = sl<GymProfileService>().profile.currency;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 520),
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
                      child: const Icon(Icons.autorenew_rounded,
                          color: AppTheme.accentColor, size: 28),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'تجديد دولاب #${widget.locker.lockerNumber}',
                            style: const TextStyle(
                                fontSize: 20, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            '${widget.locker.currentMemberName ?? ''} • نهاية الحجز الحالية: ${widget.locker.rentalEndDate ?? '-'}',
                            style: const TextStyle(
                                fontSize: 12, color: Colors.grey),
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
                if (_error != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.red.shade300),
                    ),
                    child: Text(
                      _error!,
                      style: TextStyle(
                          color: Colors.red.shade800,
                          fontWeight: FontWeight.bold,
                          fontSize: 13),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                const Text('مدة التجديد:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _durationChip('شهر', 1),
                    const SizedBox(width: 8),
                    _durationChip('3 شهور', 3),
                    const SizedBox(width: 8),
                    _durationChip('6 شهور', 6),
                    const SizedBox(width: 8),
                    _durationChip('سنة', 12),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.green.shade200),
                  ),
                  child: Text(
                    'نهاية الحجز بعد التجديد: ${_fmt(_newEndDate)}',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade800,
                        fontSize: 13),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _feeController,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                          labelText: 'رسوم التجديد *',
                          suffixText: currency,
                          prefixIcon: const Icon(Icons.attach_money),
                          border: const OutlineInputBorder(),
                        ),
                        validator: (v) {
                          final fee = double.tryParse(v?.trim() ?? '');
                          return (fee == null || !fee.isFinite || fee < 0)
                              ? 'اكتب رسوم التجديد رقم صح صفر أو أكثر'
                              : null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _depositController,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                          labelText: 'تأمين إضافي (اختياري)',
                          suffixText: currency,
                          prefixIcon: const Icon(Icons.security),
                          border: const OutlineInputBorder(),
                          helperText: 'أمانة تُرد عند الإخلاء، مش إيراد',
                        ),
                        validator: (v) {
                          final text = v?.trim() ?? '';
                          if (text.isEmpty) return null;
                          final deposit = double.tryParse(text);
                          return (deposit == null ||
                                  !deposit.isFinite ||
                                  deposit < 0)
                              ? 'اكتب التأمين رقم صح صفر أو أكثر'
                              : null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                PaymentMethodField(
                  value: _paymentMethod,
                  onChanged: (v) => setState(() => _paymentMethod = v),
                ),
                const SizedBox(height: 24),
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
                            : const Icon(Icons.check_circle),
                        label: const Text('تأكيد التجديد'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.accentColor,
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

  Widget _durationChip(String label, int months) {
    final selected = _months == months;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _months = months),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? AppTheme.accentColor
                : Colors.grey.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? AppTheme.accentColor : Colors.grey.shade300,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: selected ? Colors.white : Colors.black87,
            ),
          ),
        ),
      ),
    );
  }
}
