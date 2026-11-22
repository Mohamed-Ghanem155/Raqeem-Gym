import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/services/locker_service.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/locker.dart';
import 'package:gym/core/utils/platform_utils.dart';
import 'package:gym/core/utils/external_launcher.dart';

class LockerDetailsDialog extends StatelessWidget {
  final Locker locker;
  final VoidCallback? onUpdated;

  const LockerDetailsDialog({
    super.key,
    required this.locker,
    this.onUpdated,
  });

  Future<void> _sendWhatsAppReminder(BuildContext context) async {
    final phone = (locker.currentMemberPhone ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (phone.isEmpty) return;

    final profile = sl<GymProfileService>().profile;
    final msg = '''مرحباً بك كابتن ${locker.currentMemberName ?? ''} 🌹
نود تذكيرك من إدارة *${profile.gymName}* بأن فترة حجز الدولاب الخاص بك رقم (*${locker.lockerNumber}*) ${locker.isExpired ? 'قد انتهت بالفعل' : 'ستنتهي قريباً بتاريخ ${locker.rentalEndDate}'}.
نرجو التكرم بالمرور على الاستقبال لتجديد الاشتراك أو استلام التأمين وتسليم المفتاح.
شاكرين لتعاونكم معنا! 🏋️''';

    final fullPhone = phone.startsWith('0') ? '2$phone' : phone;
    final urlStr = 'whatsapp://send?phone=$fullPhone&text=${Uri.encodeComponent(msg)}';
    final opened = await ExternalLauncher.openUrl(urlStr);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر فتح واتساب — تأكد من تثبيت التطبيق على الجهاز')),
      );
    }
  }

  Future<void> _releaseLocker(BuildContext context) async {
    final currency = sl<GymProfileService>().profile.currency;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إخلاء الدولاب واستلام المفتاح 🔑'),
        content: Text(
          'هل تريد إخلاء الدولاب #${locker.lockerNumber} وتسليمه؟\n'
          'سيتم استرداد مبلغ تأمين المفتاح (${locker.depositFee.toStringAsFixed(1)} $currency) وإدراجه كمصروف في الخزينة.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('تأكيد الإخلاء ورد التأمين', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await sl<LockerService>().releaseLocker(
        lockerId: locker.id!,
        lockerNumber: locker.lockerNumber,
        refundDeposit: locker.depositFee > 0,
        depositAmount: locker.depositFee,
        memberName: locker.currentMemberName,
      );

      if (context.mounted) {
        Navigator.pop(context);
        onUpdated?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم إخلاء الدولاب #${locker.lockerNumber} ورد التأمين بنجاح! 🟢'),
            backgroundColor: Colors.green,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = sl<GymProfileService>().profile.currency;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 500),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _getStatusColor(locker).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.lock, color: _getStatusColor(locker), size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'دولاب #${locker.lockerNumber}',
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                      ),
                      Text('القسم: ${locker.section}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    ],
                  ),
                ),
                _buildStatusBadge(locker),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 20),

            if (locker.isRented) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.withValues(alpha: 0.15)),
                ),
                child: Column(
                  children: [
                    _buildRow('👤 المستأجر:', locker.currentMemberName ?? 'غير محدد'),
                    const Divider(height: 16),
                    _buildRow('📞 رقم الهاتف:', locker.currentMemberPhone ?? '-'),
                    const Divider(height: 16),
                    _buildRow('📅 بداية الإيجار:', locker.rentalStartDate ?? '-'),
                    const Divider(height: 16),
                    _buildRow(
                      '⏳ نهاية الإيجار:',
                      locker.isExpired
                          ? '${locker.rentalEndDate} (منتهي ⚠️)'
                          : '${locker.rentalEndDate} (متبقي ${locker.daysRemaining} يوم)',
                      valueColor: locker.isExpired ? Colors.red : Colors.green,
                    ),
                    const Divider(height: 16),
                    _buildRow('💰 رسوم الإيجار:', '${locker.rentalFee.toStringAsFixed(1)} $currency'),
                    const Divider(height: 16),
                    _buildRow('🛡️ تأمين المفتاح:', '${locker.depositFee.toStringAsFixed(1)} $currency (مسترد)'),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Action buttons
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.chat, size: 16),
                      label: const Text('تذكير واتساب'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF25D366),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => _sendWhatsAppReminder(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.key_off, size: 16),
                      label: const Text('إخلاء وتسليم'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => _releaseLocker(context),
                    ),
                  ),
                ],
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(24),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.green.withValues(alpha: 0.2)),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.check_circle_outline, color: Colors.green, size: 48),
                    const SizedBox(height: 12),
                    const Text(
                      'هذا الدولاب متاح حالياً للحجز الفوري',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'المفتاح موجود وجاهز للتسليم في الاستقبال',
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 16),
            // Maintenance toggle button
            OutlinedButton.icon(
              icon: Icon(
                locker.isMaintenance ? Icons.build_circle : Icons.construction,
                size: 16,
                color: locker.isMaintenance ? Colors.green : Colors.orange,
              ),
              label: Text(
                locker.isMaintenance ? 'إلغاء وضع الصيانة وإتاحته' : 'تحويل الدولاب إلى وضع الصيانة',
                style: TextStyle(
                  color: locker.isMaintenance ? Colors.green : Colors.orange.shade800,
                ),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(42),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                await sl<LockerService>().toggleMaintenance(locker.id!, locker.isMaintenance);
                if (context.mounted) {
                  Navigator.pop(context);
                  onUpdated?.call();
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(Locker locker) {
    if (locker.isMaintenance) return Colors.orange;
    if (locker.isExpired) return Colors.red;
    if (locker.isRented) return Colors.blue;
    return Colors.green;
  }

  Widget _buildStatusBadge(Locker locker) {
    Color color;
    String text;
    if (locker.isMaintenance) {
      color = Colors.orange;
      text = 'صيانة';
    } else if (locker.isExpired) {
      color = Colors.red;
      text = 'منتهي';
    } else if (locker.isRented) {
      color = Colors.blue;
      text = 'محجوز';
    } else {
      color = Colors.green;
      text = 'متاح';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12),
      ),
    );
  }

  Widget _buildRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: AppTheme.textLightColor, fontSize: 13)),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            color: valueColor ?? Colors.black87,
          ),
        ),
      ],
    );
  }
}
