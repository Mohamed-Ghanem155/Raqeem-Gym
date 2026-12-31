import 'package:flutter/material.dart';
import '../../domain/entities/product.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';

class AddProductDialog extends StatefulWidget {
  final Product? productToEdit;

  /// بيحفظ ويرجع رسالة الخطأ العربية لو الحفظ اترفض (باركود مكرر مثلًا)،
  /// أو null لو اتحفظ. الديالوج يفضل مفتوح ويعرض الرسالة عند الرفض.
  final Future<String?> Function(Product) onSave;

  const AddProductDialog({
    super.key,
    this.productToEdit,
    required this.onSave,
  });

  static Future<void> show(
    BuildContext context, {
    Product? productToEdit,
    required Future<String?> Function(Product) onSave,
  }) {
    return showDialog(
      context: context,
      builder: (ctx) => AddProductDialog(
        productToEdit: productToEdit,
        onSave: onSave,
      ),
    );
  }

  @override
  State<AddProductDialog> createState() => _AddProductDialogState();
}

class _AddProductDialogState extends State<AddProductDialog> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _barcodeController;
  late TextEditingController _costPriceController;
  late TextEditingController _sellingPriceController;
  late TextEditingController _stockController;
  late TextEditingController _minAlertController;
  late TextEditingController _unitController;

  String _selectedCategory = 'مشروبات';
  String? _saveError;
  bool _isSaving = false;
  final List<String> _categories = [
    'مشروبات',
    'مكملات وسكوبات',
    'سناكس وصحي',
    'مستلزمات رياضية',
    'أخرى',
  ];

  @override
  void initState() {
    super.initState();
    final p = widget.productToEdit;
    _nameController = TextEditingController(text: p?.name ?? '');
    _barcodeController = TextEditingController(text: p?.barcode ?? '');
    _costPriceController = TextEditingController(text: p != null ? p.costPrice.toString() : '');
    _sellingPriceController = TextEditingController(text: p != null ? p.sellingPrice.toString() : '');
    _stockController = TextEditingController(text: p != null ? p.stockQuantity.toString() : '10');
    _minAlertController = TextEditingController(text: p != null ? p.minStockAlert.toString() : '5');
    _unitController = TextEditingController(text: p?.unit ?? 'قطعة');

    if (p != null && _categories.contains(p.category)) {
      _selectedCategory = p.category;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _barcodeController.dispose();
    _costPriceController.dispose();
    _sellingPriceController.dispose();
    _stockController.dispose();
    _minAlertController.dispose();
    _unitController.dispose();
    super.dispose();
  }

  void _generateRandomBarcode() {
    final code = '622${DateTime.now().millisecondsSinceEpoch.toString().substring(5)}';
    _barcodeController.text = code;
  }

  @override
  Widget build(BuildContext context) {
    final currency = sl<GymProfileService>().profile.currency;
    final isEditing = widget.productToEdit != null;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 520),
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Icon(
                          isEditing ? Icons.edit_note_rounded : Icons.add_box_rounded,
                          color: AppTheme.primaryColor,
                          size: 26,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            isEditing ? 'تعديل بيانات الصنف' : 'إضافة صنف جديد للبوفيه والمخزن',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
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
              const SizedBox(height: 16),
              if (_saveError != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.red.shade300),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline, color: Colors.red.shade700, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _saveError!,
                          style: TextStyle(color: Colors.red.shade800, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Product Name
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'اسم الصنف أو المكمل *',
                  hintText: 'مثال: مياه معدنية 600 مل أو بروتين بار',
                  prefixIcon: Icon(Icons.shopping_bag_outlined),
                ),
                validator: (val) => val == null || val.trim().isEmpty ? 'يرجى إدخال اسم الصنف' : null,
              ),
              const SizedBox(height: 12),

              // Category and Unit
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedCategory,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'التصنيف *',
                        prefixIcon: Icon(Icons.category_outlined),
                      ),
                      items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedCategory = val);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _unitController,
                      decoration: const InputDecoration(
                        labelText: 'الوحدة (قطعة / سكوب / علبة)',
                        prefixIcon: Icon(Icons.straighten_outlined),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Barcode with Generate Button
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _barcodeController,
                      decoration: const InputDecoration(
                        labelText: 'كود الباركود (اختياري)',
                        hintText: 'مسح الباركود أو تركه فارغاً',
                        prefixIcon: Icon(Icons.qr_code_scanner_rounded),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _generateRandomBarcode,
                    icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                    label: const Text('توليد كود'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                      backgroundColor: Colors.grey.shade100,
                      foregroundColor: Colors.black87,
                      elevation: 0,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Cost Price & Selling Price
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _costPriceController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'سعر الشراء *',
                        suffixText: currency,
                        prefixIcon: const Icon(Icons.money_off_rounded),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return 'مطلوب';
                        final cost = double.tryParse(val.trim());
                        if (cost == null || !cost.isFinite || cost < 0) {
                          return 'أدخل تكلفة صحيحة صفراً أو أكثر';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _sellingPriceController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'سعر البيع *',
                        suffixText: currency,
                        prefixIcon: const Icon(Icons.attach_money_rounded),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return 'اكتب سعر البيع';
                        final selling = double.tryParse(val.trim());
                        if (selling == null || !selling.isFinite || selling <= 0) {
                          return 'أكبر من صفر';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Stock & Min Stock Alert
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _stockController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'الكمية الحالية في المخزن *',
                        prefixIcon: Icon(Icons.inventory_2_outlined),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return 'مطلوب';
                        final stock = int.tryParse(val.trim());
                        if (stock == null || stock < 0) {
                          return 'أدخل كمية صحيحة صفراً أو أكثر';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _minAlertController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'حد تنبيه النواقص',
                        prefixIcon: Icon(Icons.warning_amber_rounded),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return null;
                        final alert = int.tryParse(val.trim());
                        if (alert == null || alert < 0) {
                          return 'مينفعش يبقى بالسالب';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Action buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('إلغاء'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.check_circle_rounded),
                    label: Text(isEditing ? 'حفظ التعديلات' : 'إضافة الصنف'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: _isSaving ? null : _save,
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

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final cost = double.tryParse(_costPriceController.text.trim()) ?? 0.0;
    final sell = double.tryParse(_sellingPriceController.text.trim()) ?? 0.0;
    final stock = int.tryParse(_stockController.text.trim()) ?? 0;
    final minAlert = int.tryParse(_minAlertController.text.trim()) ?? 5;
    final nowStr = DateTime.now().toIso8601String();

    final product = Product(
      id: widget.productToEdit?.id,
      name: _nameController.text.trim(),
      barcode: _barcodeController.text.trim().isEmpty ? null : _barcodeController.text.trim(),
      category: _selectedCategory,
      costPrice: cost,
      sellingPrice: sell,
      stockQuantity: stock,
      minStockAlert: minAlert,
      unit: _unitController.text.trim().isEmpty ? 'قطعة' : _unitController.text.trim(),
      createdAt: widget.productToEdit?.createdAt ?? nowStr,
    );

    setState(() {
      _isSaving = true;
      _saveError = null;
    });
    final error = await widget.onSave(product);
    if (!mounted) return;
    if (error != null) {
      // الرفض يبان جوه الديالوج ويفضل مفتوح عشان يتصلح (باركود مكرر مثلًا).
      setState(() {
        _isSaving = false;
        _saveError = error;
      });
      return;
    }
    Navigator.pop(context);
  }
}
