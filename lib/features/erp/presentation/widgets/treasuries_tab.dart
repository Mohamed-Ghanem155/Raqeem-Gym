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

const _types = <String, String>{
  'cash': 'نقدية',
  'bank': 'بنك',
  'drawer': 'درج',
  'other': 'أخرى',
};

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

class TreasuriesTab extends StatefulWidget {
  const TreasuriesTab({super.key});

  @override
  State<TreasuriesTab> createState() => _TreasuriesTabState();
}

class _TreasuriesTabState extends State<TreasuriesTab> {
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
      final rows = await _service.getTreasuries(branchId: branchId);
      if (mounted) setState(() { _rows = rows; _isLoading = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _snack(context, InputValidators.friendlyError(e, fallback: 'تعذّر إتمام العملية — راجع البيانات وحاول مرة أخرى'), Colors.red);
      }
    }
  }

  List<DropdownMenuItem<int>> get _treasuryItems => _rows
      .map((t) => DropdownMenuItem<int>(
            value: _id(t['id']),
            child: Text(_s(t, 'name').isEmpty ? 'خزنة #${_id(t['id'])}' : _s(t, 'name')),
          ))
      .toList();

  void _feedback(String message, [Color color = Colors.teal]) {
    if (!mounted) return;
    _snack(context, message, color);
  }

  void _showAddDialog() {
    final nameCtrl = TextEditingController();
    String type = 'cash';
    String? error;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: const [
              Icon(Icons.account_balance_wallet_rounded, color: Colors.teal),
              SizedBox(width: 8),
              Text('إضافة خزنة جديدة'),
            ],
          ),
          content: SingleChildScrollView(
            child: SizedBox(
              width: PlatformUtils.dialogWidth(context, 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'اسم الخزنة *',
                      hintText: 'مثال: الخزنة الرئيسية، خزنة الفرع...',
                      prefixIcon: Icon(Icons.storefront_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey('treasury-type-$type'),
                    initialValue: type,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'نوع الخزنة',
                      prefixIcon: Icon(Icons.category_rounded),
                    ),
                    items: _types.entries
                        .map((e) => DropdownMenuItem<String>(value: e.key, child: Text(e.value)))
                        .toList(),
                    onChanged: (v) => setDialogState(() => type = v ?? 'cash'),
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
                final name = nameCtrl.text.trim();
                if (name.isEmpty) {
                  setDialogState(() => error = 'يرجى إدخال اسم الخزنة');
                  return;
                }
                try {
                  await _service.addTreasury(name: name, type: type);
                  if (ctx.mounted) Navigator.pop(ctx);
                  _load();
                  _feedback('تمت إضافة الخزنة "$name" بنجاح');
                } catch (e) {
                  setDialogState(() => error = InputValidators.friendlyError(e,
                      fallback: 'تعذّر حفظ الخزنة — راجع البيانات وحاول مرة أخرى'));
                }
              },
              child: const Text('إضافة الخزنة'),
            ),
          ],
        ),
      ),
    ).whenComplete(nameCtrl.dispose);
  }

  void _showTransferDialog() {
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    int? fromId = _rows.isNotEmpty ? _id(_rows.first['id']) : null;
    int? toId = _rows.length > 1 ? _id(_rows[1]['id']) : null;
    String? error;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: const [
              Icon(Icons.swap_horiz_rounded, color: Colors.teal),
              SizedBox(width: 8),
              Text('تحويل بين الخزائن'),
            ],
          ),
          content: SingleChildScrollView(
            child: SizedBox(
              width: PlatformUtils.dialogWidth(context, 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<int>(
                    key: ValueKey('transfer-from-$fromId'),
                    initialValue: fromId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'من خزنة *',
                      prefixIcon: Icon(Icons.send_rounded),
                    ),
                    items: _treasuryItems,
                    onChanged: (v) => setDialogState(() => fromId = v),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    key: ValueKey('transfer-to-$toId'),
                    initialValue: toId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'إلى خزنة *',
                      prefixIcon: Icon(Icons.inbox_rounded),
                    ),
                    items: _treasuryItems,
                    onChanged: (v) => setDialogState(() => toId = v),
                  ),
                  const SizedBox(height: 12),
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
                final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
                if (fromId == null || toId == null || fromId == toId) {
                  setDialogState(
                      () => error = 'اختر خزنتين مختلفتين للتحويل بينهما');
                  return;
                }
                if (amount <= 0) {
                  setDialogState(
                      () => error = 'مبلغ التحويل يجب أن يكون أكبر من صفر');
                  return;
                }
                try {
                  await _service.transferBetweenTreasuries(
                    fromId: fromId!,
                    toId: toId!,
                    amount: amount,
                    note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  _load();
                  _feedback('تم تسجيل التحويل بين الخزائن بنجاح');
                } catch (e) {
                  setDialogState(() => error = InputValidators.friendlyError(e,
                      fallback: 'تعذّر تسجيل التحويل — راجع الرصيد وحاول مرة أخرى'));
                }
              },
              child: const Text('تأكيد التحويل'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      amountCtrl.dispose();
      noteCtrl.dispose();
    });
  }

  void _showEditDialog(Map<String, dynamic> row) {
    final id = _id(row['id']);
    final name = TextEditingController(text: _s(row, 'name'));
    String type = _s(row, 'type').isEmpty ? 'cash' : _s(row, 'type');
    if (!_types.containsKey(type) && type != 'drawer') type = 'cash';
    String? error;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: const Text('تعديل الخزنة'),
          content: SizedBox(
            width: PlatformUtils.dialogWidth(context, 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(controller: name, decoration: const InputDecoration(labelText: 'اسم الخزنة')),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey('treasury-edit-type-$type'),
                  initialValue: type,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'النوع'),
                  items: const [
                    DropdownMenuItem(value: 'cash', child: Text('نقدية')),
                    DropdownMenuItem(value: 'drawer', child: Text('درج')),
                    DropdownMenuItem(value: 'bank', child: Text('بنك')),
                  ],
                  onChanged: (v) => setDialogState(() => type = v ?? 'cash'),
                ),
                DialogErrorText(message: error),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white),
              onPressed: () async {
                if (name.text.trim().isEmpty) {
                  setDialogState(() => error = 'يرجى إدخال اسم الخزنة');
                  return;
                }
                try {
                  await _service.updateTreasury(id, name: name.text.trim(), type: type);
                } catch (e) {
                  setDialogState(() => error = InputValidators.friendlyError(e,
                      fallback: 'تعذّر حفظ الخزنة — راجع البيانات وحاول مرة أخرى'));
                  return;
                }
                if (ctx.mounted) Navigator.pop(ctx);
                _load();
                _feedback('تم حفظ الخزنة بنجاح');
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    ).whenComplete(() => name.dispose());
  }

  Future<void> _deleteRow(Map<String, dynamic> row) async {
    final id = _id(row['id']);
    final name = _s(row, 'name');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('حذف الخزنة'),
        content: SizedBox(
          width: PlatformUtils.dialogWidth(context, 380),
          child: Text('هل أنت متأكد من حذف الخزنة "$name"؟'),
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
      await _service.deleteTreasury(id);
      _load();
      _feedback('تم حذف الخزنة "$name"');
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
                    Icon(Icons.account_balance_wallet_rounded, color: Colors.teal, size: 26),
                    SizedBox(width: 10),
                    Text('الخزائن', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ],
                ),
                Wrap(
                  spacing: 10,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.swap_horiz_rounded, size: 17),
                      label: const Text('تحويل بين الخزائن'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.teal,
                        side: const BorderSide(color: Colors.teal),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _rows.length < 2 ? null : _showTransferDialog,
                    ),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('إضافة خزنة'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _showAddDialog,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (_isLoading)
              const Center(heightFactor: 3, child: CircularProgressIndicator())
            else if (_rows.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('لا توجد خزائن مسجّلة حالياً', style: TextStyle(color: Colors.grey))),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _rows.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final row = _rows[index];
                  final isMain = row['isMain'] == 1 || row['isMain'] == true;
                  final type = _s(row, 'type');
                  return Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isMain ? Colors.teal.withValues(alpha: 0.06) : Colors.grey.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isMain ? Colors.teal.shade300 : Colors.grey.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          backgroundColor: Colors.teal.withValues(alpha: 0.12),
                          child: const Icon(Icons.wallet_rounded, color: Colors.teal, size: 18),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(_s(row, 'name'),
                                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                                  if (isMain) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.teal.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text('الرئيسية',
                                          style: TextStyle(fontSize: 10, color: Colors.teal, fontWeight: FontWeight.bold)),
                                    ),
                                  ],
                                ],
                              ),
                              _info(Icons.category_rounded, 'النوع', _types[type] ?? (type.isEmpty ? 'نقدية' : type)),
                              _info(Icons.money_rounded, 'الرصيد',
                                  '${_d(row, 'balance').toStringAsFixed(2)} ج.م'),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, color: Colors.teal, size: 20),
                          tooltip: 'تعديل الخزنة',
                          onPressed: () => _showEditDialog(row),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 20),
                          tooltip: 'حذف الخزنة',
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
