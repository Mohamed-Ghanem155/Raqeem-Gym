import 'package:flutter/material.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/report_summary.dart';

class ReportsSummaryWidget extends StatelessWidget {
  final ReportSummary summary;

  const ReportsSummaryWidget({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    final currency = sl<GymProfileService>().profile.currency;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 850;

        final incomeCard = _buildStatCard(
          title: 'إجمالي الإيرادات',
          value: '${summary.totalIncome.toStringAsFixed(2)} $currency',
          subtitle: 'كافة الاشتراكات والمبيعات',
          icon: Icons.trending_up_rounded,
          color: Colors.green,
        );

        final expenseCard = _buildStatCard(
          title: 'إجمالي المصروفات',
          value: '${summary.totalExpenses.toStringAsFixed(2)} $currency',
          subtitle: 'المصاريف التشغيلية والرواتب',
          icon: Icons.trending_down_rounded,
          color: Colors.red,
        );

        final profitCard = _buildStatCard(
          title: 'صافي الربح',
          value: '${summary.netProfit.toStringAsFixed(2)} $currency',
          subtitle: 'صافي الدخل بعد خصم المصروفات',
          icon: Icons.account_balance_wallet_rounded,
          color: Colors.blue,
        );

        final activeMembersCard = _buildStatCard(
          title: 'الأعضاء النشطين',
          value: summary.totalActiveMembers.toString(),
          subtitle: 'أعضاء لديهم اشتراك ساري',
          icon: Icons.people_alt_rounded,
          color: Colors.purple,
        );

        final expiredMembersCard = _buildStatCard(
          title: 'الاشتراكات المنتهية',
          value: summary.totalExpiredMembers.toString(),
          subtitle: 'تحتاج للمتابعة والتجديد',
          icon: Icons.person_off_rounded,
          color: Colors.orange,
        );

        if (isNarrow) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: incomeCard),
                  const SizedBox(width: 14),
                  Expanded(child: expenseCard),
                ],
              ),
              const SizedBox(height: 14),
              profitCard,
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: activeMembersCard),
                  const SizedBox(width: 14),
                  Expanded(child: expiredMembersCard),
                ],
              ),
            ],
          );
        }

        return Column(
          children: [
            Row(
              children: [
                Expanded(child: incomeCard),
                const SizedBox(width: 14),
                Expanded(child: expenseCard),
                const SizedBox(width: 14),
                Expanded(child: profitCard),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: activeMembersCard),
                const SizedBox(width: 14),
                Expanded(child: expiredMembersCard),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    String? subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: color == Colors.red
                  ? Colors.red.shade700
                  : (color == Colors.green ? Colors.green.shade800 : Colors.black87),
              letterSpacing: -0.3,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade500,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}
