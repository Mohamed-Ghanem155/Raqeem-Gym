import 'package:flutter/material.dart';
import '../../domain/entities/bi_metrics.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';

class ExecutiveMetricsWidget extends StatelessWidget {
  final BiMetrics metrics;

  const ExecutiveMetricsWidget({super.key, required this.metrics});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 920;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 4 Main Unit Economics Cards (2x2 grid if narrow, 1 row if wide)
            if (isNarrow) ...[
              Row(
                children: [
                  Expanded(
                    child: _buildKpiCard(
                      title: 'الإيراد التكراري (MRR)',
                      value: '${metrics.mrr.toStringAsFixed(0)} ${sl<GymProfileService>().profile.currency}',
                      subtitle: metrics.mrrGrowthRate >= 0
                          ? '+${metrics.mrrGrowthRate.toStringAsFixed(1)}% نمو شهري'
                          : '${metrics.mrrGrowthRate.toStringAsFixed(1)}% نمو شهري',
                      isPositiveTrend: metrics.mrrGrowthRate >= 0,
                      icon: Icons.trending_up_rounded,
                      accentColor: Colors.blue.shade700,
                      bgColor: Colors.blue.shade50,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildKpiCard(
                      title: 'متوسط إيراد العضو (ARPU)',
                      value: '${metrics.arpu.toStringAsFixed(0)} ${sl<GymProfileService>().profile.currency}',
                      subtitle: '${metrics.activePayingMembers} عضو نشط يدفع اشتراكاً',
                      isPositiveTrend: true,
                      icon: Icons.person_pin_circle_rounded,
                      accentColor: Colors.teal.shade700,
                      bgColor: Colors.teal.shade50,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildKpiCard(
                      title: 'القيمة الدائمة (LTV)',
                      value: '${metrics.ltv.toStringAsFixed(0)} ${sl<GymProfileService>().profile.currency}',
                      subtitle: 'متوسط العائد الإجمالي للعضو',
                      isPositiveTrend: true,
                      icon: Icons.monetization_on_rounded,
                      accentColor: Colors.purple.shade700,
                      bgColor: Colors.purple.shade50,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildRetentionKpiCard(
                      retentionRate: metrics.retentionRate,
                      churnRate: metrics.churnRate,
                    ),
                  ),
                ],
              ),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    child: _buildKpiCard(
                      title: 'الإيراد التكراري (MRR)',
                      value: '${metrics.mrr.toStringAsFixed(0)} ${sl<GymProfileService>().profile.currency}',
                      subtitle: metrics.mrrGrowthRate >= 0
                          ? '+${metrics.mrrGrowthRate.toStringAsFixed(1)}% نمو شهري'
                          : '${metrics.mrrGrowthRate.toStringAsFixed(1)}% نمو شهري',
                      isPositiveTrend: metrics.mrrGrowthRate >= 0,
                      icon: Icons.trending_up_rounded,
                      accentColor: Colors.blue.shade700,
                      bgColor: Colors.blue.shade50,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildKpiCard(
                      title: 'متوسط إيراد العضو (ARPU)',
                      value: '${metrics.arpu.toStringAsFixed(0)} ${sl<GymProfileService>().profile.currency}',
                      subtitle: '${metrics.activePayingMembers} عضو نشط',
                      isPositiveTrend: true,
                      icon: Icons.person_pin_circle_rounded,
                      accentColor: Colors.teal.shade700,
                      bgColor: Colors.teal.shade50,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildKpiCard(
                      title: 'القيمة الدائمة (LTV)',
                      value: '${metrics.ltv.toStringAsFixed(0)} ${sl<GymProfileService>().profile.currency}',
                      subtitle: 'متوسط العائد للعضو',
                      isPositiveTrend: true,
                      icon: Icons.monetization_on_rounded,
                      accentColor: Colors.purple.shade700,
                      bgColor: Colors.purple.shade50,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildRetentionKpiCard(
                      retentionRate: metrics.retentionRate,
                      churnRate: metrics.churnRate,
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 14),

            // 2 Secondary Advanced Predictors Cards
            if (constraints.maxWidth < 750) ...[
              _buildForecastCard(metrics),
              const SizedBox(height: 12),
              _buildDayPassFunnelCard(metrics),
            ] else ...[
              Row(
                children: [
                  Expanded(child: _buildForecastCard(metrics)),
                  const SizedBox(width: 14),
                  Expanded(child: _buildDayPassFunnelCard(metrics)),
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildKpiCard({
    required String title,
    required String value,
    required String subtitle,
    required bool isPositiveTrend,
    required IconData icon,
    required Color accentColor,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accentColor.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: accentColor, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: accentColor,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: isPositiveTrend ? Colors.green.shade700 : Colors.red.shade700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildRetentionKpiCard({
    required double retentionRate,
    required double churnRate,
  }) {
    final isHealthy = churnRate <= 15.0;
    final color = isHealthy ? Colors.green.shade700 : Colors.deepOrange.shade800;
    final bgColor = isHealthy ? Colors.green.shade50 : Colors.deepOrange.shade50;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'معدل الاحتفاظ (Retention)',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(8)),
                child: Icon(Icons.pie_chart_outline_rounded, color: color, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                '${retentionRate.toStringAsFixed(1)}%',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(4)),
                  child: Text(
                    'تسرب: ${churnRate.toStringAsFixed(1)}%',
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: color),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (retentionRate / 100.0).clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: Colors.red.shade100,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildForecastCard(BiMetrics metrics) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.indigo.shade100),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.indigo.shade50,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.auto_graph_rounded, color: Colors.indigo.shade700, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'توقع الإيرادات للشهر القادم (AI Forecast) 🔮',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.indigo),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '~ ${metrics.revenueForecastNextMonth.toStringAsFixed(0)} ${sl<GymProfileService>().profile.currency} متوقعة',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  'محسوبة بناءً على نسبة التجديد (${metrics.retentionRate.toStringAsFixed(1)}%) والتدفقات المستمرة',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayPassFunnelCard(BiMetrics metrics) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.amber.shade200),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.filter_alt_rounded, color: Colors.amber.shade900, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'قمع تحويل زوار اليومي لاشتراكات (Day Pass Funnel)',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.deepOrange),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${metrics.dayPassConversionRate.toStringAsFixed(1)}% نسبة التحويل (${metrics.convertedDayPassCount} من ${metrics.totalDayPassVisitors} زائر)',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.black87),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  'الباقة الأكثر جذباً: ${metrics.topPerformingPackage}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
