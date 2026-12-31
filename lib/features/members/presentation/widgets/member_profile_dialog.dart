import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import '../../domain/entities/member.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/services/crm_service.dart';
import '../../../../core/services/gym_erp_service.dart';
import '../../../../injection_container.dart';
import '../../../subscriptions/domain/entities/subscription.dart';
import '../../../subscriptions/data/datasources/subscriptions_local_data_source.dart';
import '../../../subscriptions/presentation/widgets/renew_subscription_dialog.dart';
import '../../../subscriptions/presentation/widgets/freeze_subscription_dialog.dart';
import 'member_card_dialog.dart';
import 'member_measurements_tab.dart';
import '../../../payments/presentation/widgets/payment_receipt_dialog.dart';
import '../../../payments/domain/entities/payment.dart';
import 'package:gym/core/utils/app_format.dart';
import 'package:gym/core/utils/platform_utils.dart';

class MemberProfileDialog extends StatelessWidget {
  final Member member;
  final VoidCallback? onRenewed;

  const MemberProfileDialog({super.key, required this.member, this.onRenewed});

  int get _remainingDays {
    try {
      final endDate = DateTime.parse(member.endDate);
      final now = DateTime.now();
      final diff = endDate.difference(now).inDays;
      return diff > 0 ? diff : 0;
    } catch (_) {
      return 0;
    }
  }

  Future<List<Map<String, dynamic>>> _getAttendanceHistory() async {
    final db = sl<Database>();
    return await db.rawQuery(
      'SELECT date, time FROM attendance WHERE memberId = ? ORDER BY id DESC LIMIT 20',
      [member.id],
    );
  }

  Future<List<Map<String, dynamic>>> _getPaymentHistory() async {
    final db = sl<Database>();
    return await db.rawQuery(
      'SELECT id, description, amount, date, type, paymentMethod FROM payments WHERE memberId = ? ORDER BY id DESC LIMIT 20',
      [member.id],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isFrozen = member.status == 'مجمد';
    final isActive = member.status == 'نشط';

    Color statusColor;
    Color statusBgColor;
    String statusText;
    if (isFrozen) {
      statusColor = Colors.cyan.shade800;
      statusBgColor = Colors.cyan.withValues(alpha: 0.15);
      statusText = 'مجمد ❄️';
    } else if (isActive) {
      statusColor = Colors.green;
      statusBgColor = Colors.green.withValues(alpha: 0.1);
      statusText = 'نشط';
    } else {
      statusColor = Colors.red;
      statusBgColor = Colors.red.withValues(alpha: 0.1);
      statusText = 'منتهي';
    }

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 680),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.86,
          maxWidth: 680,
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: AppTheme.accentColor.withValues(alpha: 0.1),
                  child: Text(
                    member.name.isNotEmpty ? member.name[0] : '?',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.accentColor,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        member.name,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.accentColor.withValues(
                                alpha: 0.1,
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.qr_code_2,
                                  size: 16,
                                  color: AppTheme.accentColor,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'كود: ${member.code ?? member.id}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.accentColor,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (member.phone != null) ...[
                            const SizedBox(width: 12),
                            Text(
                              member.phone!,
                              style: const TextStyle(
                                color: AppTheme.textLightColor,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: statusBgColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    statusText,
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (isFrozen)
                  ElevatedButton.icon(
                    icon: const Icon(Icons.wb_sunny_outlined, size: 15),
                    label: const Text(
                      'فك التجميد',
                      style: TextStyle(fontSize: 12),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.cyan.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                    onPressed: () async {
                      if (member.id != null) {
                        await sl<SubscriptionsLocalDataSource>()
                            .unfreezeSubscription(member.id!);
                        onRenewed?.call();
                        if (context.mounted) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'تم إلغاء تجميد الاشتراك واستئنافه بنجاح!',
                              ),
                              backgroundColor: Colors.green,
                            ),
                          );
                        }
                      }
                    },
                  )
                else
                  OutlinedButton.icon(
                    icon: const Icon(
                      Icons.ac_unit,
                      size: 15,
                      color: Colors.cyan,
                    ),
                    label: const Text(
                      'تجميد',
                      style: TextStyle(fontSize: 12, color: Colors.cyan),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Colors.cyan.shade400),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (_) => FreezeSubscriptionDialog(
                          subscription: Subscription(
                            id: 0,
                            memberId: member.id!,
                            memberName: member.name,
                            type: member.subscriptionType,
                            startDate: member.startDate,
                            endDate: member.endDate,
                            price: 0,
                            status: member.status,
                          ),
                          onFreeze: (freezeDays, reason) async {
                            if (member.id != null) {
                              await sl<SubscriptionsLocalDataSource>()
                                  .freezeSubscription(
                                    member.id!,
                                    freezeDays,
                                    reason,
                                  );
                              onRenewed?.call();
                              if (context.mounted) {
                                Navigator.pop(context);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'تم تجميد اشتراك ${member.name} بنجاح!',
                                    ),
                                    backgroundColor: Colors.cyan.shade800,
                                  ),
                                );
                              }
                            }
                          },
                        ),
                      );
                    },
                  ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  icon: const Icon(Icons.autorenew, size: 16),
                  label: const Text('تجديد', style: TextStyle(fontSize: 13)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (_) => RenewSubscriptionDialog(
                        subscription: Subscription(
                          id: 0,
                          memberId: member.id!,
                          memberName: member.name,
                          type: member.subscriptionType,
                          startDate: member.startDate,
                          endDate: member.endDate,
                          price: 0,
                          status: member.status,
                        ),
                        onRenew:
                            (newType, price, newEndDate, paymentMethod) async {
                              if (member.id != null) {
                                await sl<SubscriptionsLocalDataSource>()
                                    .renewSubscription(
                                      member.id!,
                                      newType,
                                      price,
                                      newEndDate,
                                      paymentMethod: paymentMethod,
                                    );
                                // إيصال CRM يُرسل بعد نجاح التجديد فعلياً
                                try {
                                  await sl<CrmService>().triggerReceipt(
                                    memberName: member.name,
                                    memberId: member.id,
                                    amount: price,
                                    transactionType: 'تجديد اشتراك ($newType)',
                                  );
                                } catch (e) {
                                  debugPrint(
                                    '[MemberProfile] CRM receipt failed: $e',
                                  );
                                }
                                onRenewed?.call();
                              }
                              if (context.mounted) {
                                Navigator.pop(context); // Close profile dialog
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'تم تجديد اشتراك العضو بنجاح!',
                                    ),
                                    backgroundColor: Colors.green,
                                  ),
                                );
                              }
                            },
                      ),
                    );
                  },
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  icon: const Icon(
                    Icons.stars_rounded,
                    size: 15,
                    color: Colors.amber,
                  ),
                  label: const Text(
                    'النقاط',
                    style: TextStyle(fontSize: 12, color: Colors.amber),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.amber.shade400),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  onPressed: () async {
                    final ctrl = TextEditingController(text: '10');
                    final reasonCtrl = TextEditingController();
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('تعديل نقاط الولاء'),
                        content: SizedBox(
                          width: PlatformUtils.dialogWidth(context, 400),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextFormField(
                                controller: ctrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'النقاط (سالب للخصم)',
                                  helperText: 'مثال: 10 إضافة، -5 خصم',
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: reasonCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'السبب',
                                ),
                              ),
                            ],
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('إلغاء'),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.amber.shade700,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('حفظ'),
                          ),
                        ],
                      ),
                    );
                    if (ok == true && member.id != null) {
                      final points = int.tryParse(ctrl.text) ?? 0;
                      await sl<GymErpService>().adjustLoyaltyPoints(
                        memberId: member.id!,
                        points: points,
                        reason: reasonCtrl.text.trim().isEmpty
                            ? 'تعديل يدوي'
                            : reasonCtrl.text.trim(),
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('تم تعديل النقاط بـ $points'),
                            backgroundColor: Colors.green,
                          ),
                        );
                      }
                    }
                    ctrl.dispose();
                    reasonCtrl.dispose();
                  },
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  icon: const Icon(
                    Icons.badge_outlined,
                    size: 15,
                    color: Colors.deepPurple,
                  ),
                  label: const Text(
                    'البطاقة',
                    style: TextStyle(fontSize: 12, color: Colors.deepPurple),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.deepPurple.shade300),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (_) => MemberCardDialog(member: member),
                    );
                  },
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 20),
            // Info Grid
            Row(
              children: [
                _buildInfoCard('📋', 'نوع الاشتراك', member.subscriptionType),
                const SizedBox(width: 10),
                _buildInfoCard('📅', 'تاريخ البداية', member.startDate),
                const SizedBox(width: 10),
                _buildInfoCard('📅', 'تاريخ الانتهاء', member.endDate),
                const SizedBox(width: 10),
                _buildInfoCard('⏳', 'أيام متبقية', '$_remainingDays يوم'),
              ],
            ),
            const SizedBox(height: 10),
            // Body stats & Training Program
            Row(
              children: [
                _buildInfoCard(
                  '📏',
                  'الطول',
                  member.height != null ? '${member.height} سم' : '-',
                ),
                const SizedBox(width: 10),
                _buildInfoCard(
                  '⚖️',
                  'الوزن',
                  member.weight != null ? '${member.weight} كجم' : '-',
                ),
                const SizedBox(width: 10),
                _buildInfoCard(
                  '🏋️',
                  'البرنامج',
                  member.trainingProgram ?? 'عام',
                ),
                if (member.notes != null && member.notes!.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  _buildInfoCard('📝', 'ملاحظات', member.notes!),
                ],
              ],
            ),
            const SizedBox(height: 24),
            // Tabs for Attendance, Payments and InBody
            Expanded(
              child: DefaultTabController(
                length: 3,
                child: Column(
                  children: [
                    TabBar(
                      // موبايل: تمرير أفقي بدل قص العناوين
                      isScrollable: MediaQuery.sizeOf(context).width < 900,
                      tabAlignment: MediaQuery.sizeOf(context).width < 900
                          ? TabAlignment.start
                          : null,
                      labelColor: AppTheme.accentColor,
                      unselectedLabelColor: Colors.grey,
                      indicatorColor: AppTheme.accentColor,
                      tabs: const [
                        Tab(text: 'سجل الحضور', icon: Icon(Icons.fingerprint)),
                        Tab(text: 'سجل المدفوعات', icon: Icon(Icons.payment)),
                        Tab(
                          text: 'القياسات و InBody',
                          icon: Icon(Icons.accessibility_new),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: TabBarView(
                        children: [
                          _buildAttendanceTab(),
                          _buildPaymentsTab(),
                          MemberMeasurementsTab(member: member),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard(String emoji, String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.grey.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.withValues(alpha: 0.1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$emoji $label',
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textLightColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttendanceTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _getAttendanceHistory(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.fingerprint, size: 48, color: Colors.grey[300]),
                const SizedBox(height: 8),
                Text(
                  'لا توجد سجلات حضور',
                  style: TextStyle(color: Colors.grey[500]),
                ),
              ],
            ),
          );
        }
        return ListView.builder(
          itemCount: snapshot.data!.length,
          itemBuilder: (context, index) {
            final record = snapshot.data![index];
            return ListTile(
              leading: const Icon(Icons.check_circle, color: Colors.green),
              title: Text(record['date'] ?? ''),
              trailing: Text(
                record['time'] ?? '',
                style: const TextStyle(color: AppTheme.textLightColor),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPaymentsTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _getPaymentHistory(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.payment, size: 48, color: Colors.grey[300]),
                const SizedBox(height: 8),
                Text(
                  'لا توجد مدفوعات',
                  style: TextStyle(color: Colors.grey[500]),
                ),
              ],
            ),
          );
        }
        return ListView.builder(
          itemCount: snapshot.data!.length,
          itemBuilder: (context, index) {
            final record = snapshot.data![index];
            final isIncome = record['type'] == 'إيراد';
            final isDeposit = record['type'] == 'أمانة';
            return ListTile(
              leading: Icon(
                isDeposit
                    ? Icons.lock_clock_outlined
                    : (isIncome ? Icons.arrow_downward : Icons.arrow_upward),
                color: isDeposit
                    ? Colors.amber.shade800
                    : (isIncome ? Colors.green : Colors.red),
              ),
              title: Text(record['description'] ?? ''),
              subtitle: Text(record['date'] ?? ''),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    AppFormat.money(
                      (record['amount'] as num?)?.toDouble() ?? 0,
                      sl<GymProfileService>().profile.currency,
                    ),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isDeposit
                          ? Colors.amber.shade800
                          : (isIncome ? Colors.green : Colors.red),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    icon: const Icon(
                      Icons.receipt_long_rounded,
                      color: Colors.blue,
                      size: 20,
                    ),
                    tooltip: 'عرض الإيصال الرقمي',
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (_) => PaymentReceiptDialog(
                          payment: Payment(
                            id: record['id'] as int?,
                            memberId: member.id,
                            description: record['description'] ?? '',
                            amount:
                                (record['amount'] as num?)?.toDouble() ?? 0.0,
                            date: record['date'] ?? '',
                            type: record['type'] ?? 'إيراد',
                            paymentMethod:
                                (record['paymentMethod'] as String?)
                                        ?.trim()
                                        .isNotEmpty ==
                                    true
                                ? record['paymentMethod'] as String
                                : 'نقدي',
                          ),
                          memberName: member.name,
                          memberPhone: member.phone,
                          memberCode: member.code ?? member.id?.toString(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
