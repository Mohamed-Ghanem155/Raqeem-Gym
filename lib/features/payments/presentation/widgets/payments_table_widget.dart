import 'package:flutter/material.dart';
import '../../domain/entities/payment.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/utils/app_format.dart';
import '../../../../injection_container.dart';
import 'payment_receipt_dialog.dart';

class PaymentsTableWidget extends StatefulWidget {
  final List<Payment> payments;
  final Function(int)? onDelete;

  /// هل يوجد فلتر أو بحث نشط؟ (لتشغيل رسالة «لا توجد نتائج مطابقة» بدل «لا توجد عمليات مسجلة»)
  final bool hasActiveFilter;

  const PaymentsTableWidget({
    super.key,
    required this.payments,
    this.onDelete,
    this.hasActiveFilter = false,
  });

  @override
  State<PaymentsTableWidget> createState() => _PaymentsTableWidgetState();
}

class _PaymentsTableWidgetState extends State<PaymentsTableWidget> {
  final ScrollController _verticalController = ScrollController();
  final ScrollController _horizontalController = ScrollController();

  @override
  void dispose() {
    _verticalController.dispose();
    _horizontalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.payments.isEmpty) {
      return CustomCardWidget(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  widget.hasActiveFilter ? Icons.search_off_rounded : Icons.receipt_long_rounded,
                  size: 48,
                  color: Colors.grey.shade300,
                ),
                const SizedBox(height: 12),
                Text(
                  widget.hasActiveFilter ? 'لا توجد نتائج مطابقة للبحث' : 'لا توجد عمليات مالية مسجلة',
                  style: const TextStyle(fontSize: 14, color: Colors.grey),
                ),
                if (widget.hasActiveFilter) ...[
                  const SizedBox(height: 6),
                  const Text(
                    'جرّب تعديل البحث أو إلغاء الفلتر لعرض جميع العمليات',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return CustomCardWidget(
      padding: EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Scrollbar(
            controller: _verticalController,
            thumbVisibility: true,
            trackVisibility: true,
            child: SingleChildScrollView(
              controller: _verticalController,
              scrollDirection: Axis.vertical,
              physics: const AlwaysScrollableScrollPhysics(),
              child: Scrollbar(
                controller: _horizontalController,
                thumbVisibility: true,
                trackVisibility: true,
                child: SingleChildScrollView(
                  controller: _horizontalController,
                  scrollDirection: Axis.horizontal,
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: constraints.maxWidth),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: DataTable(
                        headingRowColor: WidgetStateProperty.resolveWith((states) => Colors.grey[50]),
                        columns: const [
                          DataColumn(label: Text('التاريخ', style: TextStyle(fontWeight: FontWeight.bold))),
                          DataColumn(label: Text('الوصف', style: TextStyle(fontWeight: FontWeight.bold))),
                          DataColumn(label: Text('النوع', style: TextStyle(fontWeight: FontWeight.bold))),
                          DataColumn(label: Text('المبلغ', style: TextStyle(fontWeight: FontWeight.bold))),
                          DataColumn(label: Text('إجراءات', style: TextStyle(fontWeight: FontWeight.bold))),
                        ],
                        rows: widget.payments.map((payment) => _buildDataRow(context, payment)).toList(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  DataRow _buildDataRow(BuildContext context, Payment payment) {
    // المرتجعات تُسجَّل محاسبياً كقيمة سالبة ضمن الإيرادات (لأنها تقلّل الإيراد)،
    // لكنها تُعرض في الواجهة كـ«مرتجع» حتى لا تربك المحاسب.
    final isDeposit = payment.type == 'أمانة';
    final isRefund = payment.amount < 0 && !isDeposit;
    final isIncome = payment.type == 'إيراد' && !isRefund;
    final badgeColor = isDeposit
        ? Colors.amber.shade800
        : (isRefund ? Colors.orange : (isIncome ? Colors.green : Colors.red));
    final badgeLabel = isDeposit
        ? (payment.amount < 0 ? 'رد أمانة' : 'أمانة')
        : (isRefund ? 'مرتجع' : payment.type);

    return DataRow(
      cells: [
        DataCell(Text(AppFormat.date(payment.date), style: const TextStyle(fontWeight: FontWeight.w600))),
        DataCell(Text(payment.description)),
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              badgeLabel,
              style: TextStyle(
                color: badgeColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        DataCell(Text(AppFormat.money(payment.amount, sl<GymProfileService>().profile.currency), style: const TextStyle(fontWeight: FontWeight.bold))),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.receipt_long_rounded, color: Colors.blue, size: 20),
                tooltip: 'عرض ومشاركة الإيصال الرقمي',
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (_) => PaymentReceiptDialog(payment: payment),
                  );
                },
              ),
              if (sl<AuthService>().isAdmin)
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                  tooltip: 'حذف المعاملة',
                  onPressed: () {
                    if (widget.onDelete != null && payment.id != null) {
                      showDialog(
                        context: context,
                        builder: (dialogContext) => AlertDialog(
                          title: const Text('تأكيد الحذف'),
                          content: const Text('هل أنت متأكد من حذف هذه المعاملة؟'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dialogContext),
                              child: const Text('إلغاء'),
                            ),
                            ElevatedButton(
                              onPressed: () {
                                Navigator.pop(dialogContext);
                                widget.onDelete!(payment.id!);
                              },
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                              child: const Text('حذف', style: TextStyle(color: Colors.white)),
                            ),
                          ],
                        ),
                      );
                    }
                  },
                )
              else
                const Tooltip(
                  message: 'حذف العمليات المالية مقتصر على المدير لمنع التلاعب 🔒',
                  child: Padding(
                    padding: EdgeInsets.all(8.0),
                    child: Icon(Icons.lock_outline_rounded, color: Colors.grey, size: 18),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
