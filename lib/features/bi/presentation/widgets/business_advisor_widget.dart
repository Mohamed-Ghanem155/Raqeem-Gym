import 'package:flutter/material.dart';
import '../../domain/entities/business_insight.dart';
import 'smart_campaigns_dialog.dart';

class BusinessAdvisorWidget extends StatelessWidget {
  final List<BusinessInsight> insights;
  final Function(int)? onNavigate;

  const BusinessAdvisorWidget({
    super.key,
    required this.insights,
    this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    if (insights.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.indigo.shade100),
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
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.psychology_rounded, color: Colors.orange, size: 24),
              ),
              const SizedBox(width: 12),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'مستشار البيزنس الذكي التلقائي (Smart Business Advisor) 🧠',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'توصيات وفرص نمو تم استنتاجها تلقائياً من خوارزمية تحليل سلوك المشتركين وأرقام الجيم',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Column(
            children: insights.map((insight) => _buildInsightCard(context, insight)).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildInsightCard(BuildContext context, BusinessInsight insight) {
    Color borderColor;
    Color bgColor;
    Color iconColor;
    IconData iconData;

    switch (insight.type) {
      case 'warning':
        borderColor = Colors.red.shade200;
        bgColor = Colors.red.shade50;
        iconColor = Colors.red.shade700;
        iconData = Icons.warning_amber_rounded;
        break;
      case 'strategic':
        borderColor = Colors.purple.shade200;
        bgColor = Colors.purple.shade50;
        iconColor = Colors.purple.shade700;
        iconData = Icons.track_changes_rounded;
        break;
      case 'opportunity':
        borderColor = Colors.amber.shade300;
        bgColor = Colors.amber.shade50;
        iconColor = Colors.amber.shade900;
        iconData = Icons.lightbulb_rounded;
        break;
      case 'success':
      default:
        borderColor = Colors.green.shade200;
        bgColor = Colors.green.shade50;
        iconColor = Colors.green.shade700;
        iconData = Icons.verified_rounded;
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(iconData, color: iconColor, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        insight.title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: iconColor,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: borderColor),
                      ),
                      child: Text(
                        insight.impact,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: iconColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  insight.description,
                  style: const TextStyle(fontSize: 12, color: Colors.black87, height: 1.4),
                ),
                if (insight.actionLabel != null) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: iconColor,
                        side: BorderSide(color: iconColor),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () {
                        if (insight.targetNavigationIndex != null) {
                          onNavigate?.call(insight.targetNavigationIndex!);
                        } else {
                          SmartCampaignsDialog.show(context);
                        }
                      },
                      child: Text(
                        insight.actionLabel!,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
