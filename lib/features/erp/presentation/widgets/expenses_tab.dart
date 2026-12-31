import 'package:flutter/material.dart';

import 'package:gym/core/widgets/custom_card_widget.dart';
import 'package:gym/core/services/gym_erp_service.dart';
import 'package:gym/core/services/branch_scope_service.dart';
import 'package:gym/injection_container.dart';
import 'package:gym/core/utils/input_validators.dart';
import 'package:gym/core/utils/platform_utils.dart';
import 'package:gym/core/widgets/dialog_error_text.dart';

void _snack(BuildContext context, String message, [Color color = Colors.teal]) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), backgroundColor: color),
  );
}

String _s(Map<String, dynamic> row, String key, [String? alt]) {
  final value = row[key] ?? (alt == null ? null : row[alt]);
  return value == null ? '' : value.toString();
}

double _d(Map<String, dynamic> row, String key, [String? alt]) =>
    double.tryParse(_s(row, key, alt)) ?? 0.0;

int _id(dynamic value) => value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;

const _paymentMethods = <String>['نقدي', 'انستاباي', 'محفظة'];
const _manual = '__manual__';
const _none = '__none__';

Widget _info(IconData icon, String label, String value) {
  return Padding(
    padding: const EdgeInsets.only(top: 5),
    child: Row(
      children: [
        Icon(icon, size: 15, color: Colors.teal),
        const SizedBox(width: 6),
        Text('$label: ', style: const TextStyle(fontSize: 12, color: Colors.grey)),
        Expanded(
          child: Text(value.isEmpty ? '—' : value,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );
}

class ExpensesTab extends StatefulWidget {
  const ExpensesTab({super.key});

  @override
  State<ExpensesTab> createState() => _ExpensesTabState();
}

class _ExpensesTabState extends State<ExpensesTab> {
  final _service = sl<GymErpService>();
  List<Map<String, dynamic>> _rows = [];
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _treasuries = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        _service.getExpenses(
          branchId: await sl<BranchScopeService>().activeBranchId(),
        ),
        _service.getExpenseCategories(),
        _service.getTreasuries(),
      ]);
      if (mounted) {
        setState(() {
          _rows = results[0];
          _categories = results[1];
          _treasuries = results[2];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _snack(context, InputValidators.friendlyError(e, fallback: 'تعذّر إتمام العملية — راجع البيانات وحاول مرة أخرى'), Colors.red);
      }
    }
  }

  void _feedback(String message, [Color color = Colors.teal]) {
    if (!mounted) return;
    _snack(context, message, color);
  }

  void _showAddDialog() {
    final amountCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final manualCategoryCtrl = TextEditingController();
    final manualTreasuryCtrl = TextEditingController();
    final dateCtrl = TextEditingController(text: DateTime.now().toIso8601String().substring(0, 10));
    String category = _categories.isEmpty ? _manual : _s(_categories.first, 'name');
    String treasury = _none;
    String payment = 'نقدي';
    String? error;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: const [
              Icon(Icons.receipt_long_rounded, color: Colors.teal),
              SizedBox(width: 8),
              Text('تسجيل مصروف جديد'),
            ],
          ),
          content: SingleChildScrollView(
            child: SizedBox(
              width: PlatformUtils.dialogWidth(context, 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'المبلغ *',
                      prefixIcon: Icon(Icons.money_rounded),
                      suffixText: 'ج.م',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey('expense-category-$category'),
                    initialValue: category,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'بند المصروف',
                      prefixIcon: Icon(Icons.category_rounded),
                    ),
                    items: [
                      ..._categories.map(
                        (c) => DropdownMenuItem<String>(
                          value: _s(c, 'name'),
                          child: Text(_s(c, 'name')),
                        ),
                      ),
                      const DropdownMenuItem<String>(value: _manual, child: Text('إدخال بند جديد...')),
                    ],
                    onChanged: (v) => setDialogState(() => category = v ?? _manual),
                  ),
                  if (category == _manual) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: manualCategoryCtrl,
                      decoration: const InputDecoration(
                        labelText: 'اسم البند الجديد',
                        prefixIcon: Icon(Icons.edit_rounded),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey('expense-treasury-$treasury'),
                    initialValue: treasury,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'الخزنة',
                      prefixIcon: Icon(Icons.account_balance_wallet_rounded),
                    ),
                    items: [
                      const DropdownMenuItem<String>(value: _none, child: Text('بدون خزنة')),
                      ..._treasuries.map(
                        (t) => DropdownMenuItem<String>(
                          value: _s(t, 'name'),
                          child: Text(_s(t, 'name')),
                        ),
                      ),
                      const DropdownMenuItem<String>(value: _manual, child: Text('إدخال خزنة يدوياً...')),
                    ],
                    onChanged: (v) => setDialogState(() => treasury = v ?? _none),
                  ),
                  if (treasury == _manual) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: manualTreasuryCtrl,
                      decoration: const InputDecoration(
                        labelText: 'اسم الخزنة',
                        prefixIcon: Icon(Icons.edit_rounded),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey('expense-payment-$payment'),
                    initialValue: payment,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'طريقة الدفع',
                      prefixIcon: Icon(Icons.payment_rounded),
                    ),
                    items: _paymentMethods
                        .map((m) => DropdownMenuItem<String>(value: m, child: Text(m)))
                        .toList(),
                    onChanged: (v) => setDialogState(() => payment = v ?? 'نقدي'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: dateCtrl,
                    readOnly: true,
                    decoration: InputDecoration(
                      labelText: 'تاريخ المصروف',
                      prefixIcon: const Icon(Icons.calendar_today_rounded),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.date_range_rounded, color: Colors.teal),
                        tooltip: 'اختيار التاريخ',
                        onPressed: () async {
                          final now = DateTime.now();
                          final picked = await showDatePicker(
                            context: dialogCtx,
                            initialDate: now,
                            firstDate: DateTime(now.year - 5),
                            lastDate: DateTime(now.year + 1),
                          );
                          if (picked != null) {
                            setDialogState(
                              () => dateCtrl.text = picked.toIso8601String().substring(0, 10),
                            );
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'الوصف / ملاحظات',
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
                final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
                if (amount <= 0) {
                  setDialogState(
                      () => error = 'مبلغ المصروف يجب أن يكون أكبر من صفر');
                  return;
                }
                final categoryName = category == _manual
                    ? manualCategoryCtrl.text.trim()
                    : category;
                if (categoryName.isEmpty) {
                  setDialogState(() => error = 'يرجى إدخال اسم بند المصروف');
                  return;
                }
                final treasuryName = treasury == _manual
                    ? manualTreasuryCtrl.text.trim()
                    : (treasury == _none ? null : treasury);
                try {
                  await _service.addExpense(
                    amount: amount,
                    categoryName: categoryName,
                    treasuryName: treasuryName,
                    description: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                    paymentMethod: payment,
                    expenseDate: dateCtrl.text.trim().isEmpty ? null : dateCtrl.text.trim(),
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  _load();
                  _feedback('تم تسجيل المصروف بنجاح');
                } catch (e) {
                  setDialogState(() => error = InputValidators.friendlyError(e,
                      fallback: 'تعذّر حفظ المصروف — راجع البيانات وحاول مرة أخرى'));
                }
              },
              child: const Text('حفظ المصروف'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      amountCtrl.dispose();
      notesCtrl.dispose();
      manualCategoryCtrl.dispose();
      manualTreasuryCtrl.dispose();
      dateCtrl.dispose();
    });
  }

  void _showEditDialog(Map<String, dynamic> row) {
    final id = _id(row['id']);
    final amountCtrl = TextEditingController(text: _d(row, 'amount').toStringAsFixed(2));
    final categoryCtrl = TextEditingController(text: _s(row, 'categoryName'));
    final descCtrl = TextEditingController(text: _s(row, 'description'));
    final dateCtrl = TextEditingController(text: _s(row, 'expenseDate'));
    String payment = _s(row, 'paymentMethod').isEmpty ? 'نقدي' : _s(row, 'paymentMethod');
    if (!_paymentMethods.contains(payment)) payment = 'نقدي';
    String? error;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: const Text('تعديل المصروف'),
          content: SingleChildScrollView(
            child: SizedBox(
              width: PlatformUtils.dialogWidth(context, 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(controller: amountCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المبلغ')),
                  const SizedBox(height: 10),
                  TextFormField(controller: categoryCtrl, decoration: const InputDecoration(labelText: 'بند المصروف')),
                  const SizedBox(height: 10),
                  TextFormField(controller: dateCtrl, decoration: const InputDecoration(labelText: 'التاريخ')),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: ValueKey('expense-edit-payment-$payment'),
                    initialValue: payment,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'طريقة الدفع'),
                    items: _paymentMethods.map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                    onChanged: (v) => setDialogState(() => payment = v ?? 'نقدي'),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(controller: descCtrl, decoration: const InputDecoration(labelText: 'الوصف')),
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
                final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
                if (amount <= 0) {
                  setDialogState(
                      () => error = 'مبلغ المصروف يجب أن يكون أكبر من صفر');
                  return;
                }
                if (categoryCtrl.text.trim().isEmpty) {
                  setDialogState(() => error = 'يرجى إدخال بند المصروف');
                  return;
                }
                try {
                  await _service.updateExpense(
                  id,
                  amount: amount,
                  categoryName: categoryCtrl.text.trim(),
                  treasuryName: _s(row, 'treasuryName').isEmpty ? null : _s(row, 'treasuryName'),
                  description: descCtrl.text.trim(),
                  paymentMethod: payment,
                  expenseDate: dateCtrl.text.trim(),
                  );
                } catch (e) {
                  setDialogState(() => error = InputValidators.friendlyError(e,
                      fallback: 'تعذّر حفظ المصروف — راجع البيانات وحاول مرة أخرى'));
                  return;
                }
                if (ctx.mounted) Navigator.pop(ctx);
                _load();
                _feedback('تم حفظ المصروف بنجاح');
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      amountCtrl.dispose(); categoryCtrl.dispose(); descCtrl.dispose(); dateCtrl.dispose();
    });
  }

  Future<void> _deleteRow(Map<String, dynamic> row) async {
    final id = _id(row['id']);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('حذف المصروف'),
        content: SizedBox(
          width: PlatformUtils.dialogWidth(context, 380),
          child: const Text('هل أنت متأكد من حذف هذا المصروف؟'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تأكيد الحذف'),
          ),
        ],
      ),
    );
    if (confirmed != true || id == 0) return;
    try {
      await _service.deleteExpense(id);
      _load();
      _feedback('تم حذف المصروف');
    } catch (e) {
      _feedback(InputValidators.friendlyError(e, fallback: 'تعذّر إتمام العملية — راجع البيانات وحاول مرة أخرى'), Colors.red);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: CustomCardWidget(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: const [
                    Icon(Icons.receipt_long_rounded, color: Colors.teal, size: 26),
                    SizedBox(width: 10),
                    Text('المصروفات', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ],
                ),
                ElevatedButton.icon(
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('تسجيل مصروف'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _showAddDialog,
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (_isLoading)
              const Center(heightFactor: 3, child: CircularProgressIndicator())
            else if (_rows.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('لا توجد مصروفات مسجّلة حالياً', style: TextStyle(color: Colors.grey))),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _rows.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final row = _rows[index];
                  return Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          backgroundColor: Colors.teal.withValues(alpha: 0.12),
                          child: const Icon(Icons.payments_rounded, color: Colors.teal, size: 18),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_d(row, 'amount').toStringAsFixed(2)} ج.م',
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.teal),
                              ),
                              _info(Icons.category_rounded, 'البند',
                                  _s(row, 'categoryName', 'category_name').isNotEmpty
                                      ? _s(row, 'categoryName', 'category_name')
                                      : _s(row, 'categoryId', 'category_id')),
                              _info(Icons.account_balance_wallet_rounded, 'الخزنة',
                                  _s(row, 'treasuryName', 'treasury_name').isNotEmpty
                                      ? _s(row, 'treasuryName', 'treasury_name')
                                      : _s(row, 'treasuryId', 'treasury_id')),
                              _info(Icons.credit_card_rounded, 'الدفع', _s(row, 'paymentMethod', 'payment_method')),
                              _info(Icons.calendar_today_rounded, 'التاريخ',
                                  _s(row, 'expenseDate', 'expense_date').isNotEmpty
                                      ? _s(row, 'expenseDate', 'expense_date')
                                      : _s(row, 'createdAt')),
                              _info(Icons.notes_rounded, 'الوصف', _s(row, 'description')),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, color: Colors.teal, size: 20),
                          tooltip: 'تعديل المصروف',
                          onPressed: () => _showEditDialog(row),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 20),
                          tooltip: 'حذف المصروف',
                          onPressed: () => _deleteRow(row),
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
