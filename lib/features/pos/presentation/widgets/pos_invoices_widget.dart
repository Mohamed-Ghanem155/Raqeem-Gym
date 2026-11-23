import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../bloc/pos_bloc.dart';
import '../bloc/pos_event.dart';
import '../bloc/pos_state.dart';
import 'pos_receipt_dialog.dart';
import 'edit_pos_order_dialog.dart';
import '../../domain/entities/pos_order.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';

class PosInvoicesWidget extends StatefulWidget {
  const PosInvoicesWidget({super.key});

  @override
  State<PosInvoicesWidget> createState() => _PosInvoicesWidgetState();
}

class _PosInvoicesWidgetState extends State<PosInvoicesWidget> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _hScrollController = ScrollController();
  final ScrollController _vScrollController = ScrollController();
  DateTime? _selectedDate;

  @override
  void dispose() {
    _searchController.dispose();
    _hScrollController.dispose();
    _vScrollController.dispose();
    super.dispose();
  }

  void _onFilterChanged() {
    final dateStr = _selectedDate != null ? DateFormat('yyyy-MM-dd').format(_selectedDate!) : null;
    final query = _searchController.text.trim().isEmpty ? null : _searchController.text.trim();
    context.read<PosBloc>().add(FilterOrdersEvent(date: dateStr, query: query));
  }

  Future<void> _editOrder(BuildContext context, PosOrder order) async {
    final updated = await EditPosOrderDialog.show(context, order);
    if (updated == null || !context.mounted) return;

    context.read<PosBloc>().add(UpdateOrderEvent(order: updated));
  }

  Future<void> _confirmVoidOrder(BuildContext context, PosOrder order) async {
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orange),
            SizedBox(width: 8),
            Text('إلغاء الفاتورة'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'سيتم إلغاء الفاتورة ${order.orderNumber} وإرجاع كل الأصناف للمخزون،\nوتقييد مرتجع بقيمة ${order.paidAmount.toStringAsFixed(1)} في الخزينة.',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'سبب الإلغاء (اختياري)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('تراجع')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تأكيد الإلغاء'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    context.read<PosBloc>().add(VoidOrderEvent(orderId: order.id!, reason: reasonController.text.trim()));
    reasonController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currency = sl<GymProfileService>().profile.currency;

    return BlocBuilder<PosBloc, PosState>(
      builder: (context, state) {
        final metrics = state.metrics;
        final orders = state.orders;

        return Column(
          children: [
            // KPI Summary Cards
            Row(
              children: [
                _buildMetricCard(
                  'إجمالي مبيعات البوفيه',
                  '${metrics.totalSalesRevenue.toStringAsFixed(1)} $currency',
                  Icons.point_of_sale_rounded,
                  AppTheme.primaryColor,
                ),
                const SizedBox(width: 14),
                _buildMetricCard(
                  'تكلفة البضاعة المباعة',
                  '${metrics.totalSalesCost.toStringAsFixed(1)} $currency',
                  Icons.shopping_bag_outlined,
                  Colors.orange.shade700,
                ),
                const SizedBox(width: 14),
                _buildMetricCard(
                  'صافي أرباح البوفيه 💰',
                  '${metrics.totalNetProfit.toStringAsFixed(1)} $currency',
                  Icons.trending_up_rounded,
                  Colors.green.shade700,
                ),
                const SizedBox(width: 14),
                _buildMetricCard(
                  'مبيعات اليوم فقط',
                  '${metrics.todaySales.toStringAsFixed(1)} $currency (${metrics.todayOrdersCount} طلب)',
                  Icons.today_rounded,
                  Colors.teal.shade700,
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Top Control Bar: Search + Date picker + Clear filter
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  // Search
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _searchController,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _onFilterChanged(),
                      decoration: const InputDecoration(
                        hintText: 'بحث برقم الفاتورة أو اسم العميل...',
                        prefixIcon: Icon(Icons.search),
                        isDense: true,
                      ),
                      onChanged: (_) => _onFilterChanged(),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Date filter
                  OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today_rounded, size: 16),
                    label: Text(
                      _selectedDate != null
                          ? DateFormat('yyyy-MM-dd').format(_selectedDate!)
                          : 'تصفية حسب التاريخ',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate ?? DateTime.now(),
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) {
                        setState(() => _selectedDate = picked);
                        _onFilterChanged();
                      }
                    },
                  ),

                  if (_selectedDate != null || _searchController.text.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Semantics(
                      label: 'مسح البحث',
                      button: true,
                      child: IconButton(
                        icon: Icon(Icons.clear_rounded, color: Colors.red.shade700),
                        tooltip: 'مسح البحث',
                        onPressed: () {
                          setState(() {
                            _selectedDate = null;
                            _searchController.clear();
                          });
                          _onFilterChanged();
                        },
                      ),
                    ),
                  ],

                  const Spacer(),
                  Text(
                    'إجمالي الفواتير المعروضة: ${orders.length}',
                    style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textLightColor, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Invoices Table
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: orders.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.receipt_long_outlined, size: 54, color: Colors.grey.shade300),
                            const SizedBox(height: 12),
                            Text('لا توجد فواتير مبيعات مسجلة', style: const TextStyle(color: AppTheme.textLightColor, fontSize: 14)),
                          ],
                        ),
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            return Scrollbar(
                              controller: _hScrollController,
                              thumbVisibility: true,
                              trackVisibility: true,
                              child: SingleChildScrollView(
                                controller: _hScrollController,
                                scrollDirection: Axis.horizontal,
                                physics: const AlwaysScrollableScrollPhysics(),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                                  child: Scrollbar(
                                    controller: _vScrollController,
                                    thumbVisibility: true,
                                    trackVisibility: true,
                                    child: SingleChildScrollView(
                                      controller: _vScrollController,
                                      scrollDirection: Axis.vertical,
                                      physics: const AlwaysScrollableScrollPhysics(),
                                      child: DataTable(
                                    columnSpacing: 18,
                                    horizontalMargin: 16,
                                    headingRowColor: WidgetStateProperty.all(AppTheme.primaryColor.withValues(alpha: 0.04)),
                                    dataRowMaxHeight: 58,
                            columns: const [
                              DataColumn(label: Text('رقم الفاتورة', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('التاريخ والوقت', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('العميل', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('الأصناف', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('المجموع', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('الخصم', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('الصافي المدفوع', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('صافي الربح', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('طريقة الدفع', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('الإجراءات', style: TextStyle(fontWeight: FontWeight.bold))),
                            ],
                            rows: orders.map((order) {
                              final itemsSummary = order.items.map((i) => '${i.productName} (x${i.quantity})').join('، ');
                              final isVoided = order.isVoided;

                              return DataRow(
                                color: WidgetStateProperty.all(
                                  isVoided ? Colors.red.shade50 : Colors.white,
                                ),
                                cells: [
                                  DataCell(
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          order.orderNumber,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontFamily: 'monospace',
                                            color: isVoided ? AppTheme.textLightColor : AppTheme.primaryColor,
                                            decoration: isVoided ? TextDecoration.lineThrough : null,
                                          ),
                                        ),
                                        if (isVoided) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Colors.red.shade100,
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              'ملغاة',
                                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.red.shade700),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  DataCell(Text('${order.date}  ${order.time}', style: TextStyle(fontSize: 12))),
                                  DataCell(
                                    Text(
                                      order.customerName,
                                      style: TextStyle(
                                        fontWeight: order.memberId != null ? FontWeight.bold : FontWeight.normal,
                                        color: order.memberId != null ? AppTheme.primaryColor : Colors.black87,
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    SizedBox(
                                      width: 180,
                                      child: Text(
                                        itemsSummary,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ),
                                  ),
                                  DataCell(Text('${order.totalAmount.toStringAsFixed(1)} $currency')),
                                  DataCell(Text(
                                    order.discount > 0 ? '- ${order.discount.toStringAsFixed(1)} $currency' : '-',
                                    style: TextStyle(color: order.discount > 0 ? Colors.red.shade700 : AppTheme.textLightColor),
                                  )),
                                  DataCell(
                                    Text(
                                      '${order.paidAmount.toStringAsFixed(1)} $currency',
                                      style: TextStyle(fontWeight: FontWeight.w900, color: Colors.green.shade700),
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      '+ ${order.netProfit.toStringAsFixed(1)} $currency',
                                      style: TextStyle(fontWeight: FontWeight.bold, color: Colors.teal.shade700),
                                    ),
                                  ),
                                  DataCell(
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: Colors.grey.shade100,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(order.paymentMethod, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                    ),
                                  ),
                                  DataCell(
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Semantics(
                                          label: 'عرض وطباعة الإيصال الحراري',
                                          button: true,
                                          child: IconButton(
                                            icon: const Icon(Icons.print_rounded, size: 20, color: AppTheme.primaryColor),
                                            tooltip: 'عرض وطباعة الإيصال الحراري',
                                            onPressed: () {
                                              PosReceiptDialog.show(
                                                context,
                                                order: order,
                                              );
                                            },
                                          ),
                                        ),
                                        Semantics(
                                          label: isVoided ? 'الفاتورة ملغاة' : 'تعديل الفاتورة',
                                          button: true,
                                          child: IconButton(
                                            icon: Icon(
                                              Icons.edit_rounded,
                                              size: 20,
                                              color: isVoided ? Colors.grey.shade300 : Colors.blue.shade700,
                                            ),
                                            tooltip: isVoided ? 'الفاتورة ملغاة' : 'تعديل الفاتورة',
                                            onPressed: isVoided ? null : () => _editOrder(context, order),
                                          ),
                                        ),
                                        Semantics(
                                          label: isVoided ? 'الفاتورة ملغاة مسبقاً' : 'إلغاء الفاتورة (مرتجع)',
                                          button: true,
                                          child: IconButton(
                                            icon: Icon(
                                              Icons.cancel_rounded,
                                              size: 20,
                                              color: isVoided ? Colors.grey.shade300 : Colors.red.shade700,
                                            ),
                                            tooltip: isVoided ? 'الفاتورة ملغاة مسبقاً' : 'إلغاء الفاتورة (مرتجع)',
                                            onPressed: isVoided ? null : () => _confirmVoidOrder(context, order),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            }).toList(),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                        ),
                      ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMetricCard(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 11, color: AppTheme.textLightColor), maxLines: 1),
                  const SizedBox(height: 2),
                  Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
