import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../injection_container.dart';
import '../../../../core/utils/platform_utils.dart';
import '../bloc/dashboard_bloc.dart';
import '../bloc/dashboard_event.dart';
import '../bloc/dashboard_state.dart';
import '../widgets/follow_up_widget.dart';
import '../widgets/quick_actions_widget.dart';
import '../widgets/recent_activities_widget.dart';
import '../widgets/stats_row_widget.dart';
import '../widgets/day_pass_dialog.dart';
import '../widgets/morning_brief_dialog.dart';
import '../widgets/mobile_dashboard_header.dart';
import '../../../bi/presentation/widgets/smart_campaigns_dialog.dart';
import '../../../../core/services/dialog_bus.dart';
import '../../../../core/services/licensing_service.dart';
import '../../../../core/services/morning_brief_gate.dart';
import '../../../../core/widgets/animated_entrance.dart';
import '../../../license/presentation/widgets/premium_upsell_dialog.dart';

class DashboardPage extends StatefulWidget {
  final Function(int)? onNavigate;

  const DashboardPage({super.key, this.onNavigate});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // مرة واحدة في اليوم التقويمي فقط، بحالة محفوظة تنجو من إعادة
      // تشغيل التطبيق أي عدد من المرات في نفس اليوم.
      if (MorningBriefDialog.hasShownToday) return;
      final due = await MorningBriefGate.claimShowForToday();
      if (due && mounted) {
        MorningBriefDialog.hasShownToday = true;
        MorningBriefDialog.show(context, onNavigate: widget.onNavigate);
      } else {
        MorningBriefDialog.hasShownToday = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = PlatformUtils.isMobile;

    return BlocProvider(
      create: (_) => sl<DashboardBloc>()..add(LoadDashboardStatsEvent()),
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: () async {
            context.read<DashboardBloc>().add(LoadDashboardStatsEvent());
            await Future.delayed(const Duration(milliseconds: 500));
          },
          child: ListView(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 12.w : 16.0,
              vertical: isMobile ? 12.h : 16.0,
            ),
            children: [
              if (isMobile) const MobileDashboardHeader(),
              AnimatedEntrance(
                duration: const Duration(milliseconds: 420),
                offset: const Offset(0, 16),
                beginScale: 0.99,
                child: BlocBuilder<DashboardBloc, DashboardState>(
                  builder: (context, state) {
                    if (state is DashboardLoading) {
                      return const Center(child: CircularProgressIndicator());
                    } else if (state is DashboardLoaded) {
                      return StatsRowWidget(stats: state.stats);
                    } else if (state is DashboardError) {
                      return Center(child: Text(state.message));
                    }
                    return const SizedBox();
                  },
                ),
              ),
              const SizedBox(height: 16),
              AnimatedEntrance(
                delay: const Duration(milliseconds: 90),
                duration: const Duration(milliseconds: 460),
                offset: const Offset(0, 18),
                beginScale: 0.99,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // موبايل: نكدّس الأقسام عمودياً حتى لا تنضغط البطاقات
                    final compact = constraints.maxWidth < 760;

                    final quickActions = Builder(
                      builder: (context) => QuickActionsWidget(
                        onNewMember: () async {
                          // انتقل للأعضاء ثم اطلب فتح ديالوج الإضافة فعلًا.
                          final result = widget.onNavigate?.call(1);
                          if (result is Future) {
                            final opened = await result;
                            if (opened == false) return;
                          }
                          DialogBus().requestAddMember();
                        },
                        onRegisterAttendance: () => widget.onNavigate?.call(2),
                        onMorningBrief: () {
                          MorningBriefDialog.show(
                            context,
                            onNavigate: widget.onNavigate,
                          );
                        },
                        onCampaigns: () {
                          final isPremium =
                              sl<LicensingService>().current.isPremium;
                          if (!isPremium) {
                            PremiumUpsellDialog.show(context, featureIndex: 11);
                            return;
                          }
                          SmartCampaignsDialog.show(context);
                        },
                        onDayPass: () {
                          showDialog(
                            context: context,
                            builder: (_) => DayPassDialog(
                              onPassIssued: () {
                                context.read<DashboardBloc>().add(
                                  LoadDashboardStatsEvent(),
                                );
                              },
                            ),
                          );
                        },
                        onPaySubscription: () => widget.onNavigate?.call(5),
                      ),
                    );

                    final recentActivities = const AnimatedEntrance(
                      delay: Duration(milliseconds: 160),
                      duration: Duration(milliseconds: 460),
                      offset: Offset(0, 18),
                      beginScale: 0.99,
                      child: SizedBox(
                        height: 320,
                        child: RecentActivitiesWidget(),
                      ),
                    );

                    final followUp = AnimatedEntrance(
                      delay: const Duration(milliseconds: 230),
                      duration: const Duration(milliseconds: 480),
                      offset: const Offset(0, 20),
                      beginScale: 0.99,
                      child: SizedBox(
                        height: compact ? 420 : 520,
                        child: const FollowUpWidget(),
                      ),
                    );

                    if (compact) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          quickActions,
                          const SizedBox(height: 16),
                          recentActivities,
                          const SizedBox(height: 16),
                          followUp,
                        ],
                      );
                    }

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 2,
                          child: Column(
                            children: [
                              quickActions,
                              const SizedBox(height: 16),
                              recentActivities,
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(flex: 1, child: followUp),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
