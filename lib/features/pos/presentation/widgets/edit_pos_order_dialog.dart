import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/pos_order.dart';
import '../../domain/entities/pos_order_item.dart';
import '../../domain/pos_money.dart';
import 'package:gym/core/utils/platform_utils.dart';

/// حوار تعديل فاتورة POS صادرة: تعديل الكميات/الأصناف مع تسوية المخزون والخزينة.
class EditPosOrderDialog extends StatefulWidget {
  final PosOrder order;

  const EditPosOrderDialog({super.key, required this.order});

  /// يعرض الحوار ويعيد الفاتورة المعدّلة وهل الكاشير أكّد تحصيل فرق
  /// الزيادة دلوقتي، أو null إذا أُلغي.
  static Future<({PosOrder order, bool collectDifference})?> show(
      BuildContext context, PosOrder order) {
    return showDialog<({PosOrder order, bool collectDifference})>(
      context: context,
      barrierDismissible: false,
      builder: (_) => EditPosOrderDialog(order: order),
    );
  }

  @override
  State<EditPosOrderDialog> createState() => _EditPosOrderDialogState();
}

class _EditPosOrderDialogState extends State<EditPosOrderDialog> {
  final List<PosOrderItem> _items = [];
  final _searchController = TextEditingController();
  List<Map<String, Object?>> _products = [];
  bool _isLoading = true;
  bool _isSaving = false;
  bool _collectDifference = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final i in widget.order.items) {
      _items.add(i);
    }
    _loadProducts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadProducts({String? query}) async {
    setState(() => _isLoading = true);
    try {
      final db = sl<Database>();
      final where = (query == null || query.trim().isEmpty)
          ? null
          : '(name LIKE ? OR barcode LIKE ?)';
      final args = (query == null || query.trim().isEmpty)
          ? null
          : ['%$query%', '%$query%'];

      final rows = await db.query(
        'pos_products',
        where: where,
        whereArgs: args,
        orderBy: 'name ASC',
        limit: 60,
      );
      if (!mounted) return;
      setState(() {
        _products = rows;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'تعذّر تحميل المنتجات: $e';
      });
    }
  }

  void _addProduct(Map<String, Object?> p) {
    final productId = (p['id'] as num).toInt();
    final existingIndex = _items.indexWhere((i) => i.productId == productId);
    if (existingIndex >= 0) {
      final current = _items[existingIndex];
      final updated = current.copyWith(quantity: current.quantity + 1);
      _items[existingIndex] = updated.copyWith(
        subtotal: updated.unitPrice * updated.quantity,
      );
    } else {
      final price = (p['sellingPrice'] as num?)?.toDouble() ?? 0;
      final cost = (p['costPrice'] as num?)?.toDouble() ?? 0;
      _items.add(PosOrderItem(
        productId: productId,
        productName: '${p['name'] ?? ''}',
        quantity: 1,
        unitPrice: price,
        unitCost: cost,
        subtotal: price,
      ));
    }
    setState(() {});
  }

  void _changeQuantity(int index, int delta) {
    final item = _items[index];
    final newQty = item.quantity + delta;
    if (newQty <= 0) {
      _items.removeAt(index);
    } else {
      _items[index] = item.copyWith(
        quantity: newQty,
        subtotal: item.unitPrice * newQty,
      );
    }
    setState(() {});
  }

  double get _subtotal =>
      PosMoney.round(_items.fold(0.0, (sum, i) => sum + i.subtotal));
  double get _totalCost =>
      PosMoney.round(_items.fold(0.0, (sum, i) => sum + i.totalCost));

  /// الخصم الأصلي زي ما هو، ويتقصّ بس لو الإجمالي الجديد بقى أصغر منه.
  double get _effectiveDiscount => PosMoney.round(
      widget.order.discount > _subtotal ? _subtotal : widget.order.discount);
  double get _netTotal => PosMoney.round(_subtotal - _effectiveDiscount);

  /// الفرق بين الصافي الجديد واللي العميل دفعه فعلًا قبل كده.
  /// موجب = باقي على العميل، سالب = رد ليه.
  double get _difference =>
      PosMoney.round(_netTotal - widget.order.paidAmount);

  Future<void> _save() async {
    if (_items.isEmpty) {
      setState(() => _error = 'لا يمكن حفظ فاتورة بدون أصناف — استخدم زر الإلغاء (مرتجع) بدلاً من ذلك');
      return;
    }
    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      // المدفوع الحقيقي ما بيتغيّرش بالتعديل نفسه؛ مصدر البيانات بيحسبه
      // من الفاتورة المسجلة. التحصيل قرار صريح من الكاشير بالتعليم.
      final updated = widget.order.copyWith(
        totalAmount: _subtotal,
        totalCost: _totalCost,
        discount: _effectiveDiscount,
        items: _items,
      );
      if (!mounted) return;
      Navigator.of(context).pop((
        order: updated,
        collectDifference: _collectDifference && _difference > 0.001,
      ));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = sl<GymProfileService>().profile.currency;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 860),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.9,
          maxWidth: 860,
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.edit_note_rounded, color: AppTheme.accentColor, size: 26),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'تعديل الفاتورة ${widget.order.orderNumber}',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'تعديل الأصناف والكميات بسعر وقت البيع — الفرق يبقى باقي على العميل أو رد ليه، ومفيش حاجة بتتسجل في الخزينة من غير ما تعلّم',
                        style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (_error != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),

            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // المنتجات المتاحة
                  Expanded(
                    flex: 3,
                    child: Column(
                      children: [
                        TextField(
                          controller: _searchController,
                          onChanged: (v) => _loadProducts(query: v),
                          decoration: const InputDecoration(
                            hintText: 'ابحث عن منتج...',
                            prefixIcon: Icon(Icons.search),
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: _isLoading
                              ? const Center(child: CircularProgressIndicator())
                              : _products.isEmpty
                                  ? const Center(child: Text('لا توجد منتجات'))
                                  : GridView.builder(
                                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                                        maxCrossAxisExtent: 210,
                                        mainAxisExtent: 74,
                                        crossAxisSpacing: 8,
                                        mainAxisSpacing: 8,
                                      ),
                                      itemCount: _products.length,
                                      itemBuilder: (context, index) {
                                        final p = _products[index];
                                        final price = (p['sellingPrice'] as num?)?.toDouble() ?? 0;
                                        final stock = (p['stockQuantity'] as num?)?.toInt() ?? 0;
                                        return InkWell(
                                          onTap: () => _addProduct(p),
                                          borderRadius: BorderRadius.circular(10),
                                          child: Container(
                                            padding: const EdgeInsets.all(8),
                                            decoration: BoxDecoration(
                                              color: Colors.white,
                                              borderRadius: BorderRadius.circular(10),
                                              border: Border.all(color: Colors.grey.shade200),
                                            ),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Text(
                                                  '${p['name'] ?? ''}',
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                      fontSize: 12, fontWeight: FontWeight.w600),
                                                ),
                                                Row(
                                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                  children: [
                                                    Text(
                                                      '${PosMoney.format(price)} $currency',
                                                      style: const TextStyle(
                                                          fontSize: 12,
                                                          fontWeight: FontWeight.bold,
                                                          color: AppTheme.primaryColor),
                                                    ),
                                                    Text(
                                                      'متاح: $stock',
                                                      style: TextStyle(
                                                          fontSize: 10, color: Colors.grey.shade600),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 16),

                  // أصناف الفاتورة
                  Expanded(
                    flex: 2,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('أصناف الفاتورة',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          const SizedBox(height: 8),
                          Expanded(
                            child: _items.isEmpty
                                ? const Center(
                                    child: Text('لا توجد أصناف — أضف منتجات من القائمة',
                                        style: TextStyle(fontSize: 12, color: Colors.grey)),
                                  )
                                : ListView.separated(
                                    itemCount: _items.length,
                                    separatorBuilder: (_, __) => const Divider(height: 1),
                                    itemBuilder: (context, index) {
                                      final item = _items[index];
                                      return Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(item.productName,
                                                    style: const TextStyle(
                                                        fontSize: 12.5, fontWeight: FontWeight.w600)),
                                                Text(
                                                  '${PosMoney.format(item.unitPrice)} $currency × ${item.quantity}',
                                                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                                                ),
                                              ],
                                            ),
                                          ),
                                          IconButton(
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                                            iconSize: 16,
                                            icon: const Icon(Icons.remove_circle_outline),
                                            onPressed: () => _changeQuantity(index, -1),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 6),
                                            child: Text('${item.quantity}',
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.bold, fontSize: 13)),
                                          ),
                                          IconButton(
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                                            iconSize: 16,
                                            icon: const Icon(Icons.add_circle_outline),
                                            onPressed: () => _changeQuantity(index, 1),
                                          ),
                                          SizedBox(
                                            width: 62,
                                            child: Text(
                                              PosMoney.format(item.subtotal),
                                              textAlign: TextAlign.end,
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.bold, fontSize: 12),
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                          ),
                          const Divider(height: 16),
                          _totalRow('الإجمالي', _subtotal, currency),
                          if (widget.order.discount > 0)
                            _totalRow(
                              _effectiveDiscount < widget.order.discount
                                  ? 'الخصم الأصلي (اتقصّ عشان الإجمالي قلّ)'
                                  : 'الخصم الأصلي',
                              -_effectiveDiscount,
                              currency,
                            ),
                          _totalRow('الصافي بعد التعديل', _netTotal, currency,
                              bold: true),
                          _totalRow('العميل دفع قبل كده', widget.order.paidAmount,
                              currency),
                          const SizedBox(height: 8),
                          _buildSettlementBox(currency),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),
            Row(
              children: [
                if (_isSaving) const CircularProgressIndicator(strokeWidth: 2),
                const Spacer(),
                OutlinedButton(
                  onPressed: _isSaving ? null : () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('إلغاء'),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: _isSaving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.save_rounded),
                  label: const Text('حفظ التعديل وتسوية المخزون'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// معاينة التسوية قبل الحفظ: الكاشير شايف الفرق رايح فين بالظبط.
  Widget _buildSettlementBox(String currency) {
    final diff = _difference;
    if (diff.abs() <= 0.001) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.green.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.green.shade200),
        ),
        child: const Text('مفيش فرق فلوس — الفاتورة زي ما هي في السداد ✓',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
      );
    }
    if (diff < 0) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.red.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.red.shade200),
        ),
        child: Text(
          'لازم يرجع للعميل ${PosMoney.format(-diff)} $currency — '
          'هيتسجل رد في الخزينة لما تحفظ، اديله الفلوس',
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.red.shade800),
        ),
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'العميل عليه باقي ${PosMoney.format(diff)} $currency بعد التعديل',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.orange.shade900),
          ),
          Material(
            type: MaterialType.transparency,
            child: CheckboxListTile(
            value: _collectDifference,
            onChanged: (v) => setState(() => _collectDifference = v ?? false),
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('العميل دفع الباقي دلوقتي',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
            subtitle: const Text(
                'لو علّمتها هيتسجل تحصيل في الخزينة، لو لأ هيبقى دين على الفاتورة يتحصّل من الفواتير',
                style: TextStyle(fontSize: 11)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _totalRow(String label, double value, String currency, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: bold ? FontWeight.bold : FontWeight.normal,
                  color: Colors.black87)),
          Text(
            '${value.toStringAsFixed(2)} $currency',
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: bold ? FontWeight.bold : FontWeight.w600,
                color: bold ? AppTheme.primaryColor : Colors.black87),
          ),
        ],
      ),
    );
  }
}
