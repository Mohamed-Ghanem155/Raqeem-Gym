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

const _paymentMethods = <String>['نقدي', 'انستاباي', 'محفظة'];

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

class DayPassesTab extends StatefulWidget {
  const DayPassesTab({super.key});

  @override
  State<DayPassesTab> createState() => _DayPassesTabState();
}

class _DayPassesTabState extends State<DayPassesTab> {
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
      final rows = await _service.getDayPasses(branchId: branchId);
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
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final priceCtrl = TextEditingController(text: '35');
    final notesCtrl = TextEditingController();
    String payment = 'نقدي';
    String? error;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: const [
              Icon(Icons.confirmation_num_rounded, color: Colors.teal),
              SizedBox(width: 8),
              Text('إصدار تذكرة يوم'),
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
                      labelText: 'اسم العضو *',
                      prefixIcon: Icon(Icons.person_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'رقم الهاتف (اختياري — يربط التذكرة بعضو موجود)',
                      prefixIcon: Icon(Icons.phone_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'السعر *',
                      prefixIcon: Icon(Icons.money_rounded),
                      suffixText: 'ج.م',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey('daypass-payment-$payment'),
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
                final price = double.tryParse(priceCtrl.text.trim()) ?? 0;
                if (name.isEmpty) {
                  setDialogState(() => error = 'يرجى إدخال اسم الزائر');
                  return;
                }
                if (price <= 0) {
                  setDialogState(
                      () => error = 'سعر التذكرة يجب أن يكون أكبر من صفر');
                  return;
                }
                final phoneError = InputValidators.phoneError(phoneCtrl.text);
                if (phoneError != null) {
                  setDialogState(() => error = phoneError);
                  return;
                }
                try {
                  await _service.addDayPass(
                    memberName: name,
                    phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
                    price: price,
                    paymentMethod: payment,
                    notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                    branchId: await sl<BranchScopeService>().activeBranchId(),
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  _load();
                  _feedback('تم إصدار تذكرة يوم باسم "$name"');
                } catch (e) {
                  setDialogState(() => error = InputValidators.friendlyError(e, fallback: 'تعذّر إصدار التذكرة — راجع البيانات وحاول مرة أخرى'));
                }
              },
              child: const Text('إصدار التذكرة'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      nameCtrl.dispose();
      phoneCtrl.dispose();
      priceCtrl.dispose();
      notesCtrl.dispose();
    });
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
                    Icon(Icons.confirmation_num_rounded, color: Colors.teal, size: 26),
                    SizedBox(width: 10),
                    Text('تذاكر اليوم', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ],
                ),
                ElevatedButton.icon(
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('إصدار تذكرة'),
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
                child: Center(child: Text('لا توجد تذاكر يوم مسجّلة حالياً', style: TextStyle(color: Colors.grey))),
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
                          child: const Icon(Icons.person_rounded, color: Colors.teal, size: 18),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _s(row, 'memberName', 'member_name').isEmpty
                                    ? 'عضو غير محدد'
                                    : _s(row, 'memberName', 'member_name'),
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                              ),
                              _info(Icons.money_rounded, 'السعر', '${_d(row, 'price').toStringAsFixed(2)} ج.م'),
                              _info(Icons.credit_card_rounded, 'الدفع', _s(row, 'paymentMethod', 'payment_method')),
                              _info(Icons.calendar_today_rounded, 'التاريخ',
                                  _s(row, 'passDate', 'pass_date').isNotEmpty
                                      ? _s(row, 'passDate', 'pass_date')
                                      : _s(row, 'createdAt')),
                              _info(Icons.notes_rounded, 'ملاحظات', _s(row, 'notes')),
                            ],
                          ),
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
