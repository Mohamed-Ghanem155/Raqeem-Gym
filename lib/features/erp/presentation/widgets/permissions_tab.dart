import 'package:flutter/material.dart';
import 'package:gym/core/utils/input_validators.dart';

import 'package:gym/core/widgets/custom_card_widget.dart';
import 'package:gym/core/services/gym_erp_service.dart';
import 'package:gym/core/services/permission_service.dart';
import 'package:gym/injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';

void _snack(BuildContext context, String message, [Color color = Colors.teal]) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), backgroundColor: color),
  );
}

class PermissionsTab extends StatefulWidget {
  const PermissionsTab({super.key});

  @override
  State<PermissionsTab> createState() => _PermissionsTabState();
}

class _PermissionsTabState extends State<PermissionsTab> {
  final _service = sl<GymErpService>();

  static const roles = <String, String>{
    'admin': 'مدير النظام',
    'receptionist': 'موظف الاستقبال (كاشير)',
    'trainer': 'كابتن / مدرب',
  };
  static const permissionLabels = <String, String>{
    'members': 'إدارة الأعضاء',
    'pt': 'التدريب الشخصي (PT)',
    'payments': 'المدفوعات',
    'pos': 'نقطة البيع',
    'classes': 'الحصص الجماعية',
    'lockers': 'اللوكرز والمفاتيح',
    'reports': 'التقارير',
    'crm': 'الأتمتة والـ CRM',
    'branches': 'الفروع والصالات',
    'settings': 'الإعدادات',
    'erp': 'الإدارة المالية والتشغيلية',
  };
  static const permissionIcons = <String, IconData>{
    'members': Icons.people_rounded,
    'pt': Icons.fitness_center_rounded,
    'payments': Icons.payments_rounded,
    'pos': Icons.point_of_sale_rounded,
    'classes': Icons.groups_rounded,
    'lockers': Icons.lock_rounded,
    'reports': Icons.bar_chart_rounded,
    'crm': Icons.smart_toy_rounded,
    'branches': Icons.business_rounded,
    'settings': Icons.settings_rounded,
    'erp': Icons.account_balance_wallet_rounded,
  };

  String _role = 'admin';
  Map<String, bool> _permissions = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final permissions = await _service.getPermissions(_role);
      if (mounted) setState(() { _permissions = permissions; _isLoading = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _snack(context, InputValidators.friendlyError(e, fallback: 'تعذّر إتمام العملية — حاول مرة أخرى'), Colors.red);
      }
    }
  }

  void _feedback(String message, [Color color = Colors.teal]) {
    if (!mounted) return;
    _snack(context, message, color);
  }

  Future<void> _toggle(String key, bool value) async {
    setState(() => _permissions[key] = value);
    try {
      await _service.setPermission(_role, key, value);
      _feedback('تم ${value ? 'منح' : 'إلغاء'} صلاحية "${permissionLabels[key] ?? key}" لدور ${roles[_role] ?? _role}');
    } catch (e) {
      if (mounted) {
        setState(() => _permissions[key] = !value);
        _snack(context, InputValidators.friendlyError(e, fallback: 'تعذّر إتمام العملية — حاول مرة أخرى'), Colors.red);
      }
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
              children: const [
                Icon(Icons.key_rounded, color: Colors.teal, size: 26),
                SizedBox(width: 10),
                Text('صلاحيات المستخدمين', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'اختر الدور ثم فعّل أو ألغِ كل صلاحية — تُحفظ التغييرات فوراً.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: PlatformUtils.dialogWidth(context, 480),
              child: DropdownButtonFormField<String>(
                initialValue: _role,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'الدور',
                  prefixIcon: Icon(Icons.admin_panel_settings_rounded, color: Colors.teal),
                ),
                items: roles.entries
                    .map((e) => DropdownMenuItem<String>(value: e.key, child: Text(e.value)))
                    .toList(),
                onChanged: (v) {
                  if (v == null || v == _role) return;
                  setState(() => _role = v);
                  _load();
                },
              ),
            ),
            const SizedBox(height: 18),
            if (_isLoading)
              const Center(heightFactor: 3, child: CircularProgressIndicator())
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: permissionLabels.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final key = permissionLabels.keys.elementAt(index);
                  // غياب صف صريح يعني الافتراضي للدور، لا يعني الإلغاء.
                  final allowed = _permissions[key] ??
                      (PermissionService.defaults[_role]?.contains(key) ??
                          false);
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: allowed ? Colors.teal.withValues(alpha: 0.06) : Colors.grey.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
                    ),
                    child: SwitchListTile(
                      secondary: Icon(permissionIcons[key], color: allowed ? Colors.teal : Colors.grey),
                      title: Text(permissionLabels[key]!,
                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold)),
                      subtitle: Text(key, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                      value: allowed,
                      activeThumbColor: Colors.teal,
                      onChanged: (value) => _toggle(key, value),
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
