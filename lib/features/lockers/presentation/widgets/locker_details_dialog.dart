import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/services/locker_service.dart';
import '../../../../core/widgets/payment_method_field.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/locker.dart';
import 'renew_locker_dialog.dart';
import 'package:gym/core/utils/platform_utils.dart';
import 'package:gym/core/utils/external_launcher.dart';

class LockerDetailsDialog extends StatefulWidget {
  final Locker locker;
  final VoidCallback? onUpdated;

  const LockerDetailsDialog({
    super.key,
    required this.locker,
    this.onUpdated,
  });

  @override
  State<LockerDetailsDialog> createState() => _LockerDetailsDialogState();
}

class _LockerDetailsDialogState extends State<LockerDetailsDialog> {
  Map<String, dynamic>? _memberData;
  Map<String, dynamic>? _subData;
  bool _isLoadingMember = false;

  @override
  void initState() {
    super.initState();
    if (widget.locker.isRented) {
      _loadMemberProfile();
    }
  }

  Future<void> _loadMemberProfile() async {
    setState(() => _isLoadingMember = true);
    try {
      final db = sl<Database>();
      List<Map<String, dynamic>> rows = [];

      if (widget.locker.currentMemberId != null) {
        rows = await db.query('members', where: 'id = ?', whereArgs: [widget.locker.currentMemberId]);
      }

      if (rows.isEmpty && widget.locker.currentMemberPhone != null && widget.locker.currentMemberPhone!.isNotEmpty) {
        rows = await db.query('members', where: 'phone = ?', whereArgs: [widget.locker.currentMemberPhone]);
      }

      if (rows.isEmpty && widget.locker.currentMemberName != null && widget.locker.currentMemberName!.isNotEmpty) {
        rows = await db.query('members', where: 'name = ?', whereArgs: [widget.locker.currentMemberName]);
      }

      if (rows.isNotEmpty) {
        final member = rows.first;
        final memberId = member['id'] as int;
        final subs = await db.query(
          'subscriptions',
          where: 'memberId = ?',
          whereArgs: [memberId],
          orderBy: 'endDate DESC',
          limit: 1,
        );

        if (mounted) {
          setState(() {
            _memberData = member;
            if (subs.isNotEmpty) _subData = subs.first;
            _isLoadingMember = false;
          });
        }
      } else {
        if (mounted) setState(() => _isLoadingMember = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingMember = false);
    }
  }

  Future<void> _sendWhatsAppReminder() async {
    final phone = (widget.locker.currentMemberPhone ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (phone.isEmpty) return;

    final profile = sl<GymProfileService>().profile;
    final msg = '''مرحباً بك كابتن ${widget.locker.currentMemberName ?? ''} 🌹
نود تذكيرك من إدارة *${profile.gymName}* بأن فترة حجز الدولاب الخاص بك رقم (*${widget.locker.lockerNumber}*) ${widget.locker.isExpired ? 'قد انتهت بالفعل' : 'ستنتهي قريباً بتاريخ ${widget.locker.rentalEndDate}'}.
نرجو التكرم بالمرور على الاستقبال لتجديد الاشتراك أو استلام التأمين وتسليم المفتاح.
شاكرين لتعاونكم معنا! 🏋️''';

    final fullPhone = phone.startsWith('0') ? '2$phone' : phone;
    final urlStr = 'whatsapp://send?phone=$fullPhone&text=${Uri.encodeComponent(msg)}';
    final opened = await ExternalLauncher.openUrl(urlStr);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر فتح واتساب — تأكد من تثبيت التطبيق على الجهاز')),
      );
    }
  }

  Future<void> _releaseLocker() async {
    final currency = sl<GymProfileService>().profile.currency;
    var refundMethod = 'نقدي';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('إخلاء الدولاب واستلام المفتاح 🔑'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'هل تريد إخلاء الدولاب #${widget.locker.lockerNumber} وتسليمه؟\n'
                'هيترد تأمين المفتاح (${widget.locker.depositFee.toStringAsFixed(2)} $currency) لصاحبه. التأمين أمانة، فمش هيتحسب مصروف.',
              ),
              if (widget.locker.depositFee > 0) ...[
                const SizedBox(height: 16),
                PaymentMethodField(
                  value: refundMethod,
                  label: 'طريقة رد التأمين',
                  onChanged: (v) => setDialogState(() => refundMethod = v),
                ),
              ],
            ],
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
      ),
    );

    if (confirmed == true) {
      await sl<LockerService>().releaseLocker(
        lockerId: widget.locker.id!,
        lockerNumber: widget.locker.lockerNumber,
        refundDeposit: widget.locker.depositFee > 0,
        depositAmount: widget.locker.depositFee,
        memberName: widget.locker.currentMemberName,
        paymentMethod: refundMethod,
      );

      if (mounted) {
        Navigator.pop(context);
        widget.onUpdated?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم إخلاء الدولاب #${widget.locker.lockerNumber} ورد التأمين بنجاح! 🟢'),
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
        width: PlatformUtils.dialogWidth(context, 520),
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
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
                      color: _getStatusColor(widget.locker).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.lock, color: _getStatusColor(widget.locker), size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'دولاب #${widget.locker.lockerNumber}',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                        ),
                        Text('القسم: ${widget.locker.section}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                      ],
                    ),
                  ),
                  _buildStatusBadge(widget.locker),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              if (widget.locker.isRented) ...[
                // Member Profile Card
                if (_isLoadingMember)
                  const Center(heightFactor: 2, child: CircularProgressIndicator())
                else if (_memberData != null)
                  Container(
                    padding: const EdgeInsets.all(14),
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.2)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const CircleAvatar(
                                  radius: 18,
                                  backgroundColor: AppTheme.primaryColor,
                                  child: Icon(Icons.person, color: Colors.white, size: 20),
                                ),
                                const SizedBox(width: 10),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _memberData!['name'] as String? ?? widget.locker.currentMemberName ?? '',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                    if (_memberData!['code'] != null && (_memberData!['code'] as String).isNotEmpty)
                                      Text(
                                        'كود المشترك: ${_memberData!['code']}',
                                        style: const TextStyle(fontSize: 11, color: AppTheme.primaryColor, fontWeight: FontWeight.bold),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: (_memberData!['status'] == 'نشط') ? Colors.green.shade50 : Colors.red.shade50,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: (_memberData!['status'] == 'نشط') ? Colors.green.shade200 : Colors.red.shade200),
                              ),
                              child: Text(
                                'العضوية: ${_memberData!['status'] ?? 'غير معروف'}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: (_memberData!['status'] == 'نشط') ? Colors.green.shade800 : Colors.red.shade800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_subData != null) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(Icons.card_membership_rounded, size: 14, color: Colors.grey),
                              const SizedBox(width: 4),
                              Text(
                                'الاشتراك الرياضي: ${_subData!['type'] ?? 'اشتراك عام'} (ينتهي في ${_subData!['endDate'] ?? '-'})',
                                style: const TextStyle(fontSize: 11, color: Colors.grey),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),

                // Rental details card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.withValues(alpha: 0.15)),
                  ),
                  child: Column(
                    children: [
                      _buildRow('👤 اسم المستأجر:', widget.locker.currentMemberName ?? 'غير محدد'),
                      const Divider(height: 16),
                      _buildRow('📞 رقم الهاتف:', widget.locker.currentMemberPhone ?? '-'),
                      const Divider(height: 16),
                      _buildRow('📅 بداية الإيجار:', widget.locker.rentalStartDate ?? '-'),
                      const Divider(height: 16),
                      _buildRow(
                        '⏳ نهاية الإيجار:',
                        widget.locker.isExpired
                            ? '${widget.locker.rentalEndDate} (منتهي ⚠️)'
                            : '${widget.locker.rentalEndDate} (متبقي ${widget.locker.daysRemaining} يوم)',
                        valueColor: widget.locker.isExpired ? Colors.red : Colors.green,
                      ),
                      const Divider(height: 16),
                      _buildRow('💰 رسوم الإيجار:', '${widget.locker.rentalFee.toStringAsFixed(2)} $currency'),
                      const Divider(height: 16),
                      _buildRow('🛡️ تأمين المفتاح:', '${widget.locker.depositFee.toStringAsFixed(2)} $currency (مسترد)'),
                      if (widget.locker.notes != null && widget.locker.notes!.isNotEmpty) ...[
                        const Divider(height: 16),
                        _buildRow('📝 ملاحظات:', widget.locker.notes!),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Action buttons
                ElevatedButton.icon(
                  icon: const Icon(Icons.autorenew_rounded, size: 16),
                  label: const Text('تجديد'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentColor,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () async {
                    final nav = Navigator.of(context);
                    await RenewLockerDialog.show(
                      context,
                      locker: widget.locker,
                      onRenewed: () {
                        widget.onUpdated?.call();
                        if (mounted) nav.pop();
                      },
                    );
                  },
                ),
                const SizedBox(height: 10),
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
                        onPressed: _sendWhatsAppReminder,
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
                        onPressed: _releaseLocker,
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
                  widget.locker.isMaintenance ? Icons.build_circle : Icons.construction,
                  size: 16,
                  color: widget.locker.isMaintenance ? Colors.green : Colors.orange,
                ),
                label: Text(
                  widget.locker.isMaintenance ? 'إلغاء وضع الصيانة وإتاحته' : 'تحويل الدولاب إلى وضع الصيانة',
                  style: TextStyle(
                    color: widget.locker.isMaintenance ? Colors.green : Colors.orange.shade800,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(42),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () async {
                  final nav = Navigator.of(context);
                  await sl<LockerService>().toggleMaintenance(widget.locker.id!, widget.locker.isMaintenance);
                  if (mounted) {
                    nav.pop();
                    widget.onUpdated?.call();
                  }
                },
              ),
            ],
          ),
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
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
              color: valueColor ?? Colors.black87,
            ),
          ),
        ),
      ],
    );
  }
}
