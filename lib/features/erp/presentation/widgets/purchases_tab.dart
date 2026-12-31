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

/// تحويل أسطر نصية بصيغة `الاسم|الكمية|التكلفة` إلى قائمة أصناف المشترى.
List<Map<String, dynamic>>? _parseItems(String text, void Function(String) onError) {
  if (text.trim().isEmpty) return null;
  final items = <Map<String, dynamic>>[];
  for (final raw in text.split(RegExp(r'\r?\n'))) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    final parts = line.split('|').map((p) => p.trim()).toList();
    if (parts.isEmpty || parts[0].isEmpty || parts.length < 2) {
      onError('صيغة الأصناف غير صحيحة: الاسم|الكمية|التكلفة');
      return null;
    }
    final qty = double.tryParse(parts[1]) ?? 0;
    final cost = parts.length > 2 ? (double.tryParse(parts[2]) ?? 0) : 0;
    items.add({
      'productName': parts[0],
      'quantity': qty,
      'unitCost': cost,
      'total': qty * cost,
    });
  }
  return items;
}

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

class PurchasesTab extends StatefulWidget {
  const PurchasesTab({super.key});

  @override
  State<PurchasesTab> createState() => _PurchasesTabState();
}

class _PurchasesTabState extends State<PurchasesTab> {
  final _service = sl<GymErpService>();
  List<Map<String, dynamic>> _rows = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final branchId = await sl<BranchScopeService>().activeBranchId();
      final rows = await _service.getPurchases(branchId: branchId);
      if (mounted) setState(() { _rows = rows; _isLoading = false; });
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
    final supplierCtrl = TextEditingController();
    final totalCtrl = TextEditingController();
    final paidCtrl = TextEditingController(text: '0');
    final notesCtrl = TextEditingController();
    final itemsCtrl = TextEditingController();
    String payment = 'نقدي';
    String? error;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: const [
              Icon(Icons.shopping_cart_rounded, color: Colors.teal),
              SizedBox(width: 8),
              Text('تسجيل مشترى جديد'),
            ],
          ),
          content: SingleChildScrollView(
            child: SizedBox(
              width: PlatformUtils.dialogWidth(context, 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: supplierCtrl,
                    decoration: const InputDecoration(
                      labelText: 'اسم المورد *',
                      prefixIcon: Icon(Icons.person_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: totalCtrl,
                          keyboardType: TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'الإجمالي *'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: paidCtrl,
                          keyboardType: TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'المدفوع'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey('purchase-payment-$payment'),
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
                    controller: notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'ملاحظات',
                      prefixIcon: Icon(Icons.notes_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DialogErrorText(message: error),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: itemsCtrl,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'الأصناف (اختياري)',
                      hintText: 'كل سطر: الاسم|الكمية|التكلفة\nمثال: بروتين 1كجم|2|150',
                      alignLabelWithHint: true,
                      prefixIcon: Icon(Icons.list_alt_rounded),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white),
              onPressed: () async {
                final supplier = supplierCtrl.text.trim();
                final total = double.tryParse(totalCtrl.text.trim()) ?? 0;
                final paid = double.tryParse(paidCtrl.text.trim()) ?? 0;
                if (supplier.isEmpty) {
                  setDialogState(() => error = 'يرجى إدخال اسم المورد');
                  return;
                }
                if (total <= 0) {
                  setDialogState(
                      () => error = 'إجمالي المشترى يجب أن يكون أكبر من صفر');
                  return;
                }
                if (paid < 0 || paid > total) {
                  setDialogState(() => error =
                      'المبلغ المدفوع لا يمكن أن يكون أكبر من الإجمالي — راجع الأرقام');
                  return;
                }
                final items = _parseItems(
                  itemsCtrl.text,
                  (e) => setDialogState(() => error = e),
                );
                if (items == null && itemsCtrl.text.trim().isNotEmpty) return;
                try {
                  await _service.addPurchase(
                    supplierName: supplier,
                    total: total,
                    paid: paid,
                    paymentMethod: payment,
                    notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                    items: items,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  _load();
                  _feedback('تم تسجيل المشترى من "$supplier" بنجاح');
                } catch (e) {
                  setDialogState(() => error = InputValidators.friendlyError(e,
                      fallback: 'تعذّر حفظ المشترى — راجع الأرقام وحاول مرة أخرى'));
                }
              },
              child: const Text('حفظ المشترى'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      supplierCtrl.dispose();
      totalCtrl.dispose();
      paidCtrl.dispose();
      notesCtrl.dispose();
      itemsCtrl.dispose();
    });
  }

  Future<void> _deleteRow(Map<String, dynamic> row) async {
    final id = _id(row['id']);
    final supplier = _s(row, 'supplierName', 'supplier_name');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('حذف المشترى'),
        content: SizedBox(
          width: PlatformUtils.dialogWidth(context, 380),
          child: Text('هل أنت متأكد من حذف مشترى "$supplier"؟'),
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
      await _service.deletePurchase(id);
      _load();
      _feedback('تم حذف المشترى');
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
                    Icon(Icons.shopping_cart_rounded, color: Colors.teal, size: 26),
                    SizedBox(width: 10),
                    Text('المشتريات', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ],
                ),
                ElevatedButton.icon(
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('تسجيل مشترى'),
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
                child: Center(child: Text('لا توجد مشتريات مسجّلة حالياً', style: TextStyle(color: Colors.grey))),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _rows.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final row = _rows[index];
                  final total = _d(row, 'total');
                  final paid = _d(row, 'paid');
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
                          child: const Icon(Icons.receipt_rounded, color: Colors.teal, size: 18),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _s(row, 'supplierName', 'supplier_name').isEmpty
                                    ? 'مورد غير محدد'
                                    : _s(row, 'supplierName', 'supplier_name'),
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                              ),
                              _info(Icons.numbers_rounded, 'الرقم المرجعي', _s(row, 'reference')),
                              _info(Icons.calendar_today_rounded, 'التاريخ',
                                  _s(row, 'purchaseDate', 'purchase_date').isNotEmpty
                                      ? _s(row, 'purchaseDate', 'purchase_date')
                                      : _s(row, 'createdAt')),
                              _info(Icons.money_rounded, 'الإجمالي', '${total.toStringAsFixed(2)} ج.م'),
                              _info(Icons.payments_rounded, 'المدفوع', '${paid.toStringAsFixed(2)} ج.م'),
                              _info(Icons.account_balance_wallet_rounded, 'المتبقي',
                                  '${(total - paid).toStringAsFixed(2)} ج.م'),
                              _info(Icons.credit_card_rounded, 'طريقة الدفع', _s(row, 'paymentMethod', 'payment_method')),
                              _info(Icons.notes_rounded, 'ملاحظات', _s(row, 'notes')),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 20),
                          tooltip: 'حذف المشترى',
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
