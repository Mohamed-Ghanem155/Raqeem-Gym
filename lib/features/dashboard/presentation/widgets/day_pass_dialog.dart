import 'package:flutter/material.dart';
import 'package:gym/core/theme/app_theme.dart';
import '../../../../injection_container.dart';
import '../../../../core/services/day_pass_service.dart';
import '../../../../core/widgets/payment_method_field.dart';
import '../../../../core/services/gym_profile_service.dart';
import 'package:gym/core/utils/app_format.dart';
import 'package:gym/core/utils/input_validators.dart';
import 'package:gym/core/utils/platform_utils.dart';

class DayPassDialog extends StatefulWidget {
  final VoidCallback? onPassIssued;

  const DayPassDialog({super.key, this.onPassIssued});

  @override
  State<DayPassDialog> createState() => _DayPassDialogState();
}

class _DayPassDialogState extends State<DayPassDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _priceController = TextEditingController();
  final _lockerController = TextEditingController();
  final _notesController = TextEditingController();

  final List<double> _presetPrices = [50, 70, 100, 150];
  double _selectedPrice = 50;
  // السعر المخصص اختياري: فارغ = سعر الشيب المختار، ومكتوب = هو السعر.
  bool _customPriceMode = false;
  String _paymentMethod = 'نقدي';
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _priceController.dispose();
    _lockerController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _onPresetPriceSelected(double price) {
    setState(() {
      _selectedPrice = price;
      // اختيار شيب يلغي السعر المخصص وإجباريته وخطأه القديم فورًا.
      _customPriceMode = false;
      _priceController.clear();
    });
    _formKey.currentState?.validate();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final name = _nameController.text.trim();
    final visitorName = name.isEmpty ? 'زائر حر' : name;
    final price = _customPriceMode
        ? double.parse(_priceController.text.trim())
        : _selectedPrice;

    setState(() => _isLoading = true);

    try {
      final dayPassService = sl<DayPassService>();
      final result = await dayPassService.issueDayPass(
        visitorName: visitorName,
        phone: _phoneController.text.trim(),
        price: price,
        locker: _lockerController.text.trim(),
        notes: _notesController.text.trim(),
        paymentMethod: _paymentMethod,
      );

      widget.onPassIssued?.call();

      if (!mounted) return;
      Navigator.pop(context); // Close input dialog

      // Show Ticket Confirmation Modal
      showDialog(
        context: context,
        builder: (_) => _buildTicketSuccessDialog(result),
      );
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('حدث خطأ أثناء إصدار التذكرة: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildTicketSuccessDialog(Map<String, dynamic> result) {
    final passCode = result['passCode'] as String;
    final visitorName = result['visitorName'] as String;
    final phone = result['phone'] as String?;
    final price = result['price'] as double;
    final date = result['date'] as String;
    final time = result['time'] as String;
    final locker = result['locker'] as String?;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 440),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Success Header
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: Colors.green,
                size: 44,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'تم إصدار تذكرة الدخول اليومي بنجاح!',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            const Text(
              'تم تحصيل الإيراد في الخزينة وإثبات الحضور تلقائياً',
              style: TextStyle(fontSize: 12, color: AppTheme.textLightColor),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),

            // Stylized Digital Pass Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        sl<GymProfileService>().profile.gymName,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: AppTheme.accentColor,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.deepPurple.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          passCode,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.deepPurple,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  _buildPassDetailRow('اسم الزائر', visitorName),
                  const SizedBox(height: 6),
                  _buildPassDetailRow('التاريخ والوقت', '$date ($time)'),
                  const SizedBox(height: 6),
                  _buildPassDetailRow(
                    'المبلغ المدفوع',
                    AppFormat.money(
                      price,
                      sl<GymProfileService>().profile.currency,
                    ),
                    isBold: true,
                    color: Colors.green,
                  ),
                  if (locker != null && locker.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    _buildPassDetailRow(
                      'رقم الدولاب (Locker)',
                      'دولاب $locker',
                      color: Colors.deepPurple,
                    ),
                  ],
                  if (phone != null && phone.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    _buildPassDetailRow('الهاتف', phone),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Actions
            Row(
              children: [
                if (phone != null && phone.isNotEmpty) ...[
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        sl<DayPassService>().sendWhatsAppTicket(
                          phone: phone,
                          visitorName: visitorName,
                          passCode: passCode,
                          price: price,
                          date: date,
                          time: time,
                          locker: locker,
                        );
                      },
                      icon: const Icon(Icons.chat_bubble_outline, size: 16),
                      label: const Text(
                        'إرسال واتساب',
                        style: TextStyle(fontSize: 13),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF25D366),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accentColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'تم / إغلاق',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPassDetailRow(
    String label,
    String value, {
    bool isBold = false,
    Color? color,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppTheme.textLightColor),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: color ?? Colors.black87,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 500),
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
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
                        color: Colors.deepPurple.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.confirmation_number_rounded,
                        color: Colors.deepPurple,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'تذكرة دخول يومي (Day Pass)',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'تسجيل فوري للضيف، تحصيل الخزينة، وإثبات الحضور',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textLightColor,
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
                const SizedBox(height: 20),

                // Visitor Name
                Row(
                  children: [
                    const Text(
                      'اسم الزائر',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () {
                        setState(() {
                          _nameController.text = 'زائر حر';
                        });
                      },
                      icon: const Icon(Icons.person_pin, size: 15),
                      label: const Text(
                        'زائر بدون اسم',
                        style: TextStyle(fontSize: 12),
                      ),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    hintText:
                        'اسم الزائر (اختياري، يترك فارغاً للزائر الحر)...',
                    prefixIcon: Icon(Icons.person_outline),
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),

                // Phone number
                const Text(
                  'رقم الهاتف (اختياري)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    hintText: '01xxxxxxxxx (لإرسال التذكرة عبر واتساب)',
                    prefixIcon: Icon(Icons.phone_outlined),
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  validator: InputValidators.phoneError,
                ),
                const SizedBox(height: 16),

                // Ticket Price
                Text(
                  'سعر التذكرة (${sl<GymProfileService>().profile.currency})',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: _presetPrices.map((price) {
                    final isSelected =
                        !_customPriceMode && _selectedPrice == price;
                    return ChoiceChip(
                      label: Text(
                        AppFormat.money(
                          price,
                          sl<GymProfileService>().profile.currency,
                        ),
                        style: TextStyle(
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: Colors.deepPurple.withValues(alpha: 0.2),
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.deepPurple : Colors.black87,
                      ),
                      onSelected: (selected) {
                        if (selected) _onPresetPriceSelected(price);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Text(
                      'أو سعر مخصص:',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textLightColor,
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 120,
                      child: TextFormField(
                        controller: _priceController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'اختياري',
                          suffixText: sl<GymProfileService>().profile.currency,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          border: const OutlineInputBorder(),
                        ),
                        validator: (val) {
                          // فارغ = سعر الشيب المختار، فلا إجبار ولا خطأ قديم.
                          if (!_customPriceMode) return null;
                          final price = double.tryParse(val?.trim() ?? '');
                          return (price == null ||
                                  !price.isFinite ||
                                  price <= 0)
                              ? 'أدخل سعرًا أكبر من صفر'
                              : null;
                        },
                        onChanged: (val) {
                          final parsed = double.tryParse(val.trim());
                          setState(() {
                            _customPriceMode = val.trim().isNotEmpty;
                            if (parsed != null &&
                                parsed.isFinite &&
                                parsed > 0) {
                              _selectedPrice = parsed;
                            }
                          });
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Locker Number and Notes row
                Row(
                  children: [
                    Expanded(
                      flex: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'رقم الدولاب / Locker',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _lockerController,
                            decoration: const InputDecoration(
                              hintText: 'مثال: 15',
                              prefixIcon: Icon(Icons.lock_clock_outlined),
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ملاحظات',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _notesController,
                            decoration: const InputDecoration(
                              hintText: 'أي ملاحظات إضافية...',
                              prefixIcon: Icon(Icons.note_alt_outlined),
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                PaymentMethodField(
                  value: _paymentMethod,
                  onChanged: (v) => setState(() => _paymentMethod = v),
                ),
                const SizedBox(height: 20),

                // Summary Calculation box
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.deepPurple.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.deepPurple.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'إجمالي التذكرة المستحق:',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppTheme.textLightColor,
                              ),
                            ),
                            Text(
                              'يُسجل كإيراد فوري بالخزينة + حضور اليوم',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        AppFormat.money(
                          _selectedPrice,
                          sl<GymProfileService>().profile.currency,
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                          color: Colors.deepPurple,
                        ),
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
                      onPressed: _isLoading ? null : _submit,
                      icon: _isLoading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_circle_outline, size: 18),
                      label: Text(
                        _isLoading
                            ? 'جاري الإصدار...'
                            : 'تأكيد الدخول وتحصيل التذكرة',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.deepPurple,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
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
