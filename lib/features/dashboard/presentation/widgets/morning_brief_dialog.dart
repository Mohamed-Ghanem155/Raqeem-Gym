import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/utils/app_format.dart';
import '../../../../core/services/follow_up_automation_service.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/services/morning_brief_gate.dart';
import '../../../../injection_container.dart' as di;

class MorningBriefDialog extends StatefulWidget {
  final Function(int)? onNavigate;

  const MorningBriefDialog({super.key, this.onNavigate});

  static bool hasShownToday = false;

  static Future<void> show(
    BuildContext context, {
    Function(int)? onNavigate,
  }) async {
    hasShownToday = true;
    // العرض اليدوي يُسجَّل أيضًا حتى لا تظهر تلقائيًا مرة أخرى اليوم.
    MorningBriefGate.markShownToday();
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => MorningBriefDialog(onNavigate: onNavigate),
    );
  }

  @override
  State<MorningBriefDialog> createState() => _MorningBriefDialogState();
}

class _MorningBriefDialogState extends State<MorningBriefDialog> {
  final FollowUpAutomationService _service = di.sl<FollowUpAutomationService>();
  bool _isLoading = true;
  MorningBriefData? _data;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final data = await _service.getMorningBriefData();
      if (mounted) {
        setState(() {
          _data = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final arabicDate = DateFormat('EEEE، d MMMM yyyy', 'ar').format(now);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      elevation: 12,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 680),
        child: Column(
          children: [
            // Top Gradient Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.amber.shade700, Colors.deepOrange.shade800],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.wb_sunny_rounded,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'صباح الخير يا كابتن! ☀️ ملخصك اليومي الذكي',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          arabicDate,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Colors.white70),
                  ),
                ],
              ),
            ),

            // Content Body
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _data == null
                  ? const Center(
                      child: Text('تعذر تحميل بيانات التقرير الصباحي'),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        // 4 Key Metrics Cards Grid
                        Row(
                          children: [
                            Expanded(
                              child: _buildMetricCard(
                                title: 'ينتهي اليوم / قريباً',
                                count:
                                    '${_data!.expiringToday + _data!.expiringSoon}',
                                subtitle: _data!.expiringToday > 0
                                    ? '${_data!.expiringToday} اليوم تحديداً'
                                    : 'خلال 48 ساعة',
                                icon: Icons.access_time_rounded,
                                color: Colors.orange.shade800,
                                bgColor: Colors.orange.shade50,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildMetricCard(
                                title: 'اشتراكات منتهية',
                                count: '${_data!.expiredCount}',
                                subtitle: 'بحاجة لتجديد',
                                icon: Icons.cancel_outlined,
                                color: Colors.red.shade700,
                                bgColor: Colors.red.shade50,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildMetricCard(
                                title: 'منقطعون عن التمرين',
                                count: '${_data!.inactiveCount}',
                                subtitle: 'غياب 7 أيام أو أكثر',
                                icon: Icons.person_off_outlined,
                                color: Colors.indigo.shade700,
                                bgColor: Colors.indigo.shade50,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildMetricCard(
                                title: 'إيراد الخزينة',
                                count: AppFormat.money(
                                  _data!.todayIncome,
                                  di.sl<GymProfileService>().profile.currency,
                                ),
                                subtitle:
                                    'أمس: ${AppFormat.money(_data!.yesterdayIncome, di.sl<GymProfileService>().profile.currency)}',
                                icon: Icons.account_balance_wallet_outlined,
                                color: Colors.teal.shade800,
                                bgColor: Colors.teal.shade50,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 20),

                        // Priority Members Section
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.stars_rounded,
                                  color: Colors.amber,
                                  size: 20,
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'أهم الحالات العاجلة للمتابعة اليوم',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            ),
                            if (_data!.urgentMembers.isNotEmpty)
                              Text(
                                '${_data!.urgentMembers.length} أولويات',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        if (_data!.urgentMembers.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.green.shade200),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.check_circle, color: Colors.green),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'ممتاز! لا توجد اشتراكات تنتهي اليوم، جميع الأعضاء في وضع سليم.',
                                    style: TextStyle(
                                      color: Colors.green,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          ...List.generate(_data!.urgentMembers.length, (
                            index,
                          ) {
                            final member = _data!.urgentMembers[index];
                            final name = member['name'] as String? ?? 'عضو';
                            final phone = member['phone'] as String? ?? '';
                            final endDate = member['endDate'] as String? ?? '';
                            final status = member['status'] as String? ?? '';
                            final isExpired =
                                status == 'منتهي' ||
                                (endDate.isNotEmpty &&
                                    endDate.compareTo(
                                          DateFormat('yyyy-MM-dd').format(now),
                                        ) <
                                        0);

                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 18,
                                    backgroundColor: isExpired
                                        ? Colors.red.shade100
                                        : Colors.amber.shade100,
                                    child: Icon(
                                      isExpired
                                          ? Icons.warning_rounded
                                          : Icons.schedule_rounded,
                                      size: 18,
                                      color: isExpired
                                          ? Colors.red.shade800
                                          : Colors.amber.shade900,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                        Text(
                                          'تاريخ الانتهاء: $endDate • الهاتف: ${phone.isEmpty ? "غير مسجل" : phone}',
                                          style: TextStyle(
                                            color: Colors.grey.shade600,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (phone.isNotEmpty)
                                    IconButton(
                                      tooltip: 'إرسال تذكير واتساب',
                                      icon: const Icon(
                                        Icons.send_rounded,
                                        color: Colors.green,
                                        size: 20,
                                      ),
                                      onPressed: () {
                                        final msg = _service
                                            .generateReminderMessage(
                                              memberName: name,
                                              endDate: endDate,
                                              type: isExpired
                                                  ? 'expired'
                                                  : 'expiring',
                                              days: 0,
                                            );
                                        _service.sendWhatsApp(
                                          rawPhone: phone,
                                          message: msg,
                                        );
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'تم فتح واتساب ونسخ رسالة التذكير لـ $name',
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              ),
                            );
                          }),
                      ],
                    ),
            ),

            // Footer Quick Jump Navigation
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(20),
                ),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.teal.shade800,
                      side: BorderSide(color: Colors.teal.shade300),
                    ),
                    icon: const Icon(Icons.card_membership_rounded, size: 16),
                    label: const Text('الاشتراكات'),
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onNavigate?.call(3);
                    },
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.indigo.shade800,
                      side: BorderSide(color: Colors.indigo.shade300),
                    ),
                    icon: const Icon(Icons.fingerprint_rounded, size: 16),
                    label: const Text('تسجيل الحضور'),
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onNavigate?.call(2);
                    },
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.amber.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text(
                      'بدء العمل اليومي 🚀',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String count,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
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
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  count,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 10, color: Colors.grey.shade700),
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
