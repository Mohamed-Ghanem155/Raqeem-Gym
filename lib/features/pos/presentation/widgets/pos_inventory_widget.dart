import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/product.dart';
import '../../domain/pos_money.dart';
import '../bloc/pos_bloc.dart';
import '../bloc/pos_event.dart';
import '../bloc/pos_state.dart';
import 'add_product_dialog.dart';
import 'restock_dialog.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';

class PosInventoryWidget extends StatefulWidget {
  const PosInventoryWidget({super.key});

  @override
  State<PosInventoryWidget> createState() => _PosInventoryWidgetState();
}

class _PosInventoryWidgetState extends State<PosInventoryWidget> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _hScrollController = ScrollController();
  final ScrollController _vScrollController = ScrollController();
  String _filterCategory = 'الكل';

  final List<String> _categories = [
    'الكل',
    'مشروبات',
    'مكملات وسكوبات',
    'سناكس وصحي',
    'مستلزمات رياضية',
    'أخرى',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    _hScrollController.dispose();
    _vScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currency = sl<GymProfileService>().profile.currency;

    return BlocBuilder<PosBloc, PosState>(
      builder: (context, state) {
        final metrics = state.metrics;
        final products = state.allProducts.where((p) {
          final matchCat = _filterCategory == 'الكل' || p.category == _filterCategory;
          final q = _searchController.text.trim().toLowerCase();
          final matchQ = q.isEmpty ||
              p.name.toLowerCase().contains(q) ||
              (p.barcode != null && p.barcode!.toLowerCase().contains(q));
          return matchCat && matchQ;
        }).toList();

        return Column(
          children: [
            // KPI Summary Cards
            Row(
              children: [
                _buildMetricCard(
                  'قيمة المخزون بسعر الشراء',
                  '${PosMoney.format(metrics.totalInventoryCostValue)} $currency',
                  Icons.account_balance_wallet_outlined,
                  Colors.blue,
                ),
                const SizedBox(width: 14),
                _buildMetricCard(
                  'قيمة المخزون بسعر البيع',
                  '${PosMoney.format(metrics.totalInventorySellingValue)} $currency',
                  Icons.trending_up_rounded,
                  Colors.green,
                ),
                const SizedBox(width: 14),
                _buildMetricCard(
                  'أصناف قاربت على النفاد',
                  '${metrics.lowStockItemsCount} صنف',
                  Icons.warning_amber_rounded,
                  Colors.orange,
                ),
                const SizedBox(width: 14),
                _buildMetricCard(
                  'أصناف نفدت تماماً',
                  '${metrics.outOfStockItemsCount} صنف',
                  Icons.cancel_outlined,
                  Colors.red,
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Top Control Bar: Search + Category filter + Add/Restock buttons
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
                      decoration: const InputDecoration(
                        hintText: 'بحث باسم الصنف أو الباركود...',
                        prefixIcon: Icon(Icons.search),
                        isDense: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Category Filter Dropdown
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _filterCategory,
                        items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _filterCategory = val);
                        },
                      ),
                    ),
                  ),
                  const Spacer(),

                  // Restock Button
                  ElevatedButton.icon(
                    icon: const Icon(Icons.inventory_rounded, size: 18),
                    label: const Text('توريد بضاعة للمخزن 📦'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () {
                      final posBloc = context.read<PosBloc>();
                      RestockDialog.show(
                        context,
                        products: state.allProducts,
                        onRestock: ({required productId, required addedQuantity, required totalCost, required deductFromTreasury}) {
                          posBloc.add(RestockProductEvent(
                                productId: productId,
                                addedQuantity: addedQuantity,
                                totalCost: totalCost,
                                deductFromTreasury: deductFromTreasury,
                              ));
                        },
                      );
                    },
                  ),
                  const SizedBox(width: 10),

                  // Add Product Button
                  ElevatedButton.icon(
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                    label: const Text('+ إضافة صنف جديد'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () {
                      final posBloc = context.read<PosBloc>();
                      AddProductDialog.show(
                        context,
                        onSave: (p) => _saveProduct(posBloc, p),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Products Table
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: products.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.inventory_2_outlined, size: 54, color: Colors.grey.shade300),
                            const SizedBox(height: 12),
                            Text('لا توجد أصناف مطابقة للبحث', style: TextStyle(color: Colors.grey.shade600, fontSize: 14)),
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
                              DataColumn(label: Text('الصنف', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('التصنيف', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('الباركود', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('سعر الشراء', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('سعر البيع', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('هامش الربح', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('الرصيد المتاح', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('الحالة', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('الإجراءات', style: TextStyle(fontWeight: FontWeight.bold))),
                            ],
                            rows: products.map((product) {
                              Color statusColor;
                              String statusText;
                              if (product.isOutOfStock) {
                                statusColor = Colors.red;
                                statusText = 'نفد من المخزن';
                              } else if (product.isLowStock) {
                                statusColor = Colors.orange;
                                statusText = 'منخفض (قارب على النفاد)';
                              } else {
                                statusColor = Colors.green;
                                statusText = 'متوفر بكمية كافية';
                              }

                              return DataRow(
                                cells: [
                                  DataCell(
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(6),
                                          decoration: BoxDecoration(
                                            color: AppTheme.primaryColor.withValues(alpha: 0.08),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: const Icon(Icons.inventory_2_rounded, size: 14, color: AppTheme.primaryColor),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          product.name,
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                        ),
                                      ],
                                    ),
                                  ),
                                  DataCell(Text(product.category)),
                                  DataCell(Text(product.barcode ?? '-', style: const TextStyle(fontFamily: 'monospace'))),
                                  DataCell(Text('${PosMoney.format(product.costPrice)} $currency')),
                                  DataCell(Text(
                                    '${PosMoney.format(product.sellingPrice)} $currency',
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
                                  )),
                                  DataCell(Text(
                                    '${PosMoney.signed(product.profitMargin)} $currency',
                                    style: TextStyle(
                                      color: product.profitMargin < 0
                                          ? Colors.red.shade700
                                          : Colors.green,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  )),
                                  DataCell(Text('${product.stockQuantity} ${product.unit}', style: const TextStyle(fontWeight: FontWeight.bold))),
                                  DataCell(
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: statusColor.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                                      ),
                                      child: Text(
                                        statusText,
                                        style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        // Quick restock button
                                        IconButton(
                                          icon: const Icon(Icons.add_shopping_cart_rounded, size: 18, color: Colors.teal),
                                          tooltip: 'توريد سريع لهذا الصنف',
                                          onPressed: () {
                                            final posBloc = context.read<PosBloc>();
                                            RestockDialog.show(
                                              context,
                                              products: state.allProducts,
                                              initialProduct: product,
                                              onRestock: ({required productId, required addedQuantity, required totalCost, required deductFromTreasury}) {
                                                posBloc.add(RestockProductEvent(
                                                      productId: productId,
                                                      addedQuantity: addedQuantity,
                                                      totalCost: totalCost,
                                                      deductFromTreasury: deductFromTreasury,
                                                    ));
                                              },
                                            );
                                          },
                                        ),
                                        // Edit
                                        IconButton(
                                          icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.blue),
                                          tooltip: 'تعديل',
                                          onPressed: () {
                                            final posBloc = context.read<PosBloc>();
                                            AddProductDialog.show(
                                              context,
                                              productToEdit: product,
                                              onSave: (p) => _saveProduct(posBloc, p),
                                            );
                                          },
                                        ),
                                        // Delete
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
                                          tooltip: 'حذف',
                                          onPressed: () => _confirmDelete(context, product),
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
                  Text(title, style: TextStyle(fontSize: 11, color: Colors.grey.shade600), maxLines: 1),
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

  /// حفظ صنف مع انتظار النتيجة عشان الديالوج يعرض الرفض ويفضل مفتوح.
  Future<String?> _saveProduct(PosBloc bloc, Product product) {
    final completer = Completer<String?>();
    bloc.add(SaveProduct(product, onDone: completer.complete));
    return completer.future;
  }

  void _confirmDelete(BuildContext context, Product product) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الصنف'),
        content: Text('هل أنت متأكد من حذف الصنف "${product.name}"؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () {
              context.read<PosBloc>().add(DeleteProductEvent(product.id!));
              Navigator.pop(ctx);
            },
            child: const Text('تأكيد الحذف'),
          ),
        ],
      ),
    );
  }
}
