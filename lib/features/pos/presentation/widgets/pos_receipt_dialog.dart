import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../domain/entities/pos_order.dart';
import '../../domain/pos_money.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/services/thermal_printer_service.dart';
import '../../../../core/services/pdf_export_service.dart';
import '../../../../core/services/media_share_service.dart';
import '../../../../core/widgets/media_share_dialog.dart';
import '../../../../injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';

class PosReceiptDialog extends StatelessWidget {
  final PosOrder order;
  final String? customerPhone;
  final GlobalKey _slipKey = GlobalKey();

  PosReceiptDialog({
    super.key,
    required this.order,
    this.customerPhone,
  });

  static Future<void> show(BuildContext context, {required PosOrder order, String? customerPhone}) {
    return showDialog(
      context: context,
      builder: (ctx) => PosReceiptDialog(
        order: order,
        customerPhone: customerPhone,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gymProfile = sl<GymProfileService>().profile;
    final currency = gymProfile.currency;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: Colors.transparent,
      child: Container(
        width: PlatformUtils.dialogWidth(context, 440),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: const BoxDecoration(
                color: AppTheme.primaryColor,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.receipt_long_rounded, color: Colors.white, size: 22),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'إيصال مبيعات البوفيه 🧾',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Semantics(
                    label: 'إغلاق',
                    button: true,
                    child: IconButton(
                      icon: const Icon(Icons.close, color: Colors.white70, size: 22),
                      tooltip: 'إغلاق',
                      onPressed: () => Navigator.pop(context),
                      padding: const EdgeInsets.all(8),
                      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                    ),
                  ),
                ],
              ),
            ),

            // Thermal Slip Content
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: RepaintBoundary(
                  key: _slipKey,
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAFAFA),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Gym Profile Info
                      Text(
                        gymProfile.gymName,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.primaryColor,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      if (gymProfile.slogan.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          gymProfile.slogan,
                          style: const TextStyle(fontSize: 12, color: AppTheme.textLightColor),
                          textAlign: TextAlign.center,
                        ),
                      ],
                      if (gymProfile.phone.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'هاتف: ${gymProfile.phone}',
                          style: const TextStyle(fontSize: 11, color: AppTheme.textLightColor),
                          textDirection: TextDirection.ltr,
                        ),
                      ],

                      const SizedBox(height: 12),
                      _buildDashedDivider(),
                      const SizedBox(height: 12),

                      // Order Metadata
                      _buildReceiptRow('رقم الفاتورة:', order.orderNumber, isBold: true),
                      const SizedBox(height: 4),
                      _buildReceiptRow('التاريخ والوقت:', '${order.date}  ${order.time}'),
                      const SizedBox(height: 4),
                      _buildReceiptRow('العميل:', order.customerName),
                      const SizedBox(height: 4),
                      _buildReceiptRow('طريقة الدفع:', order.paymentMethod),

                      const SizedBox(height: 12),
                      _buildDashedDivider(),
                      const SizedBox(height: 8),

                      // Items Table Header
                      Row(
                        children: [
                          const Expanded(
                            flex: 3,
                            child: Text(
                              'الصنف',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                          ),
                          const Expanded(
                            flex: 1,
                            child: Text(
                              'الكمية',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const Expanded(
                            flex: 2,
                            child: Text(
                              'السعر',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              'الإجمالي',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                              textAlign: TextAlign.left,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Divider(color: Colors.grey.shade300, height: 1),
                      const SizedBox(height: 6),

                      // Items Rows
                      ...order.items.map((item) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4.0),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: Text(
                                    item.productName,
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                  ),
                                ),
                                Expanded(
                                  flex: 1,
                                  child: Text(
                                    item.quantity.toString(),
                                    style: const TextStyle(fontSize: 12),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    PosMoney.format(item.unitPrice),
                                    style: const TextStyle(fontSize: 12),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    '${PosMoney.format(item.subtotal)} $currency',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                    textAlign: TextAlign.left,
                                  ),
                                ),
                              ],
                            ),
                          )),

                      const SizedBox(height: 12),
                      _buildDashedDivider(),
                      const SizedBox(height: 10),

                      // Totals
                      _buildReceiptRow('المجموع:', '${PosMoney.format(order.totalAmount)} $currency'),
                      if (order.discount > 0) ...[
                        const SizedBox(height: 4),
                        _buildReceiptRow('الخصم:', '- ${PosMoney.format(order.discount)} $currency', color: Colors.red.shade700),
                      ],
                      const SizedBox(height: 4),
                      _buildReceiptRow('الصافي المطلوب:', '${PosMoney.format(order.totalAmount - order.discount)} $currency', isBold: true),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'المدفوع:',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.primaryColor),
                            ),
                            Text(
                              '${PosMoney.format(order.paidAmount)} $currency',
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: AppTheme.primaryColor),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 6),
                      _buildReceiptRow(
                        'المستلم:',
                        '${PosMoney.format(order.receivedOrPaid)} $currency',
                      ),
                      if (order.changeAmount > 0.001) ...[
                        const SizedBox(height: 4),
                        _buildReceiptRow(
                          'الباقي للعميل:',
                          '${PosMoney.format(order.changeAmount)} $currency',
                          isBold: true,
                          color: Colors.green.shade700,
                        ),
                      ],
                      if (order.remainingAmount > 0.001) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.orange.shade200),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'باقي على العميل:',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.orange.shade900),
                              ),
                              Text(
                                '${PosMoney.format(order.remainingAmount)} $currency',
                                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Colors.orange.shade900),
                              ),
                            ],
                          ),
                        ),
                      ],

                      if (order.notes != null && order.notes!.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        _buildReceiptRow('ملاحظات:', order.notes!),
                      ],

                      const SizedBox(height: 16),
                      _buildDashedDivider(),
                      const SizedBox(height: 10),
                      Text(
                        'شكراً لتعاملكم معنا ونتمنى لكم تمريناً رائعاً! 💪',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textLightColor),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Action Buttons
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
              border: Border(top: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('نسخ النص'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => _copyReceiptText(context, gymProfile.gymName, currency),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.print_rounded, size: 16),
                    label: const Text('طباعة'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => _printThermalReceipt(context, gymProfile.gymName, currency),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.share_rounded, size: 16),
                    label: const Text('مشاركة (صورة/ملف) 🚀'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF25D366),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => _openPosMediaShare(context, gymProfile.gymName, currency),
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

  void _openPosMediaShare(BuildContext context, String gymName, String currency) {
    final profile = sl<GymProfileService>().profile;
    final pdfService = PdfExportService(
      gymName: profile.gymName,
      gymAddress: profile.address,
      gymPhone: profile.phone,
      slogan: profile.slogan,
      currency: profile.currency,
    );

    final plainText = _generatePlainText(gymName, currency);

    MediaShareDialog.show(
      context,
      title: 'فاتورة مبيعات البوفيه',
      subtitle: 'إرسال الفاتورة كصورة أو ملف PDF رسمي أو نص عبر الواتساب',
      memberName: order.customerName,
      recipientPhone: customerPhone,
      fileNamePrefix: 'فاتورة_بوفيه_${order.orderNumber}',
      getPdfBytes: () => pdfService.buildPosReceiptPdf(
        orderNumber: order.orderNumber,
        date: order.date,
        time: order.time,
        customerName: order.customerName,
        paymentMethod: order.paymentMethod,
        items: order.items
            .map((i) => {
                  'name': i.productName,
                  'quantity': i.quantity,
                  'price': PosMoney.format(i.unitPrice),
                  'subtotal': PosMoney.format(i.subtotal),
                })
            .toList(),
        totalAmount: order.totalAmount,
        discount: order.discount,
        paidAmount: order.paidAmount,
        receivedAmount: order.receivedOrPaid,
        changeAmount: order.changeAmount,
        remainingAmount: order.remainingAmount,
        notes: order.notes,
      ),
      getPngBytes: () => MediaShareService.instance.captureWidgetToPng(_slipKey),
      whatsAppTextMessage: plainText,
    );
  }

  Widget _buildDashedDivider() {
    return Row(
      children: List.generate(
        35,
        (index) => Expanded(
          child: Container(
            color: index % 2 == 0 ? Colors.grey.shade400 : Colors.transparent,
            height: 1,
          ),
        ),
      ),
    );
  }

  Widget _buildReceiptRow(String label, String value, {bool isBold = false, Color? color}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: color ?? AppTheme.textLightColor,
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 12,
              color: color ?? Colors.black87,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  String _generatePlainText(String gymName, String currency) =>
      receiptPlainText(order, gymName, currency);

  /// نص الإيصال للمشاركة/النسخ/الطباعة الحرارية: الصافي والمستلم فعليًا
  /// والباقي للعميل أو الباقي عليه وطريقة الدفع الحقيقية.
  static String receiptPlainText(
      PosOrder order, String gymName, String currency) {
    final sb = StringBuffer();
    sb.writeln('================================');
    sb.writeln('      $gymName      ');
    sb.writeln('================================');
    sb.writeln('رقم الفاتورة: ${order.orderNumber}');
    sb.writeln('التاريخ: ${order.date} ${order.time}');
    sb.writeln('العميل: ${order.customerName}');
    sb.writeln('طريقة الدفع: ${order.paymentMethod}');
    sb.writeln('--------------------------------');
    for (final item in order.items) {
      sb.writeln('${item.productName} x${item.quantity} = ${PosMoney.format(item.subtotal)} $currency');
    }
    sb.writeln('--------------------------------');
    sb.writeln('المجموع: ${PosMoney.format(order.totalAmount)} $currency');
    if (order.discount > 0) {
      sb.writeln('الخصم: -${PosMoney.format(order.discount)} $currency');
    }
    sb.writeln('الصافي المطلوب: ${PosMoney.format(order.netTotal)} $currency');
    sb.writeln('المدفوع: ${PosMoney.format(order.paidAmount)} $currency');
    sb.writeln('المستلم: ${PosMoney.format(order.receivedOrPaid)} $currency');
    if (order.changeAmount > 0.001) {
      sb.writeln('الباقي للعميل: ${PosMoney.format(order.changeAmount)} $currency');
    }
    if (order.remainingAmount > 0.001) {
      sb.writeln('باقي على العميل: ${PosMoney.format(order.remainingAmount)} $currency');
    }
    sb.writeln('================================');
    sb.writeln('شكراً لزيارتكم!');
    return sb.toString();
  }

  void _copyReceiptText(BuildContext context, String gymName, String currency) {
    final text = _generatePlainText(gymName, currency);
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم نسخ بيانات الإيصال إلى الحافظة بنجاح! 📋'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _printThermalReceipt(BuildContext context, String gymName, String currency) async {
    try {
      final lines = _generatePlainText(gymName, currency)
          .split('\n')
          .map((l) => l.trimRight())
          .where((l) => l.trim().isNotEmpty)
          .toList();
      final ok = await sl<ThermalPrinterService>().printReceipt(
        jobName: 'إيصال ${order.orderNumber}',
        lines: lines,
        fontSize: 9,
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok
                ? 'تمت الطباعة على طابعة الإيصالات المكتشفة 🖨️'
                : 'تعذرت الطباعة — تم نسخ النص للحافظة بديلاً'),
            backgroundColor: ok ? Colors.green : Colors.orange,
          ),
        );
        if (!ok) {
          _copyReceiptText(context, gymName, currency);
        }
      }
    } on NoPrinterConnectedException catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('لا توجد طابعة متصلة — ثبّت درايفر الطابعة ثم أعد الكشف من الإعدادات'),
            backgroundColor: Colors.orange,
          ),
        );
        _copyReceiptText(context, gymName, currency);
      }
    } catch (e) {
      debugPrint('[POS] thermal print failed: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذرت الطباعة: $e'), backgroundColor: Colors.orange),
        );
        _copyReceiptText(context, gymName, currency);
      }
    }
  }
}
