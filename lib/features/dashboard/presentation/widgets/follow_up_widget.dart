import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../../../core/services/follow_up_automation_service.dart';
import '../../../../injection_container.dart';
import '../../../subscriptions/domain/entities/subscription.dart';
import '../../../subscriptions/presentation/widgets/renew_subscription_dialog.dart';
import '../../../subscriptions/data/datasources/subscriptions_local_data_source.dart';

class FollowUpWidget extends StatefulWidget {
  const FollowUpWidget({super.key});

  @override
  State<FollowUpWidget> createState() => _FollowUpWidgetState();
}

class _FollowUpWidgetState extends State<FollowUpWidget>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _automationService = sl<FollowUpAutomationService>();
  bool _isLoading = false;

  List<Map<String, dynamic>> _expiringList = [];
  List<Map<String, dynamic>> _inactiveList = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final expiring = await _automationService.getExpiringMembers(days: 7);
      final expired = await _automationService.getExpiredMembers(limit: 1000);
      final inactive = await _automationService.getInactiveMembers(
        absentDays: 7,
      );

      // Merge expiring and expired
      final combined = [...expiring, ...expired];
      // Remove duplicates by id
      final seenIds = <int>{};
      final uniqueExpiring = combined
          .where((m) => seenIds.add(m['id'] as int))
          .toList();

      if (mounted) {
        setState(() {
          _expiringList = uniqueExpiring;
          _inactiveList = inactive;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendWhatsApp(Map<String, dynamic> member, String type) async {
    final name = member['name'] as String;
    final phone = member['phone'] as String?;
    final endDate = member['endDate'] as String? ?? '';
    final days =
        member['remainingDays'] as int? ?? member['absentDays'] as int?;

    final message = _automationService.generateReminderMessage(
      memberName: name,
      endDate: endDate,
      type: type,
      days: days,
    );

    await _automationService.sendWhatsApp(rawPhone: phone, message: message);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            phone != null && phone.isNotEmpty
                ? '✅ تم فتح واتساب ونسخ الرسالة للحافظة بنجاح'
                : '⚠️ تم نسخ رسالة التذكير للحافظة (العضو ليس لديه هاتف مسجل)',
          ),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  void _openRenewDialog(Map<String, dynamic> member) {
    final sub = Subscription(
      id: 0,
      memberId: member['id'] as int,
      memberName: member['name'] as String,
      type: member['subscriptionType'] as String? ?? 'شهر',
      startDate: member['startDate'] as String? ?? '',
      endDate: member['endDate'] as String? ?? '',
      price: 0,
      status: member['status'] as String? ?? 'نشط',
    );

    showDialog(
      context: context,
      builder: (_) => RenewSubscriptionDialog(
        subscription: sub,
        onRenew: (newType, price, newEndDate, paymentMethod) async {
          await sl<SubscriptionsLocalDataSource>().renewSubscription(
            sub.memberId,
            newType,
            price,
            newEndDate,
            paymentMethod: paymentMethod,
          );
          _loadData();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('✅ تم تجديد الاشتراك بنجاح وتحديث الخزينة!'),
                backgroundColor: Colors.green,
              ),
            );
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CustomCardWidget(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.bolt, color: Colors.amber, size: 22),
                  SizedBox(width: 8),
                  Text(
                    'أوتوميشن المتابعة',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.refresh, size: 18),
                onPressed: _loadData,
                tooltip: 'تحديث المتابعات',
              ),
            ],
          ),
          const SizedBox(height: 8),
          TabBar(
            controller: _tabController,
            labelColor: AppTheme.accentColor,
            unselectedLabelColor: Colors.grey,
            indicatorColor: AppTheme.accentColor,
            labelStyle: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
            tabs: [
              Tab(text: 'الاشتراكات (${_expiringList.length})'),
              Tab(text: 'المنقطعون (${_inactiveList.length})'),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tabController,
                    children: [_buildExpiringTab(), _buildInactiveTab()],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpiringTab() {
    if (_expiringList.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.check_circle_outline_rounded,
              size: 44,
              color: Colors.green[300],
            ),
            const SizedBox(height: 8),
            Text(
              'لا توجد اشتراكات منتهية أو قاربت على الانتهاء',
              style: TextStyle(color: Colors.grey[500], fontSize: 13),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: _expiringList.length,
      itemBuilder: (context, index) {
        final member = _expiringList[index];
        final remaining = member['remainingDays'] as int?;
        final isExpired =
            remaining == null || remaining < 0 || member['status'] == 'منتهي';

        String badgeText;
        Color badgeColor;
        if (isExpired) {
          badgeText = 'منتهي';
          badgeColor = Colors.red;
        } else if (remaining == 0) {
          badgeText = 'ينتهي اليوم';
          badgeColor = Colors.orange.shade800;
        } else {
          badgeText = 'باقي $remaining أيام';
          badgeColor = Colors.amber.shade800;
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: badgeColor.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: badgeColor.withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            member['name'] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            badgeText,
                            maxLines: 1,
                            style: TextStyle(
                              color: badgeColor,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'ينتهي: ${member['endDate']} | ${member['subscriptionType'] ?? 'اشتراك'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textLightColor,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              // WhatsApp reminder button
              IconButton(
                icon: const Icon(
                  Icons.chat_bubble_outline,
                  color: Colors.green,
                  size: 20,
                ),
                tooltip: 'إرسال تذكير واتساب',
                onPressed: () =>
                    _sendWhatsApp(member, isExpired ? 'expired' : 'expiring'),
              ),
              // Quick Renew button
              IconButton(
                icon: const Icon(Icons.autorenew, color: Colors.blue, size: 20),
                tooltip: 'تجديد الاشتراك',
                onPressed: () => _openRenewDialog(member),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInactiveTab() {
    if (_inactiveList.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.fitness_center_rounded,
              size: 44,
              color: Colors.green[300],
            ),
            const SizedBox(height: 8),
            Text(
              'جميع الأعضاء منتظمون في الحضور! 💪',
              style: TextStyle(color: Colors.grey[500], fontSize: 13),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: _inactiveList.length,
      itemBuilder: (context, index) {
        final member = _inactiveList[index];
        final absentDays = member['absentDays'] as int? ?? 7;

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.purple.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.purple.withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            member['name'] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.purple.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'غائب منذ $absentDays يوم',
                            maxLines: 1,
                            style: const TextStyle(
                              color: Colors.purple,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'آخر حضور: ${member['lastAttendanceDate'] ?? 'لم يحضر بعد'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textLightColor,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(
                  Icons.chat_bubble_outline,
                  color: Colors.green,
                  size: 20,
                ),
                tooltip: 'إرسال رسالة اطمئنان وتحفيز على الواتساب',
                onPressed: () => _sendWhatsApp(member, 'absent'),
              ),
            ],
          ),
        );
      },
    );
  }
}
