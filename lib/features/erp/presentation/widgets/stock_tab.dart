import 'package:flutter/material.dart';
import 'package:gym/core/utils/input_validators.dart';
import 'package:gym/core/widgets/dialog_error_text.dart';

import 'package:gym/core/widgets/custom_card_widget.dart';
import 'package:gym/core/services/gym_erp_service.dart';
import 'package:gym/core/services/branch_scope_service.dart';
import 'package:gym/injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';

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

const _movementTypes = <String, String>{'in': 'دخول', 'out': 'خروج'};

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

class StockTab extends StatefulWidget {
  const StockTab({super.key});

  @override
  State<StockTab> createState() => _StockTabState();
}

class _StockTabState extends State<StockTab> {
  final _service = sl<GymErpService>();
  final _productCtrl = TextEditingController();
  List<Map<String, dynamic>> _rows = [];
  List<Map<String, dynamic>> _lots = [];
  bool _isLoading = true;
  bool _lotsSearched = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _productCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final branchId = await sl<BranchScopeService>().activeBranchId();
      final rows = await _service.getStockMovements(branchId: branchId);
      if (mounted) setState(() { _rows = rows; _isLoading = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _snack(context, InputValidators.friendlyError(e, fallback: 'تعذّر إتمام العملية — راجع البيانات وحاول مرة أخرى'), Colors.red);
      }
    }
  }

  Future<void> _loadLots(int productId) async {
    try {
      final lots = await _service.getStockLots(productId);
      if (mounted) setState(() { _lots = lots; _lotsSearched = true; });
    } catch (e) {
      _feedback(InputValidators.friendlyError(e, fallback: 'تعذّر إتمام العملية — راجع البيانات وحاول مرة أخرى'), Colors.red);
    }
  }

  void _feedback(String message, [Color color = Colors.teal]) {
    if (!mounted) return;
    _snack(context, message, color);
  }

  void _showMovementDialog() {
    final productCtrl = TextEditingController();
    final qtyInCtrl = TextEditingController(text: '0');
    final qtyOutCtrl = TextEditingController(text: '0');
    final referenceCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String type = 'in';
    String? error;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: const [
              Icon(Icons.inventory_2_rounded, color: Colors.teal),
              SizedBox(width: 8),
              Text('تسجيل حركة مخزون'),
            ],
          ),
          content: SingleChildScrollView(
            child: SizedBox(
              width: PlatformUtils.dialogWidth(context, 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: productCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'رقم المنتج *',
                      prefixIcon: Icon(Icons.numbers_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey('stock-type-$type'),
                    initialValue: type,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'نوع الحركة',
                      prefixIcon: Icon(Icons.swap_vert_rounded),
                    ),
                    items: _movementTypes.entries
                        .map((e) => DropdownMenuItem<String>(value: e.key, child: Text(e.value)))
                        .toList(),
                    onChanged: (v) => setDialogState(() => type = v ?? 'in'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: qtyInCtrl,
                          keyboardType: TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'الكمية الداخلة'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: qtyOutCtrl,
                          keyboardType: TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'الكمية الخارجة'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: referenceCtrl,
                    decoration: const InputDecoration(
                      labelText: 'المرجع',
                      hintText: 'رقم المشترى / الفاتورة',
                      prefixIcon: Icon(Icons.link_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'ملاحظة',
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
                final productId = int.tryParse(productCtrl.text.trim()) ?? 0;
                final qtyIn = double.tryParse(qtyInCtrl.text.trim()) ?? 0;
                final qtyOut = double.tryParse(qtyOutCtrl.text.trim()) ?? 0;
                if (productId <= 0) {
                  setDialogState(() => error = 'أدخل رقم منتج صحيحًا');
                  return;
                }
                if (qtyIn <= 0 && qtyOut <= 0) {
                  setDialogState(
                      () => error = 'أدخل كمية داخلة أو خارجة أكبر من صفر');
                  return;
                }
                try {
                  await _service.recordStockMovement(
                    productId: productId,
                    type: type,
                    qtyIn: qtyIn,
                    qtyOut: qtyOut,
                    reference: referenceCtrl.text.trim().isEmpty ? null : referenceCtrl.text.trim(),
                    note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  _load();
                  _feedback('تم تسجيل حركة المخزون بنجاح');
                } catch (e) {
                  setDialogState(() => error = InputValidators.friendlyError(e, fallback: 'تعذّر تسجيل حركة المخزون — راجع الكمية وحاول مرة أخرى'));
                }
              },
              child: const Text('تسجيل الحركة'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      productCtrl.dispose();
      qtyInCtrl.dispose();
      qtyOutCtrl.dispose();
      referenceCtrl.dispose();
      noteCtrl.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CustomCardWidget(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.inventory_2_rounded, color: Colors.teal, size: 26),
                        SizedBox(width: 10),
                        Text('حركات المخزون', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('تسجيل حركة'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _showMovementDialog,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (_isLoading)
                  const Center(heightFactor: 3, child: CircularProgressIndicator())
                else if (_rows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: Text('لا توجد حركات مخزون مسجّلة حالياً', style: TextStyle(color: Colors.grey))),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _rows.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final row = _rows[index];
                      final type = _s(row, 'type');
                      final isIn = type == 'in';
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isIn ? Colors.teal.withValues(alpha: 0.05) : Colors.orange.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(isIn ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                                    color: isIn ? Colors.teal : Colors.orange, size: 18),
                                const SizedBox(width: 6),
                                Text(_movementTypes[type] ?? type,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: isIn ? Colors.teal : Colors.orange,
                                    )),
                                const SizedBox(width: 10),
                                Text('منتج #${_s(row, 'productId', 'product_id')}',
                                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                              ],
                            ),
                            _info(Icons.add_circle_outline_rounded, 'داخل', _d(row, 'quantityIn', 'quantity_in').toString()),
                            _info(Icons.remove_circle_outline_rounded, 'خارج', _d(row, 'quantityOut', 'quantity_out').toString()),
                            _info(Icons.account_balance_wallet_rounded, 'الرصيد بعد',
                                _d(row, 'balanceAfter', 'balance_after').toString()),
                            _info(Icons.link_rounded, 'المرجع', _s(row, 'reference')),
                            _info(Icons.notes_rounded, 'ملاحظة', _s(row, 'note')),
                            _info(Icons.calendar_today_rounded, 'التاريخ', _s(row, 'createdAt')),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          CustomCardWidget(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Icon(Icons.search_rounded, color: Colors.teal, size: 22),
                    SizedBox(width: 8),
                    Text('استعلام دفعات المخزون (قراءة فقط)',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _productCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'رقم المنتج',
                          prefixIcon: Icon(Icons.numbers_rounded),
                        ),
                        onSubmitted: (v) {
                          final id = int.tryParse(v.trim()) ?? 0;
                          if (id > 0) _loadLots(id);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.search_rounded, size: 17),
                      label: const Text('بحث'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () {
                        final id = int.tryParse(_productCtrl.text.trim()) ?? 0;
                        if (id <= 0) {
                          _snack(context, 'يرجى إدخال رقم منتج صحيح', Colors.orange);
                          return;
                        }
                        _loadLots(id);
                      },
                    ),
                  ],
                ),
                if (_lotsSearched) ...[
                  const SizedBox(height: 14),
                  if (_lots.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('لا توجد دفعات لهذا المنتج', style: TextStyle(color: Colors.grey)),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _lots.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final lot = _lots[index];
                        return Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.grey.withValues(alpha: 0.04),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('دفعة #${_id(lot['id'])}',
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                              _info(Icons.numbers_rounded, 'الكمية', _d(lot, 'quantity').toString()),
                              _info(Icons.money_rounded, 'تكلفة الوحدة',
                                  _d(lot, 'unitCost', 'unit_cost').toString()),
                              _info(Icons.calendar_today_rounded, 'تاريخ الانتهاء',
                                  _s(lot, 'expiryDate', 'expiry_date')),
                              _info(Icons.receipt_rounded, 'المشترى',
                                  _s(lot, 'purchaseId', 'purchase_id')),
                            ],
                          ),
                        );
                      },
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
