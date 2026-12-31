import 'package:flutter/material.dart';
import '../../../../core/utils/app_format.dart';
import '../../domain/entities/subscription.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';

class SubscriptionsTableWidget extends StatelessWidget {
  final List<Subscription> subscriptions;
  final Function(Subscription) onRenew;
  final Function(Subscription)? onFreeze;
  final Function(Subscription)? onUnfreeze;

  const SubscriptionsTableWidget({
    super.key,
    required this.subscriptions,
    required this.onRenew,
    this.onFreeze,
    this.onUnfreeze,
  });

  @override
  Widget build(BuildContext context) {
    if (subscriptions.isEmpty) {
      return const Center(child: Text('لا توجد اشتراكات مسجلة'));
    }

    return CustomCardWidget(
      padding: EdgeInsets.zero,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.resolveWith(
                (states) => Colors.grey[50],
              ),
              columns: const [
                DataColumn(
                  label: Text(
                    'الكود',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'اسم العضو',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'النوع',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'السعر',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'تاريخ الانتهاء',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'الأيام المتبقية',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'الحالة',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'إجراءات',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
              rows: subscriptions.map((sub) => _buildDataRow(sub)).toList(),
            ),
          ),
        ],
      ),
    );
  }

  DataRow _buildDataRow(Subscription sub) {
    final bool isFrozen = sub.status == 'مجمد';
    final bool isExpired =
        !isFrozen && (sub.status == 'منتهي' || sub.remainingDays < 0);

    // Remaining days badge styling
    Color badgeColor;
    Color badgeTextColor;
    String badgeText;
    if (isFrozen) {
      badgeColor = Colors.cyan.shade700;
      badgeTextColor = Colors.cyan.shade900;
      badgeText = 'مجمد مؤقتاً';
    } else if (sub.remainingDays < 0) {
      badgeColor = Colors.red;
      badgeTextColor = Colors.red.shade700;
      badgeText = 'منتهي منذ ${-sub.remainingDays} يوم';
    } else if (sub.remainingDays == 0) {
      badgeColor = Colors.orange;
      badgeTextColor = Colors.orange.shade900;
      badgeText = 'ينتهي اليوم';
    } else if (sub.remainingDays <= 5) {
      badgeColor = Colors.amber.shade800;
      badgeTextColor = Colors.amber.shade900;
      badgeText = 'متبقي ${sub.remainingDays} أيام';
    } else {
      badgeColor = Colors.green;
      badgeTextColor = Colors.green.shade800;
      badgeText = 'متبقي ${sub.remainingDays} يوم';
    }

    // Status label and color
    Color statusBgColor;
    Color statusTextColor;
    String statusLabel;
    if (isFrozen) {
      statusBgColor = Colors.cyan.withValues(alpha: 0.15);
      statusTextColor = Colors.cyan.shade900;
      statusLabel = 'مجمد ❄️';
    } else if (isExpired) {
      statusBgColor = Colors.red.withValues(alpha: 0.1);
      statusTextColor = Colors.red.shade700;
      statusLabel = 'منتهي';
    } else {
      statusBgColor = Colors.green.withValues(alpha: 0.1);
      statusTextColor = Colors.green.shade800;
      statusLabel = 'نشط';
    }

    return DataRow(
      cells: [
        DataCell(
          Text(
            sub.memberCode ?? sub.memberId.toString(),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppTheme.textLightColor,
            ),
          ),
        ),
        DataCell(
          Text(
            sub.memberName,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        DataCell(Text(sub.type)),
        DataCell(
          Text(
            AppFormat.money(
              sub.price,
              sl<GymProfileService>().profile.currency,
            ),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        DataCell(Text(sub.endDate)),
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
            ),
            child: Text(
              badgeText,
              style: TextStyle(
                color: badgeTextColor,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        ),
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: statusBgColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              statusLabel,
              style: TextStyle(
                color: statusTextColor,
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
              if (isFrozen)
                ElevatedButton.icon(
                  onPressed: () => onUnfreeze?.call(sub),
                  icon: Icon(Icons.wb_sunny_outlined, size: 18),
                  label: const Text(
                    'فك التجميد',
                    style: TextStyle(fontSize: 12),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.cyan.shade900,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    elevation: 0,
                  ),
                )
              else
                OutlinedButton.icon(
                  onPressed: () => onFreeze?.call(sub),
                  icon: Icon(
                    Icons.ac_unit,
                    size: 18,
                    color: Colors.cyan.shade800,
                  ),
                  label: Text(
                    'تجميد',
                    style: TextStyle(fontSize: 12, color: Colors.cyan.shade800),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.cyan.shade300),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                  ),
                ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () => onRenew(sub),
                icon: Icon(Icons.autorenew, size: 18),
                label: const Text('تجديد', style: TextStyle(fontSize: 12)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  elevation: 0,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
