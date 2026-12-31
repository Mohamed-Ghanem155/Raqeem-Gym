import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_format.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/dashboard_stats.dart';
import '../bloc/dashboard_bloc.dart';
import '../bloc/dashboard_event.dart';
import '../bloc/dashboard_state.dart';
import 'mobile_dashboard_header.dart';
import 'recent_activities_widget.dart';

class _CardData {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final LinearGradient gradient;

  const _CardData({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.gradient,
  });
}

/// لوحة تحكم موبايل بكروت بانورامية قابلة للسحب أفقيًا.
class MobileDashboardWidget extends StatefulWidget {
  final Function(int)? onNavigate;

  const MobileDashboardWidget({super.key, this.onNavigate});

  @override
  State<MobileDashboardWidget> createState() => _MobileDashboardWidgetState();
}

class _MobileDashboardWidgetState extends State<MobileDashboardWidget> {
  final PageController _controller = PageController(viewportFraction: 0.84);
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currency = sl<GymProfileService>().profile.currency;

    return BlocProvider(
      create: (_) => sl<DashboardBloc>()..add(LoadDashboardStatsEvent()),
      child: RefreshIndicator(
        onRefresh: () async {
          context.read<DashboardBloc>().add(LoadDashboardStatsEvent());
          await Future.delayed(const Duration(milliseconds: 450));
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(12.w, 12.h, 12.w, 24.h),
          children: [
            const MobileDashboardHeader(),
            BlocBuilder<DashboardBloc, DashboardState>(
              builder: (context, state) {
                if (state is DashboardLoading) {
                  return SizedBox(
                    height: 170.h,
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppTheme.accentColor,
                        strokeWidth: 2.r,
                      ),
                    ),
                  );
                }
                if (state is DashboardError) {
                  return SizedBox(
                    height: 170.h,
                    child: Center(
                      child: Text(
                        state.message,
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Colors.red.shade700,
                        ),
                      ),
                    ),
                  );
                }
                if (state is! DashboardLoaded) {
                  return SizedBox(height: 170.h);
                }

                final stats = state.stats;
                return Column(
                  children: [
                    SizedBox(
                      height: 170.h,
                      child: PageView.builder(
                        controller: _controller,
                        itemCount: 4,
                        onPageChanged: (i) => setState(() => _page = i),
                        itemBuilder: (context, i) {
                          final target = switch (i) {
                            0 => 5,
                            1 => 1,
                            2 => 2,
                            _ => 3,
                          };
                          return _heroCard(
                            data: _cardFor(i, stats, currency),
                            onTap: () => widget.onNavigate?.call(target),
                          );
                        },
                      ),
                    ),
                    SizedBox(height: 10.h),
                    _dots(),
                  ],
                );
              },
            ),
            SizedBox(height: 16.h),
            SizedBox(height: 320.h, child: const RecentActivitiesWidget()),
          ],
        ),
      ),
    );
  }

  Widget _dots() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(4, (i) {
        final active = i == _page;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          margin: EdgeInsets.symmetric(horizontal: 3.w),
          width: active ? 18.w : 6.w,
          height: 6.h,
          decoration: BoxDecoration(
            color: active ? AppTheme.accentColor : Colors.grey.shade300,
            borderRadius: BorderRadius.circular(6.r),
          ),
        );
      }),
    );
  }

  Widget _heroCard({required _CardData data, required VoidCallback onTap}) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 4.w),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22.r),
        child: Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            gradient: data.gradient,
            borderRadius: BorderRadius.circular(22.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.10),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(data.icon, color: Colors.white, size: 22.r),
                  Text(
                    data.title,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 11.5.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                data.value,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 27.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 3.h),
              Text(
                data.subtitle,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.78),
                  fontSize: 11.sp,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  _CardData _cardFor(int index, DashboardStats s, String currency) {
    switch (index) {
      case 0:
        return _CardData(
          title: 'إيرادات اليوم',
          value: AppFormat.money(s.todaysRevenue, currency),
          subtitle: 'اضغط لعرض المدفوعات',
          icon: Icons.account_balance_wallet_rounded,
          gradient: AppTheme.sidebarGradient,
        );
      case 1:
        return _CardData(
          title: 'أعضاء جدد',
          value: '${s.newMembersThisMonth}',
          subtitle: 'خلال هذا الشهر',
          icon: Icons.person_add_rounded,
          gradient: const LinearGradient(
            colors: [Color(0xFF0F766E), Color(0xFF14B8A6)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
        );
      case 2:
        return _CardData(
          title: 'حضور اليوم',
          value: '${s.todaysAttendance}',
          subtitle: 'نسبة الحضور ${s.attendancePercentage.toStringAsFixed(0)}٪',
          icon: Icons.fingerprint_rounded,
          gradient: const LinearGradient(
            colors: [Color(0xFF4338CA), Color(0xFF6366F1)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
        );
      default:
        return _CardData(
          title: 'متابعة اشتراكات',
          value: '${s.subscriptionsToFollowUp}',
          subtitle: 'تحتاج تواصل اليوم',
          icon: Icons.autorenew_rounded,
          gradient: const LinearGradient(
            colors: [Color(0xFFB45309), Color(0xFFF59E0B)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
        );
    }
  }
}
