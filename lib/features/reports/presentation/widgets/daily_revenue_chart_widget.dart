import 'dart:math';
import 'package:flutter/material.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';
import '../../../../core/utils/app_format.dart';

class DailyRevenueChartWidget extends StatelessWidget {
  final List<Map<String, dynamic>> dailyFinancials;

  const DailyRevenueChartWidget({super.key, required this.dailyFinancials});

  @override
  Widget build(BuildContext context) {
    if (dailyFinancials.isEmpty) {
      return const CustomCardWidget(
        child: Padding(
          padding: EdgeInsets.all(24.0),
          child: Center(
            child: Text(
              'لا توجد حركات مالية مسجلة في هذه الفترة',
              style: TextStyle(color: AppTheme.textLightColor),
            ),
          ),
        ),
      );
    }

    double maxVal = 0.0;
    String highestIncomeDate = '';
    double highestIncomeVal = 0.0;

    for (final item in dailyFinancials) {
      final inc = item['income'] as double;
      final exp = item['expense'] as double;
      if (inc > highestIncomeVal) {
        highestIncomeVal = inc;
        highestIncomeDate = item['date'] as String;
      }
      maxVal = max(maxVal, max(inc, exp));
    }
    if (maxVal == 0) maxVal = 100;

    return CustomCardWidget(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header — على الموبايل العنوان والدليل في سطرين منفصلين
          LayoutBuilder(
            builder: (context, box) {
              final title = Row(
                children: [
                  const Icon(Icons.bar_chart_rounded, color: AppTheme.accentColor, size: 24),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'مخطط الإيرادات والمصروفات اليومية',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              );
              final legend = Wrap(
                spacing: 16,
                children: [
                  _buildLegendItem('إيرادات', Colors.green),
                  _buildLegendItem('مصروفات', Colors.red),
                ],
              );
              if (box.maxWidth < 600) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [title, const SizedBox(height: 8), legend],
                );
              }
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [Flexible(child: title), legend],
              );
            },
          ),
          const SizedBox(height: 12),

          // Subtitle highlight
          if (highestIncomeVal > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.green.withValues(alpha: 0.2)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.trending_up_rounded, color: Colors.green, size: 18),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'أعلى إيراد يومي: ${AppFormat.money(highestIncomeVal, sl<GymProfileService>().profile.currency)} (بتاريخ $highestIncomeDate)',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 20),

          // Bar Chart Canvas
          SizedBox(
            height: 200,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: dailyFinancials.map((item) {
                  final date = item['date'] as String;
                  final inc = item['income'] as double;
                  final exp = item['expense'] as double;
                  final dayShort = date.length >= 5 ? date.substring(5) : date;

                  final incHeight = (inc / maxVal) * 140;
                  final expHeight = (exp / maxVal) * 140;

                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        // Value label on top
                        if (inc > 0)
                          Text(
                            AppFormat.amount(inc),
                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.green),
                          ),
                        const SizedBox(height: 4),

                        // Bars
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            // Income bar
                            Tooltip(
                              message: 'إيراد: ${AppFormat.money(inc, sl<GymProfileService>().profile.currency)} ($date)',
                              child: Container(
                                width: 14,
                                height: max(incHeight, 4),
                                decoration: BoxDecoration(
                                  color: inc > 0 ? Colors.green : Colors.grey[200],
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 3),
                            // Expense bar
                            Tooltip(
                              message: 'مصروف: ${AppFormat.money(exp, sl<GymProfileService>().profile.currency)} ($date)',
                              child: Container(
                                width: 14,
                                height: max(expHeight, 4),
                                decoration: BoxDecoration(
                                  color: exp > 0 ? Colors.red : Colors.grey[200],
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        // Date label below
                        Text(
                          dayShort,
                          style: const TextStyle(fontSize: 11, color: AppTheme.textLightColor),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
      ],
    );
  }
}
