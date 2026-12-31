import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../bloc/pos_bloc.dart';
import '../bloc/pos_event.dart';
import '../bloc/pos_state.dart';
import 'pos_receipt_dialog.dart';
import 'edit_pos_order_dialog.dart';
import '../../domain/entities/pos_order.dart';
import '../../domain/pos_money.dart';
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

  /// حارس ضد فتح ديالوج التحصيل مرتين بدوسة مزدوجة: الديالوجين كانوا
  /// بيتراكبوا، والأول يقفل بعد التحصيل والتاني يفضل عارض الباقي القديم.
  bool _collectDialogOpen = false;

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
    final result = await EditPosOrderDialog.show(context, order);
    if (result == null || !context.mounted) return;

    context.read<PosBloc>().add(UpdateOrderEvent(
          order: result.order,
          collectDifference: result.collectDifference,
        ));
  }

  /// تحصيل باقي فاتورة: الكاشير بيكتب اللي قبضه فعلًا وطريقته.
  Future<void> _collectRemaining(BuildContext context, PosOrder order, String currency) async {
    if (_collectDialogOpen) return;
    _collectDialogOpen = true;
    try {
      await _showCollectDialog(context, order, currency);
    } finally {
      _collectDialogOpen = false;
    }
  }

  Future<void> _showCollectDialog(BuildContext context, PosOrder order, String currency) async {
    final bloc = context.read<PosBloc>();
    final controller =
        TextEditingController(text: PosMoney.format(order.remainingAmount));
    var method = 'نقدي';
    String? error;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('تحصيل باقي فاتورة ${order.orderNumber}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'الباقي على ${order.customerName}: ${PosMoney.format(order.remainingAmount)} $currency',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                autofocus: true,
                onChanged: (_) {
                  if (error != null) setDialogState(() => error = null);
                },
                decoration: InputDecoration(
                  labelText: 'قبضت كام دلوقتي؟',
                  suffixText: currency,
                  border: const OutlineInputBorder(),
                  errorText: error,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (final m in ['نقدي', 'انستاباي', 'محفظة'])
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        label: Text(m),
                        selected: method == m,
                        onSelected: (_) => setDialogState(() => method = m),
                      ),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () {
                final parse = PosMoney.parse(controller.text);
                if (parse.error != null) {
                  setDialogState(() => error = parse.error);
                  return;
                }
                if (parse.isEmpty || parse.value! <= 0) {
                  setDialogState(
                      () => error = 'اكتب مبلغ التحصيل رقم أكبر من صفر');
                  return;
                }
                if (parse.value! > order.remainingAmount + 0.001) {
                  setDialogState(() => error =
                      'المبلغ أكبر من الباقي على الفاتورة (${PosMoney.format(order.remainingAmount)})');
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('تأكيد التحصيل'),
            ),
          ],
        ),
      ),
    );
    final amountText = controller.text;
    // التخلص بعد أنيميشن قفل الديالوج — قبل كده الحقل لسه بيتبني.
    Future<void>.delayed(const Duration(milliseconds: 500), controller.dispose);
    if (confirmed != true) return;
    final amount = PosMoney.parse(amountText).value!;
    bloc.add(CollectRemainingEvent(
      orderId: order.id!,
      amount: amount,
      paymentMethod: method,
    ));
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
              'سيتم إلغاء الفاتورة ${order.orderNumber} وإرجاع كل الأصناف للمخزون،\nوتقييد مرتجع بقيمة ${PosMoney.format(order.paidAmount)} في الخزينة.',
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
                  '${PosMoney.format(metrics.totalSalesRevenue)} $currency',
                  Icons.point_of_sale_rounded,
                  AppTheme.primaryColor,
                ),
                const SizedBox(width: 14),
                _buildMetricCard(
                  'تكلفة البضاعة المباعة',
                  '${PosMoney.format(metrics.totalSalesCost)} $currency',
                  Icons.shopping_bag_outlined,
                  Colors.orange.shade700,
                ),
                const SizedBox(width: 14),
                _buildMetricCard(
                  'صافي أرباح البوفيه 💰',
                  '${PosMoney.format(metrics.totalNetProfit)} $currency',
                  Icons.trending_up_rounded,
                  Colors.green.shade700,
                ),
                const SizedBox(width: 14),
                _buildMetricCard(
                  'مبيعات اليوم فقط',
                  '${PosMoney.format(metrics.todaySales)} $currency (${metrics.todayOrdersCount} طلب)',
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
                              DataColumn(label: Text('المدفوع / الباقي', style: TextStyle(fontWeight: FontWeight.bold))),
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
                                  DataCell(Text('${PosMoney.format(order.totalAmount)} $currency')),
                                  DataCell(Text(
                                    order.discount > 0 ? '- ${PosMoney.format(order.discount)} $currency' : '-',
                                    style: TextStyle(color: order.discount > 0 ? Colors.red.shade700 : AppTheme.textLightColor),
                                  )),
                                  DataCell(
                                    Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${PosMoney.format(order.paidAmount)} $currency',
                                          style: TextStyle(fontWeight: FontWeight.w900, color: Colors.green.shade700),
                                        ),
                                        if (!isVoided && order.remainingAmount > 0.001)
                                          Container(
                                            margin: const EdgeInsets.only(top: 2),
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: Colors.orange.shade100,
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              'باقي عليه ${PosMoney.format(order.remainingAmount)}',
                                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.orange.shade900),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      '${PosMoney.signed(order.netProfit)} $currency',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: order.netProfit < 0
                                            ? Colors.red.shade700
                                            : Colors.teal.shade700,
                                      ),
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
                                        if (!isVoided && order.remainingAmount > 0.001)
                                          Semantics(
                                            label: 'تحصيل الباقي',
                                            button: true,
                                            child: IconButton(
                                              icon: Icon(Icons.payments_rounded, size: 20, color: Colors.orange.shade800),
                                              tooltip: 'تحصيل الباقي (${PosMoney.format(order.remainingAmount)} $currency)',
                                              onPressed: () => _collectRemaining(context, order, currency),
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
