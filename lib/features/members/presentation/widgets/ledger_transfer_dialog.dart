import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/utils/input_validators.dart';
import '../../../../core/utils/platform_utils.dart';
import '../../../../core/widgets/custom_text_field_widget.dart';
import '../../../../core/widgets/payment_method_field.dart';
import '../../../../injection_container.dart';
import '../../data/datasources/members_local_data_source.dart';
import '../../data/models/member_model.dart';
import '../bloc/members_bloc.dart';
import '../bloc/members_event.dart';

/// نقل دفتر ورقي يدويًا: اسم بعد اسم من نفس الشاشة دون إغلاقها.
/// كل اسم باشتراكه وتاريخ بدئه الأصلي ووقته، والمدفوع والمتبقي،
/// والانتهاء يُحسب من التاريخ الأصلي.
class LedgerTransferDialog extends StatefulWidget {
  const LedgerTransferDialog({super.key});

  @override
  State<LedgerTransferDialog> createState() => _LedgerTransferDialogState();
}

class _LedgerTransferDialogState extends State<LedgerTransferDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _codeController = TextEditingController();
  final _totalController = TextEditingController(text: '300');
  final _paidController = TextEditingController(text: '300');
  final _nameFocus = FocusNode();

  String _subType = 'شهر';
  String _paymentMethod = 'نقدي';
  DateTime _original = DateTime.now();
  bool _saving = false;
  String? _error;
  final List<String> _saved = [];

  static const _days = {'شهر': 30, '3 شهور': 90, '6 شهور': 180, 'سنة': 365};
  static const _prices = {
    'شهر': '300',
    '3 شهور': '800',
    '6 شهور': '1500',
    'سنة': '2500',
  };

  DateTime get _end => _original.add(Duration(days: _days[_subType]!));
  double get _total => double.tryParse(_totalController.text) ?? 0;
  double get _paid => double.tryParse(_paidController.text) ?? 0;
  double get _remaining => _total - _paid;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _codeController.dispose();
    _totalController.dispose();
    _paidController.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _original.isAfter(now) ? now : _original,
      firstDate: DateTime(now.year - 30),
      lastDate: now,
      helpText: 'تاريخ بدء الاشتراك في الدفتر',
    );
    if (picked == null) return;
    setState(() {
      _original = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _original.hour,
        _original.minute,
      );
      if (_original.isAfter(DateTime.now())) _original = DateTime.now();
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_original),
      helpText: 'وقت بدء الاشتراك في الدفتر',
    );
    if (picked == null) return;
    setState(() {
      _original = DateTime(
        _original.year,
        _original.month,
        _original.day,
        picked.hour,
        picked.minute,
      );
      if (_original.isAfter(DateTime.now())) _original = DateTime.now();
    });
  }

  Future<void> _saveAndNext() async {
    if (!_formKey.currentState!.validate()) return;
    if (_remaining < -0.001) {
      setState(() => _error = 'المدفوع أكبر من إجمالي الاشتراك');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final today = DateTime.now();
    final endDay = DateTime(_end.year, _end.month, _end.day);
    final status = endDay.isBefore(DateTime(today.year, today.month, today.day))
        ? 'منتهي'
        : 'نشط';
    final name = _nameController.text.trim();
    try {
      await sl<MembersLocalDataSource>().addMember(
        MemberModel(
          code: _codeController.text.trim().isEmpty
              ? null
              : _codeController.text.trim(),
          name: name,
          phone: _phoneController.text.trim().isEmpty
              ? null
              : _phoneController.text.trim(),
          notes: _remaining > 0.001
              ? 'متبقي من الدفتر: ${_remaining.toStringAsFixed(2)}'
              : null,
          subscriptionType: _subType,
          startDate: DateFormat('yyyy-MM-dd').format(_original),
          endDate: DateFormat('yyyy-MM-dd').format(_end),
          status: status,
          initialPrice: _paid,
          subscriptionPrice: _total,
          paymentMethod: _paymentMethod,
          entrySource: 'ledger',
          originalDateTime: _original.toIso8601String(),
        ),
      );
      sl<MembersBloc>().add(LoadMembersEvent());
      setState(() {
        _saved.insert(
          0,
          '$name — $_subType — من ${DateFormat('yyyy-MM-dd').format(_original)} '
          'حتى ${DateFormat('yyyy-MM-dd').format(_end)}'
          '${_remaining > 0.001 ? ' — متبقي ${_remaining.toStringAsFixed(2)}' : ''}',
        );
        // اسم جديد: نمسح بيانات الشخص فقط، ونبقي نوع الاشتراك والتاريخ
        // والمبالغ كنقطة بدء للاسم التالي حتى يكون النقل سريعًا.
        _nameController.clear();
        _phoneController.clear();
        _codeController.clear();
      });
      _nameFocus.requestFocus();
    } catch (e) {
      setState(() => _error = e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = sl<GymProfileService>().profile.currency;
    final fmt = DateFormat('yyyy-MM-dd  hh:mm a');
    return AlertDialog(
      title: Text(
        'نقل من دفتر ورقي${_saved.isEmpty ? '' : ' — تم نقل ${_saved.length}'}',
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      content: SizedBox(
        width: PlatformUtils.dialogWidth(context, 560),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: CustomTextFieldWidget(
                        controller: _nameController,
                        focusNode: _nameFocus,
                        autofocus: true,
                        labelText: 'اسم العضو كما في الدفتر',
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'مطلوب إدخال الاسم'
                            : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CustomTextFieldWidget(
                        controller: _phoneController,
                        labelText: 'رقم الهاتف (إن وجد)',
                        keyboardType: TextInputType.phone,
                        validator: InputValidators.phoneError,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CustomTextFieldWidget(
                        controller: _codeController,
                        labelText: 'الكود (إن وجد)',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _subType,
                        decoration: const InputDecoration(
                          labelText: 'نوع الاشتراك',
                          border: OutlineInputBorder(),
                        ),
                        items: _days.keys
                            .map(
                              (t) => DropdownMenuItem(value: t, child: Text(t)),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            _subType = v;
                            _totalController.text = _prices[v]!;
                            _paidController.text = _prices[v]!;
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickDate,
                        icon: const Icon(Icons.calendar_month_outlined),
                        label: Text(fmt.format(_original)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _pickTime,
                      icon: const Icon(Icons.schedule_outlined),
                      label: const Text('الوقت'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'الانتهاء من التاريخ الأصلي: '
                  '${DateFormat('yyyy-MM-dd').format(_end)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: CustomTextFieldWidget(
                        controller: _totalController,
                        labelText: 'إجمالي الاشتراك ($currency)',
                        keyboardType: TextInputType.number,
                        validator: InputValidators.positiveAmountError,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CustomTextFieldWidget(
                        controller: _paidController,
                        labelText: 'المدفوع في الدفتر ($currency)',
                        keyboardType: TextInputType.number,
                        validator: (v) {
                          final n = double.tryParse(v ?? '');
                          if (n == null || n < 0) {
                            return 'أدخل مبلغًا صحيحًا';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'المتبقي',
                          border: OutlineInputBorder(),
                        ),
                        child: Text(
                          '${_remaining.toStringAsFixed(2)} $currency',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _remaining > 0.001
                                ? Colors.red
                                : Colors.green,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                PaymentMethodField(
                  value: _paymentMethod,
                  onChanged: (v) => setState(() => _paymentMethod = v),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                ],
                if (_saved.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'آخر ما نُقل:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  ..._saved
                      .take(5)
                      .map(
                        (s) =>
                            Text('• $s', style: const TextStyle(fontSize: 12)),
                      ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إنهاء النقل'),
        ),
        ElevatedButton.icon(
          onPressed: _saving ? null : _saveAndNext,
          icon: const Icon(Icons.save_outlined),
          label: Text(_saving ? 'جارٍ الحفظ…' : 'حفظ والاسم التالي'),
        ),
      ],
    );
  }
}
