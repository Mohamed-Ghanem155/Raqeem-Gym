import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/services/licensing_service.dart';
import '../../../../core/services/shift_service.dart';
import '../../../../injection_container.dart';
import '../../../shifts/domain/entities/shift.dart';
import '../../../shifts/presentation/widgets/open_shift_dialog.dart';
import '../../../shifts/presentation/widgets/close_shift_dialog.dart';

class MobileDrawerWidget extends StatelessWidget {
  final int selectedIndex;
  final Function(int) onItemSelected;
  final VoidCallback onLogout;

  const MobileDrawerWidget({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final authService = sl<AuthService>();
    final user = authService.currentUser;
    final isAdmin = user?.isAdmin ?? false;
    final displayName = user?.displayName ?? 'المستخدم';
    final roleText = user?.roleText ?? 'موظف';
    final profile = sl<GymProfileService>().profile;
    final shiftService = sl<ShiftService>();
    final licensingService = sl<LicensingService>();

    return Drawer(
      backgroundColor: const Color(0xFF0F172A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(left: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            // ─── Header ──────────────────────────────────────────────
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(16.w, 42.h, 16.w, 16.h),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [
                    Color(0xFF0F172A),
                    Color(0xFF1E293B),
                    Color(0xFF1E3A8A),
                  ],
                ),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44.r,
                        height: 44.r,
                        padding: EdgeInsets.all(6.r),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Image.asset(
                          'assets/images/logo_icon.png',
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.fitness_center_rounded,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile.gymName,
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16.sp,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            SizedBox(height: 2.h),
                            Text(
                              profile.slogan.isNotEmpty
                                  ? profile.slogan
                                  : 'نظام إدارة الجيم الذكي',
                              style: TextStyle(
                                color: Colors.white60,
                                fontSize: 11.sp,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 14.h),

                  // User Info Card
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 14.r,
                          backgroundColor: AppTheme.accentColor,
                          child: Text(
                            displayName.isNotEmpty ? displayName[0] : 'U',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayName,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                roleText,
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 10.sp,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: 10.h),

                  // Shift Quick Banner
                  ValueListenableBuilder<Shift?>(
                    valueListenable: shiftService.activeShiftNotifier,
                    builder: (context, shift, _) {
                      final isOpen = shift != null;
                      return InkWell(
                        onTap: () {
                          Navigator.pop(context);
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
                        borderRadius: BorderRadius.circular(10.r),
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                          decoration: BoxDecoration(
                            color: isOpen
                                ? Colors.green.withValues(alpha: 0.15)
                                : Colors.amber.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10.r),
                            border: Border.all(
                              color: isOpen
                                  ? Colors.green.withValues(alpha: 0.3)
                                  : Colors.amber.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                isOpen
                                    ? Icons.point_of_sale_rounded
                                    : Icons.lock_clock_rounded,
                                size: 15.r,
                                color: isOpen ? Colors.greenAccent : Colors.amberAccent,
                              ),
                              SizedBox(width: 6.w),
                              Expanded(
                                child: Text(
                                  isOpen
                                      ? 'الوردية مفتوحة: #${shift.id} (${shift.cashierName})'
                                      : 'الوردية مغلقة • انقر للفتح',
                                  style: TextStyle(
                                    color: isOpen ? Colors.greenAccent : Colors.amberAccent,
                                    fontSize: 10.5.sp,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Icon(
                                Icons.chevron_left_rounded,
                                size: 16.r,
                                color: Colors.white54,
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

            // ─── Menu Items ──────────────────────────────────────────
            Expanded(
              child: ValueListenableBuilder<LicenseInfo>(
                valueListenable: licensingService.licenseNotifier,
                builder: (context, licenseInfo, _) {
                  final isPro = licenseInfo.isPremium;

                  return ListView(
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
                    children: [
                      _buildHeaderLabel('العمليات الأساسية'),
                      _buildDrawerItem(0, Icons.dashboard_rounded, 'لوحة التحكم'),
                      _buildDrawerItem(1, Icons.people_alt_rounded, 'الأعضاء والاشتراكات'),
                      _buildDrawerItem(2, Icons.how_to_reg_rounded, 'سجل الحضور الذكي'),
                      _buildDrawerItem(3, Icons.card_membership_rounded, 'باقات الاشتراكات'),
                      _buildDrawerItem(5, Icons.account_balance_wallet_rounded, 'المدفوعات والخزينة'),

                      SizedBox(height: 8.h),
                      _buildHeaderLabel('الخدمات الإضافية VIP 👑'),
                      _buildDrawerItem(
                        4,
                        Icons.fitness_center_rounded,
                        'التدريب الخاص PT',
                        isPro: isPro,
                      ),
                      _buildDrawerItem(
                        6,
                        Icons.point_of_sale_rounded,
                        'البوفيه ونقاط البيع POS',
                        isPro: isPro,
                      ),
                      _buildDrawerItem(
                        7,
                        Icons.group_work_rounded,
                        'الحصص والتمارين الجماعية',
                        isPro: isPro,
                      ),
                      _buildDrawerItem(
                        8,
                        Icons.vpn_key_rounded,
                        'الخزائن والدواليب 🔑',
                        isPro: isPro,
                      ),

                      if (isAdmin) ...[
                        SizedBox(height: 8.h),
                        _buildHeaderLabel('الإدارة والذكاء الاصطناعي'),
                        _buildDrawerItem(9, Icons.analytics_rounded, 'التقارير المالية والتشغيلية'),
                        _buildDrawerItem(
                          10,
                          Icons.auto_graph_rounded,
                          'مركز ذكاء الأعمال BI 🚀',
                          isPro: isPro,
                        ),
                        _buildDrawerItem(
                          11,
                          Icons.smart_toy_rounded,
                          'الأتمتة ورسائل واتساب CRM 🤖',
                          isPro: isPro,
                        ),
                        _buildDrawerItem(12, Icons.apartment_rounded, 'الفروع والصالات 🏢'),
                        _buildDrawerItem(15, Icons.schedule_rounded, 'الورديات والخزينة 🕒'),
                        _buildDrawerItem(14, Icons.account_balance_wallet_rounded, 'الإدارة المالية والتشغيلية 💼'),
                        _buildDrawerItem(13, Icons.settings_rounded, 'إعدادات النظام والمستخدمين'),
                      ],
                    ],
                  );
                },
              ),
            ),

            // ─── Footer Logout ──────────────────────────────────────
            Container(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                border: Border(
                  top: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onLogout,
                      icon: const Icon(Icons.logout_rounded, color: Colors.redAccent, size: 18),
                      label: Text(
                        'تسجيل خروج',
                        style: TextStyle(
                          color: Colors.redAccent,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.redAccent, width: 1),
                        padding: EdgeInsets.symmetric(vertical: 8.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderLabel(String text) {
    return Padding(
      padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 4.h),
      child: Text(
        text,
        style: TextStyle(
          color: Colors.white54,
          fontSize: 10.5.sp,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Widget _buildDrawerItem(
    int index,
    IconData icon,
    String title, {
    bool isPro = true,
  }) {
    final isSelected = selectedIndex == index;
    return Container(
      margin: EdgeInsets.symmetric(vertical: 2.h),
      child: Material(
        color: isSelected ? AppTheme.accentColor : Colors.transparent,
        borderRadius: BorderRadius.circular(12.r),
        child: InkWell(
          onTap: () => onItemSelected(index),
          borderRadius: BorderRadius.circular(12.r),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 9.h),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 19.r,
                  color: isSelected ? Colors.white : Colors.white70,
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.85),
                      fontSize: 12.5.sp,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (!isPro && [4, 6, 7, 8, 10, 11].contains(index)) ...[
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6.r),
                      border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      'PRO',
                      style: TextStyle(
                        color: Colors.amberAccent,
                        fontSize: 8.5.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
