import 'package:flutter/material.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../../../core/theme/app_theme.dart';

class SubscriptionDistributionWidget extends StatelessWidget {
  final Map<String, int> subscriptionDistribution;

  const SubscriptionDistributionWidget({
    super.key,
    required this.subscriptionDistribution,
  });

  @override
  Widget build(BuildContext context) {
    int total = 0;
    subscriptionDistribution.forEach((_, count) => total += count);

    final colors = [
      AppTheme.accentColor,
      AppTheme.secondaryColor,
      Colors.deepPurple,
      Colors.amber.shade700,
      Colors.teal,
      Colors.indigo,
    ];

    return CustomCardWidget(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final title = Row(
                children: [
                  const Icon(Icons.pie_chart_outline_rounded, color: AppTheme.accentColor, size: 22),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'توزيع أنواع وباقات الاشتراكات',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ),
                ],
              );
              final totalText = Text(
                'إجمالي الأعضاء: $total',
                style: const TextStyle(fontSize: 12, color: AppTheme.textLightColor, fontWeight: FontWeight.bold),
              );
              if (box.maxWidth < 600) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [title, const SizedBox(height: 6), totalText],
                );
              }
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [Flexible(child: title), totalText],
              );
            },
          ),
          const SizedBox(height: 16),
          if (total == 0)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: Text('لا توجد اشتراكات مسجلة', style: TextStyle(color: Colors.grey))),
            )
          else ...[
            // Stacked Multi-color Bar
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 14,
                child: Row(
                  children: subscriptionDistribution.entries.map((entry) {
                    final index = subscriptionDistribution.keys.toList().indexOf(entry.key);
                    final color = colors[index % colors.length];
                    final flex = entry.value;
                    if (flex <= 0) return const SizedBox();
                    return Expanded(
                      flex: flex,
                      child: Tooltip(
                        message: '${entry.key}: ${entry.value} عضو',
                        child: Container(color: color),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Chips / Badges Grid
            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: subscriptionDistribution.entries.map((entry) {
                final index = subscriptionDistribution.keys.toList().indexOf(entry.key);
                final color = colors[index % colors.length];
                final percentage = total > 0 ? ((entry.value / total) * 100).round() : 0;

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: color.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        entry.key,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${entry.value} عضو ($percentage%)',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: color),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}
