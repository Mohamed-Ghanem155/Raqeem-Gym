import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/entities/subscription.dart';
import '../../../../core/theme/app_theme.dart';
import 'package:gym/core/utils/platform_utils.dart';

class FreezeSubscriptionDialog extends StatefulWidget {
  final Subscription subscription;
  final Function(int freezeDays, String reason) onFreeze;

  const FreezeSubscriptionDialog({
    super.key,
    required this.subscription,
    required this.onFreeze,
  });

  @override
  State<FreezeSubscriptionDialog> createState() => _FreezeSubscriptionDialogState();
}

class _FreezeSubscriptionDialogState extends State<FreezeSubscriptionDialog> {
  static const int _maxFreezeDays = 365;

  int _freezeDays = 14;
  String? _customDaysError;
  late TextEditingController _customDaysController;
  late TextEditingController _reasonController;
  final List<int> _presetDays = [7, 14, 21, 30];
  final List<String> _quickReasons = ['سفر', 'عذر صحي / إصابة', 'امتحانات ومذاكرة', 'ظروف عمل'];

  @override
  void initState() {
    super.initState();
    _customDaysController = TextEditingController(text: _freezeDays.toString());
    _reasonController = TextEditingController();
  }

  @override
  void dispose() {
    _customDaysController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  /// يتحقق من الأيام المخصصة: يحدّث [_freezeDays] عند الصلاحية فقط،
  /// ويُظهر الخطأ ويمنع التأكيد عند الفراغ أو الصفر أو السالب أو النص
  /// أو تجاوز السقف.
  void _validateCustomDays(String val) {
    final text = val.trim();
    final parsed = int.tryParse(text);
    setState(() {
      if (text.isEmpty) {
        _customDaysError = 'أدخل عدد أيام التجميد';
      } else if (parsed == null) {
        _customDaysError = 'أدخل عدداً صحيحاً من الأيام';
      } else if (parsed <= 0) {
        _customDaysError = 'عدد الأيام يجب أن يكون أكبر من صفر';
      } else if (parsed > _maxFreezeDays) {
        _customDaysError = 'الحد الأقصى للتجميد $_maxFreezeDays يوم';
      } else {
        _customDaysError = null;
        _freezeDays = parsed;
      }
    });
  }

  String _calculateNewEndDate() {
    try {
      final currentEnd = DateTime.parse(widget.subscription.endDate);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final baseDate = currentEnd.isBefore(today) ? today : currentEnd;
      final newEnd = baseDate.add(Duration(days: _freezeDays));
      return DateFormat('yyyy-MM-dd').format(newEnd);
    } catch (_) {
      return widget.subscription.endDate;
    }
  }

  @override
  Widget build(BuildContext context) {
    final newEndDate = _calculateNewEndDate();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 520),
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.cyan.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.ac_unit, color: Colors.cyan, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'تجميد الاشتراك مؤقتاً',
                          style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'العضو: ${widget.subscription.memberName} (${widget.subscription.memberCode ?? widget.subscription.memberId})',
                          style: const TextStyle(fontSize: 13, color: AppTheme.textLightColor),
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

              // Duration selector
              const Text(
                'مدة التجميد (بالأيام)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _presetDays.map((days) {
                  final isSelected = _freezeDays == days;
                  return ChoiceChip(
                    label: Text('$days يوم', style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
                    selected: isSelected,
                    selectedColor: Colors.cyan.withValues(alpha: 0.25),
                    labelStyle: TextStyle(color: isSelected ? Colors.cyan.shade900 : Colors.black87),
                    onSelected: (selected) {
                      if (selected) {
                        setState(() {
                          _freezeDays = days;
                          _customDaysError = null;
                          _customDaysController.text = days.toString();
                        });
                      }
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),

              // Custom days input
              Row(
                children: [
                  const Text('أو عدد أيام مخصص:', style: TextStyle(fontSize: 13, color: AppTheme.textLightColor)),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 180,
                    child: TextField(
                      controller: _customDaysController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        isDense: true,
                        suffixText: 'يوم',
                        errorText: _customDaysError,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: _validateCustomDays,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Reason
              const Text(
                'سبب التجميد',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _quickReasons.map((reason) {
                  final isSelected = _reasonController.text == reason;
                  return ActionChip(
                    label: Text(reason, style: const TextStyle(fontSize: 12)),
                    backgroundColor: isSelected ? Colors.blue.withValues(alpha: 0.15) : Colors.grey.withValues(alpha: 0.08),
                    onPressed: () {
                      setState(() {
                        _reasonController.text = reason;
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _reasonController,
                decoration: const InputDecoration(
                  hintText: 'اكتب سبب التجميد أو ملاحظات إضافية...',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),

              // Summary calculation preview box
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.cyan.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.cyan.withValues(alpha: 0.25)),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('تاريخ الانتهاء الحالي:', style: TextStyle(color: AppTheme.textLightColor, fontSize: 13)),
                        Text(widget.subscription.endDate, style: const TextStyle(fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('فترة التجميد المضافة:', style: TextStyle(color: AppTheme.textLightColor, fontSize: 13)),
                        Text('+$_freezeDays يوم', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.cyan)),
                      ],
                    ),
                    const Divider(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('تاريخ الانتهاء الجديد:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        Text(
                          newEndDate,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.green),
                        ),
                      ],
                    ),
                  ],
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
                    onPressed: _customDaysError != null
                        ? null
                        : () {
                            if (_freezeDays <= 0 ||
                                _freezeDays > _maxFreezeDays) {
                              return;
                            }
                            widget.onFreeze(
                                _freezeDays, _reasonController.text);
                            Navigator.pop(context);
                          },
                    icon: const Icon(Icons.ac_unit, size: 18),
                    label: const Text('تأكيد التجميد', style: TextStyle(fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.cyan.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
