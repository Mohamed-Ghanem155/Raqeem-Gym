import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/theme/mobile_theme.dart';
import '../../../../core/services/licensing_service.dart';
import '../../../../core/services/permission_service.dart';
import '../../../../injection_container.dart' as di;
import '../../../license/presentation/widgets/premium_upsell_dialog.dart';
import '../../../members/presentation/pages/mobile_members_page.dart';
import '../../../attendance/presentation/pages/mobile_attendance_page.dart';
import '../../../subscriptions/presentation/pages/subscriptions_page.dart';
import '../../../pt/presentation/pages/pt_page.dart';
import '../../../payments/presentation/pages/payments_page.dart';
import '../../../pos/presentation/pages/pos_page.dart';
import '../../../classes/presentation/pages/classes_page.dart';
import '../../../lockers/presentation/pages/lockers_page.dart';
import '../../../reports/presentation/pages/reports_page.dart';
import '../../../bi/presentation/pages/bi_page.dart';
import '../../../crm/presentation/pages/crm_page.dart';
import '../../../branches/presentation/pages/branches_page.dart';
import '../../../settings/presentation/pages/settings_page.dart';
import '../../../erp/presentation/pages/erp_page.dart';
import '../../../shifts/presentation/pages/shifts_page.dart';
import '../../../dashboard/presentation/widgets/mobile_dashboard_widget.dart';
import '../widgets/mobile_bottom_nav.dart';
import '../widgets/mobile_more_bottom_sheet.dart';
import '../widgets/notification_bell_widget.dart';

/// واجهة موبايل مستقلة تمامًا عن نسخة الديسكتوب.
class MobileLayoutPage extends StatefulWidget {
  const MobileLayoutPage({super.key});

  @override
  State<MobileLayoutPage> createState() => _MobileLayoutPageState();
}

class _MobileLayoutPageState extends State<MobileLayoutPage> {
  int _selectedIndex = 0;

  /// فهارس الشاشات الأصلية للتبويبات الأربعة في الشريط السفلي.
  static const List<int> _tabScreens = [0, 1, 2, 5];

  int get _selectedTab {
    final i = _tabScreens.indexOf(_selectedIndex);
    return i >= 0 ? i : 4; // 4 = «المزيد»
  }

  List<Widget> get _screens => [
        MobileDashboardWidget(onNavigate: _handleNavigation),
        const MobileMembersPage(),
        const MobileAttendancePage(),
        const SubscriptionsPage(),
        const PtPage(),
        const PaymentsPage(),
        const PosPage(),
        const ClassesPage(),
        const LockersPage(),
        const ReportsPage(),
        BiPage(onNavigate: _handleNavigation),
        const CrmPage(),
        const BranchesPage(),
        const SettingsPage(),
        const ErpPage(),
        const ShiftsPage(),
      ];

  String? _permissionForIndex(int index) {
    switch (index) {
      case 1:
      case 2:
      case 3:
        return 'members';
      case 5:
        return 'payments';
      case 6:
        return 'pos';
      case 9:
      case 10:
        return 'reports';
      case 12:
        return 'branches';
      case 13:
        return 'settings';
      case 14:
        return 'erp';
      default:
        return null;
    }
  }

  Future<void> _handleNavigation(int index) async {
    final isPremium = di.sl<LicensingService>().current.isPremium;
    const proFeatures = [4, 6, 7, 8, 10, 11];
    if (!isPremium && proFeatures.contains(index)) {
      if (mounted) {
        PremiumUpsellDialog.show(context, featureIndex: index);
      }
      return;
    }

    final permission = _permissionForIndex(index);
    if (permission != null) {
      final allowed = await di.sl<PermissionService>().has(permission);
      if (!mounted) return;
      if (!allowed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('لا تملك صلاحية الدخول لهذه الشاشة'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
    }
    if (mounted) setState(() => _selectedIndex = index);
  }

  void _openMoreSheet() {
    final isPremium = di.sl<LicensingService>().current.isPremium;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MobileMoreBottomSheet(
        isPremium: isPremium,
        onItemSelected: (index) {
          Navigator.of(context).pop();
          _handleNavigation(index);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shell = PopScope(
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
        }
      },
      child: Scaffold(
        backgroundColor: MobileTheme.background,
        appBar: AppBar(
          backgroundColor: MobileTheme.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0.5,
          titleSpacing: 12.w,
          title: Row(
            children: [
              Container(
                width: 4.w,
                height: 20.h,
                decoration: BoxDecoration(
                  gradient: MobileTheme.gradient,
                  borderRadius: BorderRadius.circular(4.r),
                ),
              ),
              SizedBox(width: 9.w),
              Expanded(
                child: Text(
                  '🏋️ Raqeem Gym',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    color: MobileTheme.text,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            NotificationBellWidget(onNavigate: _handleNavigation),
            IconButton(
              tooltip: 'الملف الشخصي',
              icon: Icon(
                Icons.person_outline_rounded,
                size: 21.r,
                color: MobileTheme.primary,
              ),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('الملف الشخصي من الإعدادات')),
                );
              },
            ),
            SizedBox(width: 4.w),
          ],
        ),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: KeyedSubtree(
            key: ValueKey<int>(_selectedIndex),
            child: _screens[_selectedIndex],
          ),
        ),
        bottomNavigationBar: MobileBottomNav(
          selectedIndex: _selectedTab,
          onDestinationSelected: (tab) {
            if (tab == 4) {
              _openMoreSheet();
              return;
            }
            _handleNavigation(_tabScreens[tab]);
          },
        ),
      ),
    );
    return Theme(data: MobileTheme.theme, child: shell);
  }
}
