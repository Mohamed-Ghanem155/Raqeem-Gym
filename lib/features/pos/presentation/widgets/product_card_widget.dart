import 'package:flutter/material.dart';
import '../../domain/entities/product.dart';
import '../../domain/pos_money.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';

class ProductCardWidget extends StatelessWidget {
  final Product product;
  final VoidCallback onAdd;

  const ProductCardWidget({
    super.key,
    required this.product,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final currency = sl<GymProfileService>().profile.currency;

    Color stockColor;
    Color stockTextColor;
    String stockText;
    if (product.isOutOfStock) {
      stockColor = Colors.red;
      stockTextColor = Colors.red.shade700;
      stockText = 'نفد المخزون';
    } else if (product.isLowStock) {
      stockColor = Colors.orange;
      stockTextColor = Colors.orange.shade900;
      stockText = 'متبقي ${product.stockQuantity} فقط';
    } else {
      stockColor = Colors.green;
      stockTextColor = Colors.green.shade800;
      stockText = 'متوفر ${product.stockQuantity}';
    }

    IconData categoryIcon = _getCategoryIcon(product.category);

    return InkWell(
      onTap: product.isOutOfStock ? null : onAdd,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: product.isOutOfStock
                ? Colors.red.shade200
                : (product.isLowStock ? Colors.orange.shade200 : Colors.grey.shade200),
            width: product.isLowStock || product.isOutOfStock ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top category badge and stock pill
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(categoryIcon, size: 12, color: AppTheme.primaryColor),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              product.category,
                              style: const TextStyle(
                                fontSize: 10.5,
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
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: stockColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: stockColor.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      stockText,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: stockTextColor,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              // Product Name and Barcode (Expanded to flex nicely)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      product.name,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                        height: 1.25,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (product.barcode != null && product.barcode!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'باركود: ${product.barcode}',
                        style: const TextStyle(fontSize: 10, color: AppTheme.textLightColor),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 6),

              // Price & Add Button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${PosMoney.format(product.sellingPrice)} $currency',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: AppTheme.primaryColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'لكل ${product.unit}',
                          style: const TextStyle(fontSize: 10, color: AppTheme.textLightColor),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Tooltip(
                    message: product.isOutOfStock ? 'نفد المخزون' : 'إضافة ${product.name} إلى السلة',
                    child: Semantics(
                      label: product.isOutOfStock ? 'نفد المخزون' : 'إضافة ${product.name} إلى السلة',
                      button: true,
                      child: ElevatedButton(
                        onPressed: product.isOutOfStock ? null : onAdd,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: product.isOutOfStock ? Colors.grey.shade300 : AppTheme.primaryColor,
                          foregroundColor: Colors.white,
                          shape: const CircleBorder(),
                          padding: const EdgeInsets.all(14),
                          minimumSize: const Size(48, 48),
                          elevation: product.isOutOfStock ? 0 : 2,
                        ),
                        child: Icon(
                          product.isOutOfStock ? Icons.block : Icons.add_shopping_cart_rounded,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'مشروبات':
        return Icons.local_drink_rounded;
      case 'مكملات وسكوبات':
        return Icons.fitness_center_rounded;
      case 'سناكس وصحي':
        return Icons.restaurant_rounded;
      case 'مستلزمات رياضية':
        return Icons.sports_gymnastics_rounded;
      default:
        return Icons.inventory_2_rounded;
    }
  }
}
