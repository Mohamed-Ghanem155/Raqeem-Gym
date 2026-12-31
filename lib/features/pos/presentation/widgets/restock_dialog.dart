import 'package:flutter/material.dart';
import '../../domain/entities/product.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';

class RestockDialog extends StatefulWidget {
  final List<Product> products;
  final Product? initialProduct;
  final Function({
    required int productId,
    required int addedQuantity,
    required double totalCost,
    required bool deductFromTreasury,
  }) onRestock;

  const RestockDialog({
    super.key,
    required this.products,
    this.initialProduct,
    required this.onRestock,
  });

  static Future<void> show(
    BuildContext context, {
    required List<Product> products,
    Product? initialProduct,
    required Function({
      required int productId,
      required int addedQuantity,
      required double totalCost,
      required bool deductFromTreasury,
    }) onRestock,
  }) {
    return showDialog(
      context: context,
      builder: (ctx) => RestockDialog(
        products: products,
        initialProduct: initialProduct,
        onRestock: onRestock,
      ),
    );
  }

  @override
  State<RestockDialog> createState() => _RestockDialogState();
}

class _RestockDialogState extends State<RestockDialog> {
  final _formKey = GlobalKey<FormState>();

  Product? _selectedProduct;
  final TextEditingController _qtyController = TextEditingController(text: '12');
  final TextEditingController _costController = TextEditingController();
  bool _deductFromTreasury = true;

  @override
  void initState() {
    super.initState();
    if (widget.initialProduct != null) {
      _selectedProduct = widget.initialProduct;
    } else if (widget.products.isNotEmpty) {
      _selectedProduct = widget.products.first;
    }
    _recalcCost();
  }

  @override
  void dispose() {
    _qtyController.dispose();
    _costController.dispose();
    super.dispose();
  }

  void _recalcCost() {
    if (_selectedProduct != null) {
      final qty = int.tryParse(_qtyController.text.trim()) ?? 0;
      final total = qty * _selectedProduct!.costPrice;
      _costController.text = total.toStringAsFixed(2);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = sl<GymProfileService>().profile.currency;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 480),
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.inventory_rounded, color: AppTheme.primaryColor, size: 26),
                        SizedBox(width: 8),
                        Text(
                          'توريد بضاعة للمخزن 📦',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryColor,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Product Selector
                DropdownButtonFormField<Product>(
                  initialValue: _selectedProduct,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'اختر الصنف المراد توريده *',
                    prefixIcon: Icon(Icons.category_rounded),
                    isDense: true,
                  ),
                  items: widget.products
                      .map((p) => DropdownMenuItem(
                            value: p,
                            child: Text(
                              '${p.name} (رصيد حالي: ${p.stockQuantity} ${p.unit})',
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ))
                      .toList(),
                  onChanged: (p) {
                    setState(() {
                      _selectedProduct = p;
                      _recalcCost();
                    });
                  },
                  validator: (val) => val == null ? 'يرجى اختيار صنف' : null,
                ),
              const SizedBox(height: 12),

              // Quantity added
              TextFormField(
                controller: _qtyController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'الكمية المضافة للرصيد *',
                  suffixText: _selectedProduct?.unit ?? 'قطعة',
                  prefixIcon: const Icon(Icons.add_circle_outline_rounded),
                ),
                onChanged: (_) => _recalcCost(),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return 'مطلوب';
                  final n = int.tryParse(val);
                  if (n == null || n <= 0) return 'أدخل كمية صحيحة أكبر من الصفر';
                  return null;
                },
              ),
              const SizedBox(height: 12),

              // Total Cost
              TextFormField(
                controller: _costController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'إجمالي تكلفة الشراء *',
                  suffixText: currency,
                  prefixIcon: const Icon(Icons.money_off_rounded),
                  helperText: 'يتم احتسابها تلقائياً (الكمية × سعر تكلفة القطعة) ويمكن تعديلها',
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return 'مطلوب';
                  if (double.tryParse(val) == null) return 'رقم غير صحيح';
                  return null;
                },
              ),
              const SizedBox(height: 12),

              // Deduct from Treasury Checkbox
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: _deductFromTreasury ? Colors.green.shade50 : Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _deductFromTreasury ? Colors.green.shade200 : Colors.grey.shade300,
                  ),
                ),
                child: Material(
                  color: Colors.transparent,
                  child: CheckboxListTile(
                  title: const Text(
                    'خصم تكلفة الشراء من الخزينة العامة تلقائياً 💰',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  subtitle: const Text(
                    'تسجيل سند صرف تلقائي لضبط الإيرادات والأرباح الصافية بدقة',
                    style: TextStyle(fontSize: 11),
                  ),
                  value: _deductFromTreasury,
                  activeColor: AppTheme.primaryColor,
                  contentPadding: EdgeInsets.zero,
                  onChanged: (val) {
                    setState(() => _deductFromTreasury = val ?? true);
                  },
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('إلغاء'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.save_rounded),
                    label: const Text('تأكيد التوريد وتحديث الرصيد'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: _submit,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

  void _submit() {
    if (!_formKey.currentState!.validate() || _selectedProduct == null) return;

    final qty = int.tryParse(_qtyController.text.trim()) ?? 0;
    final cost = double.tryParse(_costController.text.trim()) ?? 0.0;

    widget.onRestock(
      productId: _selectedProduct!.id!,
      addedQuantity: qty,
      totalCost: cost,
      deductFromTreasury: _deductFromTreasury,
    );

    Navigator.pop(context);
  }
}
