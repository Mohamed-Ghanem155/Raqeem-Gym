import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_format.dart';
import '../../../../core/utils/platform_utils.dart';
import '../../domain/entities/dashboard_stats.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';
import 'animated_gym_athlete.dart';

class StatsRowWidget extends StatelessWidget {
  final DashboardStats stats;

  const StatsRowWidget({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    final currency = sl<GymProfileService>().profile.currency;
    final isMobile = PlatformUtils.isMobile;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 700;
        final veryNarrow = constraints.maxWidth < 420;

        final mainCard = CustomCardWidget(
          padding: EdgeInsets.all(isMobile ? 12.w : 16.0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(isMobile ? 16.r : 20),
            child: Container(
              decoration: const BoxDecoration(
                gradient: AppTheme.sidebarGradient,
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: -55,
                    right: -35,
                    child: _buildGlow(
                      170,
                      Colors.white.withValues(alpha: 0.07),
                    ),
                  ),
                  Positioned(
                    bottom: -65,
                    left: -35,
                    child: _buildGlow(
                      160,
                      AppTheme.accentColor.withValues(alpha: 0.30),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      isMobile ? 14.w : 20,
                      isMobile ? 14.h : 20,
                      isMobile ? 14.w : 20,
                      isMobile ? 12.h : 16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Icon(
                              Icons.account_balance_wallet_rounded,
                              color: Colors.white,
                              size: isMobile ? 22.r : 28,
                            ),
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: isMobile ? 8.w : 12,
                                vertical: isMobile ? 4.h : 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(
                                  isMobile ? 8.r : 12,
                                ),
                              ),
                              child: Text(
                                'إيرادات اليوم',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: isMobile ? 11.sp : 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: isMobile ? 8.h : 14),
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(
                            begin: 0,
                            end: stats.todaysRevenue,
                          ),
                          duration: const Duration(milliseconds: 900),
                          curve: Curves.easeOutCubic,
                          builder: (context, value, _) => Text(
                            AppFormat.money(value, currency),
                            style: TextStyle(
                              fontSize: isMobile ? 24.sp : 32,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        SizedBox(height: isMobile ? 2.h : 2),
                        Text(
                          'إجمالي اليوم',
                          style: TextStyle(
                            fontSize: isMobile ? 11.sp : 13,
                            color: Colors.white70,
                          ),
                        ),
                        SizedBox(height: isMobile ? 2.h : 4),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: AnimatedGymAthlete(size: isMobile ? 54 : 118),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        final newMembersCard = _buildBentoCard(
          title: 'أعضاء جدد',
          value: stats.newMembersThisMonth.toString(),
          subtitle: 'هذا الشهر',
          icon: Icons.group_add_rounded,
          color: AppTheme.accentColor,
          compact: veryNarrow,
        );

        final expiringCard = _buildBentoCard(
          title: 'اشتراكات تحتاج متابعة',
          value: stats.subscriptionsToFollowUp.toString(),
          subtitle: 'منتهية أو تنتهي خلال 7 أيام',
          icon: Icons.warning_rounded,
          color: Colors.amber.shade600,
          compact: veryNarrow,
        );

        final attendanceCard = _buildBentoCard(
          title: 'حضور اليوم',
          value: stats.todaysAttendance.toString(),
          subtitle: '${stats.attendancePercentage}% من إجمالي النشطين',
          icon: Icons.fingerprint_rounded,
          color: AppTheme.secondaryColor,
          compact: veryNarrow,
        );

        if (compact) {
          // موبايل: البطاقة الرئيسية أعلى، ثم بطاقتان، ثم بطاقة الحضور
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              mainCard,
              const SizedBox(height: 12),
              if (veryNarrow)
                Column(
                  children: [
                    newMembersCard,
                    const SizedBox(height: 12),
                    expiringCard,
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(child: newMembersCard),
                    const SizedBox(width: 12),
                    Expanded(child: expiringCard),
                  ],
                ),
              const SizedBox(height: 12),
              attendanceCard,
            ],
          );
        }

        return Row(
          children: [
            // Bento Main Card (Revenue)
            Expanded(flex: 2, child: mainCard),
            const SizedBox(width: 16),
            // Secondary Stats
            Expanded(
              flex: 3,
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: newMembersCard),
                      const SizedBox(width: 16),
                      Expanded(child: expiringCard),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(children: [Expanded(child: attendanceCard)]),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildGlow(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }

  Widget _buildBentoCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
    bool compact = false,
  }) {
    final isMobile = PlatformUtils.isMobile;

    return CustomCardWidget(
      padding: EdgeInsets.all(isMobile ? 12.w : (compact ? 12.0 : 16.0)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: EdgeInsets.all(isMobile ? 8.r : (compact ? 8 : 12)),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(isMobile ? 10.r : 12),
            ),
            child: Icon(
              icon,
              color: color,
              size: isMobile ? 18.r : (compact ? 20 : 24),
            ),
          ),
          SizedBox(width: isMobile ? 8.w : (compact ? 10 : 16)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: isMobile ? 18.sp : 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isMobile ? 11.5.sp : 13,
                    color: AppTheme.textColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: isMobile ? 1.h : 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isMobile ? 9.5.sp : 11,
                    color: AppTheme.textLightColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
