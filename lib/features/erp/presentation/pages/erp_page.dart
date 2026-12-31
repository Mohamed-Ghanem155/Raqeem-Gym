import 'package:flutter/material.dart';

import 'package:gym/core/widgets/custom_header_widget.dart';
import 'package:gym/core/widgets/custom_card_widget.dart';
import 'package:gym/core/services/gym_erp_service.dart';
import 'package:gym/core/services/branch_scope_service.dart';
import 'package:gym/injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';

import '../widgets/suppliers_tab.dart';
import '../widgets/purchases_tab.dart';
import '../widgets/expenses_tab.dart';
import '../widgets/treasuries_tab.dart';
import '../widgets/stock_tab.dart';
import '../widgets/day_passes_tab.dart';
import '../widgets/permissions_tab.dart';
import '../widgets/employees_tab.dart';
import '../widgets/audit_tab.dart';

/// صفحة الإدارة المالية والتشغيلية — 9 تبويبات بدون BLoC.
class ErpPage extends StatefulWidget {
  const ErpPage({super.key});

  @override
  State<ErpPage> createState() => _ErpPageState();
}

class _ErpPageState extends State<ErpPage> with SingleTickerProviderStateMixin {
  final _service = sl<GymErpService>();
  late final TabController _tabController;

  static const _tabs = <Tab>[
    Tab(text: 'الموردون', icon: Icon(Icons.people_alt_rounded, size: 18)),
    Tab(text: 'المشتريات', icon: Icon(Icons.shopping_cart_rounded, size: 18)),
    Tab(text: 'المصروفات', icon: Icon(Icons.receipt_long_rounded, size: 18)),
    Tab(text: 'الخزائن', icon: Icon(Icons.account_balance_wallet_rounded, size: 18)),
    Tab(text: 'المخزون', icon: Icon(Icons.inventory_2_rounded, size: 18)),
    Tab(text: 'تذاكر اليوم', icon: Icon(Icons.confirmation_num_rounded, size: 18)),
    Tab(text: 'الصلاحيات', icon: Icon(Icons.key_rounded, size: 18)),
    Tab(text: 'الموظفون', icon: Icon(Icons.badge_rounded, size: 18)),
    Tab(text: 'سجل التدقيق', icon: Icon(Icons.history_rounded, size: 18)),
  ];

  static const _views = <Widget>[
    SuppliersTab(),
    PurchasesTab(),
    ExpensesTab(),
    TreasuriesTab(),
    StockTab(),
    DayPassesTab(),
    PermissionsTab(),
    EmployeesTab(),
    AuditTab(),
  ];

  Map<String, int> _summary = const {
    'suppliers': 0,
    'treasuries': 0,
    'passes': 0,
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging && mounted) {
        setState(() {});
        _refreshSummary();
      }
    });
    // أي إضافة/تعديل/حذف داخل التبويبات يحدّث شيبس العدّ فورًا (C-D6).
    _service.changes.addListener(_refreshSummary);
    _refreshSummary();
  }

  Future<void> _refreshSummary() async {
    final summary = await _fetchSummary();
    if (mounted) setState(() => _summary = summary);
  }

  @override
  void dispose() {
    _service.changes.removeListener(_refreshSummary);
    _tabController.dispose();
    super.dispose();
  }

  Future<Map<String, int>> _fetchSummary() async {
    try {
      final branchId = await sl<BranchScopeService>().activeBranchId();
      final suppliers = await _service.getSuppliers();
      final treasuries = await _service.getTreasuries(branchId: branchId);
      final passes = await _service.getDayPasses(branchId: branchId);
      return {
        'suppliers': suppliers.length,
        'treasuries': treasuries.length,
        'passes': passes.length,
      };
    } catch (_) {
      return {'suppliers': 0, 'treasuries': 0, 'passes': 0};
    }
  }

  Widget _chip(String label, int value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.teal.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.teal.withValues(alpha: 0.25)),
      ),
      child: Text(
        '$label: $value',
        style: const TextStyle(fontSize: 11.5, color: Colors.teal, fontWeight: FontWeight.bold),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final compact = PlatformUtils.useCompactLayout(context);

    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CustomHeaderWidget(
                  title: 'الإدارة المالية والتشغيلية',
                  subtitle: 'إدارة الموردين والمشتريات والمصروفات والخزائن والمخزون والصلاحيات وسجل التدقيق',
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _chip('الموردون', _summary['suppliers'] ?? 0),
                    _chip('الخزائن', _summary['treasuries'] ?? 0),
                    _chip('تذاكر اليوم', _summary['passes'] ?? 0),
                  ],
                ),
                const SizedBox(height: 16),
                CustomCardWidget(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  enableHover: false,
                  child: TabBar(
                    controller: _tabController,
                    tabs: _tabs,
                    isScrollable: compact,
                    indicatorColor: Colors.teal,
                    indicatorWeight: 3,
                    labelColor: Colors.teal,
                    unselectedLabelColor: Colors.grey,
                    labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                    unselectedLabelStyle: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(child: TabBarView(controller: _tabController, children: _views)),
        ],
    );
  }
}
