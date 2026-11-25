import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:window_manager/window_manager.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/platform_utils.dart';
import '../widgets/sidebar_widget.dart';
import '../widgets/mobile_drawer_widget.dart';
import 'mobile_layout_page.dart';
import '../widgets/live_clock_widget.dart';
import '../widgets/notification_bell_widget.dart';
import '../widgets/quick_member_search_dialog.dart';
import '../../../../core/services/dialog_bus.dart';
import '../../../../core/services/branch_scope_service.dart';
import '../../../../core/services/permission_service.dart';
import '../../../members/presentation/pages/members_page.dart';
import '../../../dashboard/presentation/pages/dashboard_page.dart';
import '../../../attendance/presentation/pages/attendance_page.dart';
import '../../../subscriptions/presentation/pages/subscriptions_page.dart';
import '../../../pt/presentation/pages/pt_page.dart';
import '../../../classes/presentation/pages/classes_page.dart';
import '../../../lockers/presentation/pages/lockers_page.dart';
import '../../../payments/presentation/pages/payments_page.dart';
import '../../../pos/presentation/pages/pos_page.dart';
import '../../../reports/presentation/pages/reports_page.dart';
import '../../../bi/presentation/pages/bi_page.dart';
import '../../../crm/presentation/pages/crm_page.dart';
import '../../../branches/presentation/pages/branches_page.dart';
import '../../../erp/presentation/pages/erp_page.dart';
import '../../../shifts/presentation/pages/shifts_page.dart';
import '../../../settings/presentation/pages/settings_page.dart';
import '../../../../core/services/licensing_service.dart';
import '../../../../core/services/clock_integrity_service.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/shift_service.dart';
import '../../../shifts/domain/entities/shift.dart';
import '../../../shifts/presentation/widgets/open_shift_dialog.dart';
import '../../../shifts/presentation/widgets/close_shift_dialog.dart';
import '../../../license/presentation/widgets/license_activation_dialog.dart';
import '../../../license/presentation/widgets/premium_upsell_dialog.dart';
import '../../../../injection_container.dart' as di;

class MainLayoutPage extends StatefulWidget {
  const MainLayoutPage({super.key});

  @override
  State<MainLayoutPage> createState() => _MainLayoutPageState();
}

class _MainLayoutPageState extends State<MainLayoutPage> with WindowListener {
  int _selectedIndex = 0;

  /// عند F5: زد هذا الرقم ليُعاد بناء الشاشة الحالية (تحميل البيانات من جديد).
  int _refreshTick = 0;
  bool _isMaximized = false;

  /// مفتاح Scaffold الخاص بتخطيط الموبايل (لفتح الـ Drawer من الشريط السفلي).
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    if (PlatformUtils.isDesktop) {
      windowManager.addListener(this);
    }
    HardwareKeyboard.instance.addHandler(_globalKeyHandler);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _checkLicenseOnStartup();
      _checkClockIntegrity();
      if (PlatformUtils.isDesktop) {
        try {
          final max = await windowManager.isMaximized();
          if (mounted) setState(() => _isMaximized = max);
        } catch (_) {}
      }
    });
  }

  @override
  void dispose() {
    if (PlatformUtils.isDesktop) {
      windowManager.removeListener(this);
    }
    HardwareKeyboard.instance.removeHandler(_globalKeyHandler);
    super.dispose();
  }

  @override
  void onWindowMaximize() {
    if (mounted) setState(() => _isMaximized = true);
  }

  @override
  void onWindowUnmaximize() {
    if (mounted) setState(() => _isMaximized = false);
  }

  @override
  void onWindowRestore() {
    if (mounted) setState(() => _isMaximized = false);
  }

  /// اختصارات سطح المكتب (الجيم يستخدم لوحة مفاتيح وقارئ باركود باستمرار):
  ///   F1 بحث سريع عن مشترك من أي صفحة | F2 إضافة مشترك جديد
  ///   F3 شاشة الحضور | F4 البوفيه (POS) | F5 تحديث الشاشة | Esc إغلاق النوافذ
  bool _globalKeyHandler(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.escape) {
      final nav = Navigator.of(context, rootNavigator: true);
      if (nav.canPop()) {
        nav.pop(); // Esc يغلق أي Dialog/BottomSheet مفتوح
        return true;
      }
      return false;
    }
    if (key == LogicalKeyboardKey.f1) {
      _showQuickSearch();
      return true;
    }
    if (key == LogicalKeyboardKey.f2) {
      _handleNavigation(1); // تبويب الأعضاء
      DialogBus()
          .requestAddMember(); // تفتح صفحة الأعضاء نافذة الإضافة فور بناءها
      return true;
    }
    if (key == LogicalKeyboardKey.f3) {
      _handleNavigation(2); // الحضور
      return true;
    }
    if (key == LogicalKeyboardKey.f4) {
      _handleNavigation(6); // البوفيه (POS) — يحترم بوابة الترخيص
      return true;
    }
    if (key == LogicalKeyboardKey.f5) {
      setState(
        () => _refreshTick++,
      ); // إعادة بناء الشاشة الحالية → إعادة تحميل بياناتها
      return true;
    }
    return false;
  }

  void _showQuickSearch() {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (_) => QuickMemberSearchDialog(
        onOpenMembersTab: (_) => _handleNavigation(1),
      ),
    );
  }

  Future<void> _checkLicenseOnStartup() async {
    try {
      final licenseService = di.sl<LicensingService>();
      final info = await licenseService.validateLicense();
      if (!info.isValid && !info.isTrialMode && mounted) {
        // الحوار قابل للإغلاق: يمكن المتابعة في الوضع الأساسي أو تشغيل النسخة التجريبية.
        await LicenseActivationDialog.show(context, isDismissible: true);
        if (mounted) setState(() {});
      }
    } catch (e) {
      debugPrint('[MainLayout] License check on startup error: $e');
    }
  }

  /// فحص سلامة ساعة النظام عند الإقلاع (يكشف التلاعب بالرجوع/القفز).
  Future<void> _checkClockIntegrity() async {
    try {
      final clock = di.sl<ClockIntegrityService>();
      final report = await clock.checkClock();
      if (!report.anomalyDetected || !mounted) return;

      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(
                report.anomaly == ClockAnomaly.backward
                    ? Icons.history_toggle_off_rounded
                    : Icons.fast_forward_rounded,
                color: Colors.orange,
                size: 26,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'تنبيه: تغيّر في ساعة النظام',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: Text(
            report.message,
            style: const TextStyle(fontSize: 13, height: 1.6),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('فهمت'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.shade800,
              ),
              onPressed: () async {
                await clock.trustCurrentTime();
                if (ctx.mounted) Navigator.pop(ctx);
              },
              icon: const Icon(Icons.verified_rounded, size: 18),
              label: const Text('اعتماد الوقت الحالي'),
            ),
          ],
        ),
      );
    } catch (e) {
      debugPrint('[MainLayout] clock integrity check failed: $e');
    }
  }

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
      PremiumUpsellDialog.show(context, featureIndex: index);
      return;
    }

    final permission = _permissionForIndex(index);
    if (permission != null) {
      final allowed = await di.sl<PermissionService>().has(permission);
      if (!allowed && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('لا تملك صلاحية الدخول لهذه الشاشة'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
    }
    setState(() => _selectedIndex = index);
  }

  List<Widget> get _screens => [
    DashboardPage(onNavigate: _handleNavigation), // 0: Dashboard
    const MembersPage(), // 1: Members
    const AttendancePage(), // 2: Attendance
    const SubscriptionsPage(), // 3: Subscriptions
    const PtPage(), // 4: Personal Training (PT) 👑
    const PaymentsPage(), // 5: Payments
    const PosPage(), // 6: POS & Buffet 👑
    const ClassesPage(), // 7: Group Fitness Classes 🏋️‍♂️ 👑
    const LockersPage(), // 8: Lockers & Keys 🔑 👑
    const ReportsPage(), // 9: Reports
    BiPage(onNavigate: _handleNavigation), // 10: Business Intelligence (BI) 👑
    const CrmPage(), // 11: Smart CRM & WhatsApp Auto-Bot 🤖 👑
    const BranchesPage(), // 12: Branches & Halls 🏢
    const SettingsPage(), // 13: Settings
    const ErpPage(), // 14: ERP 💼
    const ShiftsPage(), // 15: Shifts 🕒
  ];

  @override
  Widget build(BuildContext context) {
    if (PlatformUtils.isMobile) {
      return const MobileLayoutPage();
    }
    if (!PlatformUtils.isDesktop) {
      return _buildMobileScaffold(context);
    }
    return _buildDesktopScaffold(context);
  }

  // ═══════════════════════════════════════════════════════════════════
  //  تخطيط الموبايل: Drawer بالقائمة الكاملة + شريط تنقل سفلي + AppBar
  // ═══════════════════════════════════════════════════════════════════

  /// التبويبات السريعة في الشريط السفلي (فهارس الشاشات الأصلية).
  static const List<int> _mobileTabScreens = [0, 1, 2, 6];

  int get _mobileSelectedTab {
    final i = _mobileTabScreens.indexOf(_selectedIndex);
    return i >= 0 ? i : 4; // 4 = «المزيد» يفتح القائمة الكاملة
  }

  Widget _buildMobileScaffold(BuildContext context) {
    return PopScope(
      // زر الرجوع في أندرويد: يرجع للرئيسية بدل إغلاق التطبيق فجأة
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: AppTheme.backgroundColor,
        drawer: MobileDrawerWidget(
          selectedIndex: _selectedIndex,
          onItemSelected: (index) {
            Navigator.of(context).pop();
            _handleNavigation(index);
          },
          onLogout: () {
            Navigator.of(context).pop();
            _confirmLogout();
          },
        ),
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0.5,
          titleSpacing: 0,
          leading: IconButton(
            icon: Container(
              padding: EdgeInsets.all(6.r),
              decoration: BoxDecoration(
                color: AppTheme.backgroundColor,
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: const Icon(Icons.menu_rounded, color: AppTheme.primaryColor, size: 20),
            ),
            onPressed: () => _scaffoldKey.currentState?.openDrawer(),
          ),
          title: Row(
            children: [
              Container(
                width: 3.5.w,
                height: 18.h,
                decoration: BoxDecoration(
                  gradient: AppTheme.accentGradient,
                  borderRadius: BorderRadius.circular(4.r),
                ),
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: Text(
                    _getPageTitle(_selectedIndex),
                    key: ValueKey('mobile_title_$_selectedIndex'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5.sp,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ),
              ),
              SizedBox(width: 6.w),
              // Shift Status Chip
              ValueListenableBuilder<Shift?>(
                valueListenable: di.sl<ShiftService>().activeShiftNotifier,
                builder: (context, shift, _) {
                  final isOpen = shift != null;
                  return InkWell(
                    onTap: () {
                      if (isOpen) {
                        showDialog(
                          context: context,
                          builder: (_) => CloseShiftDialog(activeShift: shift),
                        );
                      } else {
                        showDialog(
                          context: context,
                          builder: (_) => const OpenShiftDialog(),
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(8.r),
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 3.h),
                      decoration: BoxDecoration(
                        color: isOpen ? Colors.green.shade50 : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8.r),
                        border: Border.all(
                          color: isOpen ? Colors.green.shade300 : Colors.grey.shade300,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6.5.r,
                            height: 6.5.r,
                            decoration: BoxDecoration(
                              color: isOpen ? Colors.green : Colors.grey,
                              shape: BoxShape.circle,
                            ),
                          ),
                          SizedBox(width: 4.w),
                          Text(
                            isOpen ? '#${shift.id}' : 'وردية 🔒',
                            style: TextStyle(
                              fontSize: 10.sp,
                              fontWeight: FontWeight.bold,
                              color: isOpen ? Colors.green.shade900 : Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              SizedBox(width: 4.w),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'بحث سريع',
              icon: Container(
                padding: EdgeInsets.all(6.r),
                decoration: BoxDecoration(
                  color: AppTheme.backgroundColor,
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: const Icon(Icons.search_rounded, color: AppTheme.primaryColor, size: 19),
              ),
              onPressed: _showQuickSearch,
            ),
            NotificationBellWidget(onNavigate: _handleNavigation),
            SizedBox(width: 4.w),
          ],
        ),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: KeyedSubtree(
            key: ValueKey('mobile_${_selectedIndex}_$_refreshTick'),
            child: _screens[_selectedIndex],
          ),
        ),
        bottomNavigationBar: NavigationBarTheme(
          data: NavigationBarThemeData(
            height: 62.h,
            indicatorColor: AppTheme.accentColor.withValues(alpha: 0.14),
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final isSelected = states.contains(WidgetState.selected);
              return TextStyle(
                fontSize: 11.sp,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? AppTheme.accentColor : Colors.grey.shade700,
              );
            }),
            iconTheme: WidgetStateProperty.resolveWith((states) {
              final isSelected = states.contains(WidgetState.selected);
              return IconThemeData(
                size: 21.r,
                color: isSelected ? AppTheme.accentColor : Colors.grey.shade600,
              );
            }),
          ),
          child: NavigationBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            selectedIndex: _mobileSelectedTab,
            onDestinationSelected: (tab) {
              if (tab == 4) {
                _scaffoldKey.currentState?.openDrawer();
                return;
              }
              _handleNavigation(_mobileTabScreens[tab]);
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard_rounded),
                label: 'الرئيسية',
              ),
              NavigationDestination(
                icon: Icon(Icons.people_alt_outlined),
                selectedIcon: Icon(Icons.people_alt_rounded),
                label: 'الأعضاء',
              ),
              NavigationDestination(
                icon: Icon(Icons.fingerprint_outlined),
                selectedIcon: Icon(Icons.fingerprint_rounded),
                label: 'الحضور',
              ),
              NavigationDestination(
                icon: Icon(Icons.point_of_sale_outlined),
                selectedIcon: Icon(Icons.point_of_sale_rounded),
                label: 'الكاشير',
              ),
              NavigationDestination(
                icon: Icon(Icons.menu_rounded),
                selectedIcon: Icon(Icons.menu_open_rounded),
                label: 'المزيد',
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تسجيل خروج'),
        content: const Text('هل أنت متأكد من تسجيل الخروج من الحساب الحالي؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              di.sl<AuthService>().logout();
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text(
              'تأكيد الخروج',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  //  تخطيط سطح المكتب (كما كان)
  // ═══════════════════════════════════════════════════════════════════

  Widget _buildDesktopScaffold(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: Column(
        children: [
          // 1. Custom Title Bar (Always LTR so buttons stay on right)
          Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              height: 32,
              child: Row(
                children: [
                  Expanded(
                    child: DragToMoveArea(
                      child: Container(color: Colors.transparent),
                    ),
                  ),
                  _buildWindowButton(
                    Icons.remove_rounded,
                    () => windowManager.minimize(),
                    tooltip: 'تصغير',
                  ),
                  _buildWindowButton(
                    _isMaximized
                        ? Icons.filter_none_rounded
                        : Icons.crop_square_rounded,
                    () async {
                      if (await windowManager.isMaximized()) {
                        await windowManager.unmaximize();
                      } else {
                        await windowManager.maximize();
                      }
                    },
                    tooltip: _isMaximized ? 'استعادة لأسفل' : 'تكبير',
                  ),
                  _buildWindowButton(
                    Icons.close_rounded,
                    () => windowManager.close(),
                    hoverColor: Colors.red.shade600,
                    iconColorOnHover: Colors.white,
                    tooltip: 'إغلاق',
                  ),
                ],
              ),
            ),
          ),

          // 2. Main App Content (RTL)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 16.0),
              child: Row(
                children: [
                  // Floating Sidebar
                  ClipRRect(
                    borderRadius: BorderRadius.circular(32),
                    child: SidebarWidget(
                      selectedIndex: _selectedIndex,
                      onItemSelected: _handleNavigation,
                      onLogout: _confirmLogout,
                    ),
                  ),
                  const SizedBox(width: 24),
                  // Main Content Area
                  Expanded(
                    child: ClipRect(
                      child: Column(
                        children: [
                          _buildTopBar(),
                          const SizedBox(height: 24),
                          Expanded(
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 340),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              transitionBuilder: (child, animation) {
                                final slide =
                                    Tween<Offset>(
                                      begin: const Offset(0, 0.025),
                                      end: Offset.zero,
                                    ).animate(
                                      CurvedAnimation(
                                        parent: animation,
                                        curve: Curves.easeOutCubic,
                                      ),
                                    );
                                return FadeTransition(
                                  opacity: animation,
                                  child: SlideTransition(
                                    position: slide,
                                    child: child,
                                  ),
                                );
                              },
                              child: KeyedSubtree(
                                key: ValueKey(
                                  '${_selectedIndex}_$_refreshTick',
                                ),
                                child: _screens[_selectedIndex],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWindowButton(
    IconData icon,
    VoidCallback onPressed, {
    Color? hoverColor,
    Color? iconColorOnHover,
    String? tooltip,
  }) {
    return _WindowCaptionButton(
      icon: icon,
      onPressed: onPressed,
      hoverColor: hoverColor,
      iconColorOnHover: iconColorOnHover,
      tooltip: tooltip,
    );
  }

  String _getPageTitle(int index) {
    switch (index) {
      case 0:
        return 'لوحة التحكم';
      case 1:
        return 'الأعضاء';
      case 2:
        return 'الحضور';
      case 3:
        return 'الاشتراكات';
      case 4:
        return 'التدريب الخاص PT';
      case 5:
        return 'المدفوعات والخزينة';
      case 6:
        return 'البوفيه ونقاط البيع (POS) 🥤';
      case 7:
        return 'الحصص والتمارين الجماعية 🏋️';
      case 8:
        return 'الخزائن والدواليب 🔑';
      case 9:
        return 'التقارير';
      case 10:
        return 'مركز ذكاء الأعمال BI 🚀';
      case 11:
        return 'الأتمتة والـ CRM 🤖';
      case 12:
        return 'الفروع والصالات 🏢';
      case 13:
        return 'الإعدادات';
      case 14:
        return 'الإدارة المالية والتشغيلية 💼';
      case 15:
        return 'الورديات والخزينة 🕒';
      default:
        return 'لوحة التحكم';
    }
  }

  Future<Map<String, dynamic>> _loadBranchInfo() async {
    final scope = di.sl<BranchScopeService>();
    final branches = await scope.branches();
    final active = await scope.activeBranchId();
    return {'branches': branches, 'active': active};
  }

  Widget _buildBranchSelector() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _loadBranchInfo(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox(width: 8);
        final branches = snapshot.data!['branches'] as List<Map<String, dynamic>>;
        if (branches.isEmpty) return const SizedBox.shrink();
        final active = snapshot.data!['active'] as int?;
        final value = active ?? (branches.first['id'] as num).toInt();
        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 190),
          child: DropdownButton<int>(
            value: value,
            isExpanded: true,
            underline: const SizedBox.shrink(),
            icon: const Icon(Icons.expand_more_rounded, size: 16),
            items: branches.map((b) {
              return DropdownMenuItem<int>(
                value: (b['id'] as num).toInt(),
                child: Text(
                  (b['name'] as String?) ?? 'فرع',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
              );
            }).toList(),
            onChanged: (next) async {
              if (next == null) return;
              await di.sl<BranchScopeService>().setActiveBranch(next);
              if (mounted) setState(() => _refreshTick++);
            },
          ),
        );
      },
    );
  }

  Widget _buildTopBar() {
    final licenseService = di.sl<LicensingService>();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 4,
                  height: 22,
                  decoration: BoxDecoration(
                    gradient: AppTheme.accentGradient,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      final slide = Tween<Offset>(
                        begin: const Offset(0, 0.25),
                        end: Offset.zero,
                      ).animate(animation);
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(position: slide, child: child),
                      );
                    },
                    child: Text(
                      _getPageTitle(_selectedIndex),
                      key: ValueKey(_selectedIndex),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _buildBranchSelector(),
                const SizedBox(width: 12),
                ValueListenableBuilder<LicenseInfo>(
                  valueListenable: licenseService.licenseNotifier,
                  builder: (context, info, _) {
                    if (info.isTrialMode) {
                      return InkWell(
                        onTap: () => LicenseActivationDialog.show(context),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade50,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.amber.shade300),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.timer_outlined,
                                size: 14,
                                color: Colors.orange,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'نسخة تجريبية - ${info.daysRemaining} يوم ⏳',
                                style: const TextStyle(
                                  color: Colors.deepOrange,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    if (!info.isValid) {
                      return InkWell(
                        onTap: () => LicenseActivationDialog.show(context),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.red.shade200),
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.lock_rounded,
                                size: 14,
                                color: Colors.red,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'غير مفعل 🔒',
                                style: TextStyle(
                                  color: Colors.red,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    if (info.daysRemaining <= 15) {
                      return InkWell(
                        onTap: () => LicenseActivationDialog.show(context),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade50,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.amber.shade300),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.timer_outlined,
                                size: 14,
                                color: Colors.orange,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'متبقي ${info.daysRemaining} يوم على التجديد ⚠️',
                                style: const TextStyle(
                                  color: Colors.deepOrange,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final isPro = info.isPremium;
                    return InkWell(
                      onTap: () => LicenseActivationDialog.show(context),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isPro
                              ? Colors.amber.shade50
                              : Colors.teal.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isPro
                                ? Colors.amber.shade400
                                : Colors.teal.shade300,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isPro
                                  ? Icons.workspace_premium_rounded
                                  : Icons.verified_user_rounded,
                              size: 15,
                              color: isPro
                                  ? Colors.amber.shade900
                                  : Colors.teal.shade800,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              isPro
                                  ? 'باقة VIP الاحترافية 👑'
                                  : 'باقة قياسية 🛡️ (ترقية للـ PRO)',
                              style: TextStyle(
                                color: isPro
                                    ? Colors.amber.shade900
                                    : Colors.teal.shade900,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                // Live Shift Control Badge
                ValueListenableBuilder<Shift?>(
                  valueListenable: di.sl<ShiftService>().activeShiftNotifier,
                  builder: (context, activeShift, _) {
                    final isOpen = activeShift != null;
                    return InkWell(
                      onTap: () {
                        final isPremium = di
                            .sl<LicensingService>()
                            .current
                            .isPremium;
                        if (!isPremium) {
                          PremiumUpsellDialog.show(
                            context,
                            featureName:
                                'نظام إدارة الورديات وتقفيل الخزينة 🔒',
                            featureDescription:
                                'مراقبة صندوق الكاش، كشف العجز والزيادة بالملّي، وتسليم واستلام النقدية اليومية بين موظفي الاستقبال.',
                          );
                          return;
                        }
                        if (isOpen) {
                          showDialog(
                            context: context,
                            builder: (_) =>
                                CloseShiftDialog(activeShift: activeShift),
                          );
                        } else {
                          showDialog(
                            context: context,
                            builder: (_) => const OpenShiftDialog(),
                          );
                        }
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isOpen
                              ? Colors.green.shade50
                              : Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isOpen
                                ? Colors.green.shade300
                                : Colors.amber.shade400,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isOpen ? Icons.point_of_sale : Icons.lock_clock,
                              size: 15,
                              color: isOpen
                                  ? Colors.green.shade700
                                  : Colors.amber.shade900,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isOpen
                                  ? 'الوردية: ${activeShift.cashierName}'
                                  : 'بدء الوردية 💰',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isOpen
                                    ? Colors.green.shade800
                                    : Colors.amber.shade900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 14),
                NotificationBellWidget(onNavigate: _handleNavigation),
                const SizedBox(width: 16),
                const Flexible(child: LiveClockWidget()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WindowCaptionButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback onPressed;
  final Color? hoverColor;
  final Color? iconColorOnHover;
  final String? tooltip;

  const _WindowCaptionButton({
    required this.icon,
    required this.onPressed,
    this.hoverColor,
    this.iconColorOnHover,
    this.tooltip,
  });

  @override
  State<_WindowCaptionButton> createState() => _WindowCaptionButtonState();
}

class _WindowCaptionButtonState extends State<_WindowCaptionButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final defaultHover = Colors.black.withValues(alpha: 0.08);
    final bg = _isHovered
        ? (widget.hoverColor ?? defaultHover)
        : Colors.transparent;
    final fg = (_isHovered && widget.iconColorOnHover != null)
        ? widget.iconColorOnHover!
        : Colors.black87;

    Widget btn = MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onPressed,
        child: Container(
          width: 46,
          height: 34,
          color: bg,
          alignment: Alignment.center,
          child: Icon(widget.icon, size: 15, color: fg),
        ),
      ),
    );

    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      return Tooltip(
        message: widget.tooltip!,
        waitDuration: const Duration(milliseconds: 500),
        child: btn,
      );
    }
    return btn;
  }
}
