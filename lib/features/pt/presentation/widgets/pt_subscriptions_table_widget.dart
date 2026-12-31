import 'package:flutter/material.dart';
import '../../domain/entities/pt_subscription.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../../../core/theme/app_theme.dart';
import 'pt_sessions_history_dialog.dart';

class PtSubscriptionsTableWidget extends StatelessWidget {
  final List<PtSubscription> subscriptions;
  final Function(PtSubscription) onDeductSession;

  const PtSubscriptionsTableWidget({
    super.key,
    required this.subscriptions,
    required this.onDeductSession,
  });

  @override
  Widget build(BuildContext context) {
    if (subscriptions.isEmpty) {
      return const CustomCardWidget(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.fitness_center_rounded, size: 64, color: Colors.black12),
                SizedBox(height: 12),
                Text('لا توجد اشتراكات تدريب خاص مسجلة', style: TextStyle(color: AppTheme.textLightColor, fontSize: 16)),
              ],
            ),
          ),
        ),
      );
    }

    return CustomCardWidget(
      padding: EdgeInsets.zero,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.resolveWith((_) => Colors.grey[50]),
              columns: const [
                DataColumn(label: Text('المشترك', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('المدرب', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('الباقة', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('التقدم في الحصص', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('المتبقي', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('الحالة', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('إجراءات', style: TextStyle(fontWeight: FontWeight.bold))),
              ],
              rows: subscriptions.map((sub) => _buildRow(context, sub)).toList(),
            ),
          ),
        ],
      ),
    );
  }

  DataRow _buildRow(BuildContext context, PtSubscription sub) {
    final ratio = sub.totalSessions > 0 ? (sub.completedSessions / sub.totalSessions).clamp(0.0, 1.0) : 0.0;
    final isCompleted = sub.isCompleted;

    return DataRow(
      cells: [
        DataCell(
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(sub.memberName, style: TextStyle(fontWeight: FontWeight.bold)),
              if (sub.memberPhone != null)
                Text(sub.memberPhone!, style: const TextStyle(fontSize: 11, color: AppTheme.textLightColor)),
            ],
          ),
        ),
        DataCell(
          Row(
            children: [
              Icon(Icons.sports_rounded, size: 18, color: Colors.deepPurple.shade800),
              const SizedBox(width: 6),
              Text(sub.trainerName, style: TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        DataCell(Text(sub.displayPackageType)),
        DataCell(
          SizedBox(
            width: 140,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${sub.completedSessions} من ${sub.totalSessions}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    Text('${(ratio * 100).round()}%', style: const TextStyle(fontSize: 11, color: AppTheme.textLightColor)),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 8,
                    backgroundColor: Colors.grey.withValues(alpha: 0.15),
                    valueColor: AlwaysStoppedAnimation<Color>(isCompleted ? Colors.grey : Colors.deepPurple),
                  ),
                ),
              ],
            ),
          ),
        ),
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: isCompleted ? Colors.grey.withValues(alpha: 0.1) : Colors.deepPurple.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${sub.remainingSessions} حصة',
              style: TextStyle(
                color: isCompleted ? Colors.grey.shade700 : Colors.deepPurple.shade800,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        ),
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: isCompleted ? Colors.grey.withValues(alpha: 0.15) : Colors.green.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              isCompleted ? 'مكتمل' : 'نشط',
              style: TextStyle(
                color: isCompleted ? Colors.grey.shade700 : Colors.green.shade800,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        ),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!isCompleted)
                ElevatedButton.icon(
                  onPressed: () => onDeductSession(sub),
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: const Text('تسجيل حصة (-1)', style: TextStyle(fontSize: 12)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepPurple,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    elevation: 0,
                  ),
                ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (_) => PtSessionsHistoryDialog(subscription: sub),
                  );
                },
                icon: const Icon(Icons.history_rounded, size: 18),
                label: const Text('السجل', style: TextStyle(fontSize: 12)),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
