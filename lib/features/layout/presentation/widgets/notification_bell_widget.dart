import 'dart:async';

import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/follow_up_automation_service.dart';
import '../../../../injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';

class NotificationBellWidget extends StatefulWidget {
  final Function(int)? onNavigate;

  const NotificationBellWidget({super.key, this.onNavigate});

  @override
  State<NotificationBellWidget> createState() => _NotificationBellWidgetState();
}

class _NotificationBellWidgetState extends State<NotificationBellWidget> {
  final _service = sl<FollowUpAutomationService>();
  Map<String, int> _counters = {
    'expiringToday': 0,
    'expiringThisWeek': 0,
    'expired': 0,
    'inactive': 0,
    'totalAlerts': 0,
  };
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _refreshCounters();
    // تحديث دوري للعدّادات حتى لا تبقى الأرقام قديمة
    _refreshTimer = Timer.periodic(const Duration(minutes: 2), (_) => _refreshCounters());
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshCounters() async {
    try {
      final counters = await _service.getAutomationCounters();
      if (mounted) {
        setState(() => _counters = counters);
      }
    } catch (_) {}
  }

  void _showNotificationDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.notifications_active, color: Colors.orange, size: 24),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'مركز تنبيهات العضويات والمدفوعات',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: PlatformUtils.dialogWidth(context, 450),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildAlertTile(
                icon: Icons.error_outline,
                color: Colors.red,
                title: 'اشتراكات تنتهي اليوم',
                count: _counters['expiringToday'] ?? 0,
                subtitle: 'أعضاء تنتهي عضويتهم اليوم ويجب التجديد فوراً',
                onAction: () {
                  Navigator.pop(ctx);
                  widget.onNavigate?.call(3); // Go to subscriptions
                },
              ),
              const SizedBox(height: 8),
              _buildAlertTile(
                icon: Icons.warning_amber_rounded,
                color: Colors.amber.shade800,
                title: 'اشتراكات تنتهي هذا الأسبوع',
                count: _counters['expiringThisWeek'] ?? 0,
                subtitle: 'أعضاء بحاجة لتذكير مسبق عبر الواتساب',
                onAction: () {
                  Navigator.pop(ctx);
                  widget.onNavigate?.call(0); // Go to Dashboard Follow-Up
                },
              ),
              const SizedBox(height: 8),
              _buildAlertTile(
                icon: Icons.cancel_outlined,
                color: Colors.deepOrange,
                title: 'اشتراكات منتهية لم تجدد',
                count: _counters['expired'] ?? 0,
                subtitle: 'متابعة المتأخرين عن السداد والمدفوعات',
                onAction: () {
                  Navigator.pop(ctx);
                  widget.onNavigate?.call(3); // Go to Subscriptions
                },
              ),
              const SizedBox(height: 8),
              _buildAlertTile(
                icon: Icons.fitness_center_outlined,
                color: Colors.purple,
                title: 'أعضاء منقطعون عن التمرين',
                count: _counters['inactive'] ?? 0,
                subtitle: 'أعضاء لم يحضروا منذ 7+ أيام وبحاجة لتحفيز',
                onAction: () {
                  Navigator.pop(ctx);
                  widget.onNavigate?.call(0); // Go to Dashboard Follow-Up
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _refreshCounters();
            },
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  Widget _buildAlertTile({
    required IconData icon,
    required Color color,
    required String title,
    required int count,
    required String subtitle,
    required VoidCallback onAction,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                      decoration: BoxDecoration(
                        color: count > 0 ? color : Colors.grey,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$count',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                      ),
                    ),
                  ],
                ),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppTheme.textLightColor, fontSize: 11),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(foregroundColor: color),
            child: const Text('عرض', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = _counters['totalAlerts'] ?? 0;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          icon: Icon(
            count > 0 ? Icons.notifications_active : Icons.notifications_none,
            color: count > 0 ? Colors.orange.shade800 : Colors.grey.shade600,
            size: 24,
          ),
          tooltip: 'تنبيهات العضوية والمدفوعات',
          onPressed: () {
            _refreshCounters();
            _showNotificationDialog();
          },
        ),
        if (count > 0)
          Positioned.directional(
            textDirection: Directionality.of(context),
            top: 2,
            start: 2,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              alignment: Alignment.center,
              child: Text(
                count > 99 ? '99+' : '$count',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
