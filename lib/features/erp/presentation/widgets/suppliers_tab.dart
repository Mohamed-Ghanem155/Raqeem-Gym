import 'package:flutter/material.dart';

import 'package:gym/core/widgets/custom_card_widget.dart';
import 'package:gym/core/services/gym_erp_service.dart';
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

int _id(dynamic value) => value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;

Widget _info(IconData icon, String label, String value) {
  return Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      children: [
        Icon(icon, size: 15, color: Colors.teal),
        const SizedBox(width: 6),
        Text('$label: ', style: const TextStyle(fontSize: 12, color: Colors.grey)),
        Expanded(
          child: Text(
            value.isEmpty ? '—' : value,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class SuppliersTab extends StatefulWidget {
  const SuppliersTab({super.key});

  @override
  State<SuppliersTab> createState() => _SuppliersTabState();
}

class _SuppliersTabState extends State<SuppliersTab> {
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
      final rows = await _service.getSuppliers();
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
    final companyCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final notesCtrl = TextEditingController();

    String? error;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: const [
            Icon(Icons.person_add_rounded, color: Colors.teal),
            SizedBox(width: 8),
            Text('إضافة مورد جديد'),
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
                    labelText: 'اسم المورد *',
                    prefixIcon: Icon(Icons.person_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: companyCtrl,
                  decoration: const InputDecoration(
                    labelText: 'الشركة',
                    prefixIcon: Icon(Icons.business_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'رقم الهاتف',
                    prefixIcon: Icon(Icons.phone_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'البريد الإلكتروني',
                    prefixIcon: Icon(Icons.email_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: addressCtrl,
                  decoration: const InputDecoration(
                    labelText: 'العنوان',
                    prefixIcon: Icon(Icons.location_on_rounded),
                  ),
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
              final validation = name.isEmpty
                  ? 'يرجى إدخال اسم المورد'
                  : InputValidators.emailError(emailCtrl.text) ??
                      InputValidators.phoneError(phoneCtrl.text);
              if (validation != null) {
                setDialogState(() => error = validation);
                return;
              }
              try {
                await _service.addSupplier(
                  name: name,
                  company: companyCtrl.text.trim().isEmpty ? null : companyCtrl.text.trim(),
                  phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
                  email: emailCtrl.text.trim().isEmpty ? null : emailCtrl.text.trim(),
                  address: addressCtrl.text.trim().isEmpty ? null : addressCtrl.text.trim(),
                  notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                );
                if (ctx.mounted) Navigator.pop(ctx);
                _load();
                _feedback('تمت إضافة المورد "$name" بنجاح');
              } catch (e) {
                setDialogState(() => error = InputValidators.friendlyError(e,
                    fallback: 'تعذّر حفظ المورد — راجع البيانات وحاول مرة أخرى'));
              }
            },
            child: const Text('إضافة المورد'),
          ),
        ],
        ),
      ),
    ).whenComplete(() {
      nameCtrl.dispose();
      companyCtrl.dispose();
      phoneCtrl.dispose();
      emailCtrl.dispose();
      addressCtrl.dispose();
      notesCtrl.dispose();
    });
  }

  void _showEditDialog(Map<String, dynamic> row) {
    final id = _id(row['id']);
    final name = TextEditingController(text: _s(row, 'name'));
    final company = TextEditingController(text: _s(row, 'company'));
    final phone = TextEditingController(text: _s(row, 'phone'));
    final email = TextEditingController(text: _s(row, 'email'));
    final address = TextEditingController(text: _s(row, 'address'));
    String? error;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
        title: const Text('تعديل بيانات المورد'),
        content: SingleChildScrollView(
          child: SizedBox(
            width: PlatformUtils.dialogWidth(context, 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(controller: name, decoration: const InputDecoration(labelText: 'الاسم *')),
                const SizedBox(height: 10),
                TextFormField(controller: company, decoration: const InputDecoration(labelText: 'الشركة')),
                const SizedBox(height: 10),
                TextFormField(controller: phone, decoration: const InputDecoration(labelText: 'الهاتف')),
                const SizedBox(height: 10),
                TextFormField(controller: email, decoration: const InputDecoration(labelText: 'البريد')),
                const SizedBox(height: 10),
                TextFormField(controller: address, decoration: const InputDecoration(labelText: 'العنوان')),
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
              final validation = name.text.trim().isEmpty
                  ? 'يرجى إدخال اسم المورد'
                  : InputValidators.emailError(email.text) ??
                      InputValidators.phoneError(phone.text);
              if (validation != null) {
                setDialogState(() => error = validation);
                return;
              }
              try {
                await _service.updateSupplier(id, {
                  'name': name.text.trim(),
                  'company': company.text.trim(),
                  'phone': phone.text.trim(),
                  'email': email.text.trim(),
                  'address': address.text.trim(),
                });
              } catch (e) {
                setDialogState(() => error = InputValidators.friendlyError(e,
                    fallback: 'تعذّر حفظ المورد — راجع البيانات وحاول مرة أخرى'));
                return;
              }
              if (ctx.mounted) Navigator.pop(ctx);
              _load();
              _feedback('تم حفظ بيانات المورد بنجاح');
            },
            child: const Text('حفظ'),
          ),
        ],
        ),
      ),
    ).whenComplete(() {
      name.dispose(); company.dispose(); phone.dispose(); email.dispose(); address.dispose();
    });
  }

  Future<void> _deleteRow(Map<String, dynamic> row) async {
    final id = _id(row['id']);
    final name = _s(row, 'name');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('حذف المورد'),
        content: SizedBox(
          width: PlatformUtils.dialogWidth(context, 380),
          child: Text('هل أنت متأكد من حذف المورد "$name"؟'),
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
      await _service.deleteSupplier(id);
      _load();
      _feedback('تم حذف المورد "$name"');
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
                    Icon(Icons.people_alt_rounded, color: Colors.teal, size: 26),
                    SizedBox(width: 10),
                    Text('الموردون', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ],
                ),
                ElevatedButton.icon(
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('إضافة مورد'),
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
                child: Center(child: Text('لا يوجد موردون مسجّلون حالياً', style: TextStyle(color: Colors.grey))),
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
                          child: Text(
                            _s(row, 'name').isEmpty ? '؟' : _s(row, 'name')[0],
                            style: const TextStyle(color: Colors.teal, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _s(row, 'name'),
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                              ),
                              _info(Icons.business_rounded, 'الشركة', _s(row, 'company')),
                              _info(Icons.phone_rounded, 'الهاتف', _s(row, 'phone')),
                              _info(Icons.email_rounded, 'البريد', _s(row, 'email')),
                              _info(Icons.location_on_rounded, 'العنوان', _s(row, 'address')),
                              _info(Icons.notes_rounded, 'ملاحظات', _s(row, 'notes')),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, color: Colors.teal, size: 20),
                          tooltip: 'تعديل المورد',
                          onPressed: () => _showEditDialog(row),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 20),
                          tooltip: 'حذف المورد',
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
