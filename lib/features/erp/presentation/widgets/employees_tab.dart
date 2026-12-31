import 'package:flutter/material.dart';
import 'package:gym/core/services/gym_erp_service.dart';
import 'package:gym/core/services/branch_scope_service.dart';
import 'package:gym/core/utils/input_validators.dart';
import 'package:gym/core/utils/platform_utils.dart';
import 'package:gym/core/widgets/dialog_error_text.dart';
import 'package:gym/core/widgets/custom_card_widget.dart';
import 'package:gym/injection_container.dart';

void _snack(BuildContext context, String message, [Color color = Colors.teal]) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), backgroundColor: color),
  );
}

int _id(dynamic value) => value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;

String _text(Map<String, dynamic> row, String key) =>
    row[key] == null ? '' : row[key].toString();

double _num(Map<String, dynamic> row, String key) =>
    (row[key] as num?)?.toDouble() ?? 0.0;

/// تبويب الموظفين والرواتب والسلف.
class EmployeesTab extends StatefulWidget {
  const EmployeesTab({super.key});

  @override
  State<EmployeesTab> createState() => _EmployeesTabState();
}

class _EmployeesTabState extends State<EmployeesTab> {
  final _service = sl<GymErpService>();
  List<Map<String, dynamic>> _employees = [];
  List<Map<String, dynamic>> _payments = [];
  List<Map<String, dynamic>> _advances = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final branchId = await sl<BranchScopeService>().activeBranchId();
      final e = await _service.getEmployees(branchId: branchId);
      final p = await _service.getSalaryPayments();
      final a = await _service.getAdvances();
      if (mounted) {
        setState(() {
          _employees = e;
          _payments = p;
          _advances = a;
          _loading = false;
        });
      }
    } catch (err) {
      if (mounted) {
        setState(() => _loading = false);
        _snack(context, InputValidators.friendlyError(err, fallback: 'تعذّر إتمام العملية — راجع البيانات وحاول مرة أخرى'), Colors.red);
      }
    }
  }

  void _showAddEmployee() {
    final name = TextEditingController();
    final phone = TextEditingController();
    final position = TextEditingController();
    final salary = TextEditingController(text: '0');
    String? error;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.badge_rounded, color: Colors.teal),
            SizedBox(width: 8),
            Text('إضافة موظف'),
          ],
        ),
        content: SizedBox(
          width: PlatformUtils.dialogWidth(context, 480),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: name,
                decoration: const InputDecoration(labelText: 'الاسم *', prefixIcon: Icon(Icons.person_rounded)),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: position,
                decoration: const InputDecoration(labelText: 'الوظيفة', prefixIcon: Icon(Icons.work_rounded)),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'الهاتف', prefixIcon: Icon(Icons.phone_rounded)),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: salary,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'الراتب الشهري', prefixIcon: Icon(Icons.attach_money_rounded)),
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
              final validation = name.text.trim().isEmpty
                  ? 'يرجى إدخال اسم الموظف'
                  : InputValidators.phoneError(phone.text);
              if (validation != null) {
                setDialogState(() => error = validation);
                return;
              }
              try {
                await _service.addEmployee(
                  name: name.text.trim(),
                  phone: phone.text.trim().isEmpty ? null : phone.text.trim(),
                  position: position.text.trim().isEmpty ? null : position.text.trim(),
                  salary: double.tryParse(salary.text) ?? 0,
                );
              } catch (e) {
                setDialogState(() => error = InputValidators.friendlyError(e,
                    fallback: 'تعذّر حفظ الموظف — راجع البيانات وحاول مرة أخرى'));
                return;
              }
              if (ctx.mounted) Navigator.pop(ctx);
              _load();
              if (mounted) {
                _snack(context, 'تمت إضافة الموظف "${name.text.trim()}" بنجاح');
              }
            },
            child: const Text('إضافة'),
          ),
        ],
        ),
      ),
    ).whenComplete(() {
      name.dispose();
      phone.dispose();
      position.dispose();
      salary.dispose();
    });
  }

  void _showPaySalary(Map<String, dynamic> employee) {
    final amount = TextEditingController(
      text: _num(employee, 'salary').toStringAsFixed(2),
    );
    final period = TextEditingController(text: DateTime.now().toString().substring(0, 7));
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('صرف راتب: ${_text(employee, 'name')}'),
        content: SizedBox(
          width: PlatformUtils.dialogWidth(context, 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'المبلغ'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: period,
                decoration: const InputDecoration(labelText: 'الفترة (مثال 2026-11)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white),
            onPressed: () async {
              final value = double.tryParse(amount.text) ?? 0;
              if (value <= 0) {
                _snack(context, 'المبلغ غير صالح', Colors.orange);
                return;
              }
              await _service.paySalary(
                employeeId: _id(employee['id']),
                amount: value,
                period: period.text.trim(),
              );
              if (ctx.mounted) Navigator.pop(ctx);
              _load();
              if (mounted) {
                _snack(context, 'تم صرف الراتب وتسجيله في سجل التدقيق');
              }
            },
            child: const Text('صرف'),
          ),
        ],
      ),
    ).whenComplete(() {
      amount.dispose();
      period.dispose();
    });
  }

  void _showAddAdvance(Map<String, dynamic> employee) {
    final amount = TextEditingController();
    final months = TextEditingController(text: '1');
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('سلفة للموظف: ${_text(employee, 'name')}'),
        content: SizedBox(
          width: PlatformUtils.dialogWidth(context, 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'مبلغ السلفة'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: months,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'عدد الأقساط'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white),
            onPressed: () async {
              final value = double.tryParse(amount.text) ?? 0;
              final n = int.tryParse(months.text) ?? 1;
              if (value <= 0 || n < 1) {
                _snack(context, 'أدخل مبلغاً صحيحاً وعدد أقساط صالح', Colors.orange);
                return;
              }
              await _service.addAdvance(
                employeeId: _id(employee['id']),
                amount: value,
                months: n,
              );
              if (ctx.mounted) Navigator.pop(ctx);
              _load();
            },
            child: const Text('إضافة السلفة'),
          ),
        ],
      ),
    ).whenComplete(() {
      amount.dispose();
      months.dispose();
    });
  }

  void _showEditEmployee(Map<String, dynamic> employee) {
    final id = _id(employee['id']);
    final name = TextEditingController(text: _text(employee, 'name'));
    final phone = TextEditingController(text: _text(employee, 'phone'));
    final position = TextEditingController(text: _text(employee, 'position'));
    final salary = TextEditingController(text: _num(employee, 'salary').toStringAsFixed(2));
    String? error;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
        title: const Text('تعديل بيانات الموظف'),
        content: SizedBox(
          width: PlatformUtils.dialogWidth(context, 480),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(controller: name, decoration: const InputDecoration(labelText: 'الاسم *')),
              const SizedBox(height: 10),
              TextFormField(controller: position, decoration: const InputDecoration(labelText: 'الوظيفة')),
              const SizedBox(height: 10),
              TextFormField(controller: phone, decoration: const InputDecoration(labelText: 'الهاتف')),
              const SizedBox(height: 10),
              TextFormField(controller: salary, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الراتب')),
              DialogErrorText(message: error),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white),
            onPressed: () async {
              final validation = name.text.trim().isEmpty
                  ? 'يرجى إدخال اسم الموظف'
                  : InputValidators.phoneError(phone.text);
              if (validation != null) {
                setDialogState(() => error = validation);
                return;
              }
              try {
                await _service.updateEmployee(
                  id,
                  name: name.text.trim(),
                  position: position.text.trim(),
                  phone: phone.text.trim(),
                  salary: double.tryParse(salary.text),
                );
              } catch (e) {
                setDialogState(() => error = InputValidators.friendlyError(e,
                    fallback: 'تعذّر حفظ الموظف — راجع البيانات وحاول مرة أخرى'));
                return;
              }
              if (ctx.mounted) Navigator.pop(ctx);
              _load();
              if (mounted) _snack(context, 'تم حفظ بيانات الموظف بنجاح');
            },
            child: const Text('حفظ'),
          ),
        ],
        ),
      ),
    ).whenComplete(() {
      name.dispose(); phone.dispose(); position.dispose(); salary.dispose();
    });
  }

  Future<void> _deleteEmployee(Map<String, dynamic> employee) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الموظف'),
        content: Text('حذف ${_text(employee, 'name')} وكل رواتبه وسلفه؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _service.deleteEmployee(_id(employee['id']));
      _load();
    }
  }

  void _showPayAdvance(Map<String, dynamic> advance) {
    final amountCtrl = TextEditingController();
    final id = _id(advance['id']);
    final remaining =
        _num(advance, 'amount') - _num(advance, 'paidAmount');
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('سداد قسط سلفة'),
        content: SizedBox(
          width: PlatformUtils.dialogWidth(context, 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('المتبقي: ${remaining.toStringAsFixed(2)}'),
              const SizedBox(height: 12),
              TextFormField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'مبلغ القسط'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white),
            onPressed: () async {
              final value = double.tryParse(amountCtrl.text) ?? 0;
              if (value <= 0 || value > remaining + 0.01) {
                _snack(context, 'المبلغ غير صالح', Colors.orange);
                return;
              }
              try {
                await _service.payAdvanceInstallment(id, value);
                if (ctx.mounted) Navigator.pop(ctx);
                _load();
                if (mounted) {
                  _snack(context, 'تم تسجيل القسط وإضافة المبلغ للخزنة');
                }
              } catch (e) {
                if (mounted) _snack(context, InputValidators.friendlyError(e, fallback: 'تعذّر إتمام العملية — راجع البيانات وحاول مرة أخرى'), Colors.red);
              }
            },
            child: const Text('سداد'),
          ),
        ],
      ),
    ).whenComplete(() => amountCtrl.dispose());
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('الموظفون والرواتب', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              const Spacer(),
              ElevatedButton.icon(
                onPressed: _showAddEmployee,
                icon: const Icon(Icons.person_add_rounded),
                label: const Text('إضافة موظف'),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'عمليات الراتب: ${_payments.length}  |  السلف: ${_advances.length}',
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 12),
          if (_employees.isEmpty)
            const CustomCardWidget(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('لا يوجد موظفون بعد')),
              ),
            )
          else
            ..._employees.map(
              (e) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CustomCardWidget(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFE6F4F1),
                      child: Icon(Icons.badge_rounded, color: Colors.teal),
                    ),
                    title: Text(_text(e, 'name')),
                    subtitle: Text(
                      '${_text(e, 'position').isEmpty ? 'بدون وظيفة محددة' : _text(e, 'position')}'
                      '  |  الراتب: ${_num(e, 'salary').toStringAsFixed(2)}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'تعديل',
                          onPressed: () => _showEditEmployee(e),
                          icon: const Icon(Icons.edit_outlined, color: Colors.indigo),
                        ),
                        IconButton(
                          tooltip: 'صرف راتب',
                          onPressed: () => _showPaySalary(e),
                          icon: const Icon(Icons.payments_rounded, color: Colors.teal),
                        ),
                        IconButton(
                          tooltip: 'سلفة',
                          onPressed: () => _showAddAdvance(e),
                          icon: const Icon(Icons.request_quote_rounded, color: Colors.indigo),
                        ),
                        IconButton(
                          tooltip: 'حذف',
                          onPressed: () => _deleteEmployee(e),
                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 24),
          const Text('السلف المسجّلة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (_advances.isEmpty)
            const CustomCardWidget(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: Text('لا توجد سلف مسجّلة')),
              ),
            )
          else
            ..._advances.map(
              (a) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CustomCardWidget(
                  child: ListTile(
                    leading: const Icon(Icons.request_quote_rounded, color: Colors.indigo),
                    title: Text('سلفة — الموظف #${_text(a, 'employeeId')}'),
                    subtitle: Text(
                      'المبلغ: ${_num(a, 'amount').toStringAsFixed(2)}  |  '
                      'مدفوع: ${_num(a, 'paidAmount').toStringAsFixed(2)}  |  '
                      'الحالة: ${_text(a, 'status')}',
                    ),
                    trailing: (_num(a, 'amount') - _num(a, 'paidAmount')) > 0.01
                        ? TextButton.icon(
                            onPressed: () => _showPayAdvance(a),
                            icon: const Icon(Icons.payments_rounded, size: 16),
                            label: const Text('سداد قسط'),
                          )
                        : const Icon(Icons.check_circle_rounded, color: Colors.green),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
