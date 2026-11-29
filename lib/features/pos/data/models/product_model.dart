import '../../domain/entities/product.dart';

class ProductModel extends Product {
  const ProductModel({
    super.id,
    super.barcode,
    required super.name,
    required super.category,
    required super.costPrice,
    required super.sellingPrice,
    required super.stockQuantity,
    super.minStockAlert = 5,
    super.unit = 'قطعة',
    required super.createdAt,
    super.branchId,
  });

  factory ProductModel.fromEntity(Product product) {
    return ProductModel(
      id: product.id,
      barcode: product.barcode,
      name: product.name,
      category: product.category,
      costPrice: product.costPrice,
      sellingPrice: product.sellingPrice,
      stockQuantity: product.stockQuantity,
      minStockAlert: product.minStockAlert,
      unit: product.unit,
      createdAt: product.createdAt,
      branchId: product.branchId,
    );
  }

  factory ProductModel.fromMap(Map<String, dynamic> map) {
    return ProductModel(
      id: map['id'] as int?,
      barcode: map['barcode'] as String?,
      name: map['name'] as String,
      category: map['category'] as String,
      costPrice: (map['costPrice'] as num).toDouble(),
      sellingPrice: (map['sellingPrice'] as num).toDouble(),
      stockQuantity: (map['stockQuantity'] as num).toInt(),
      minStockAlert: (map['minStockAlert'] as num?)?.toInt() ?? 5,
      unit: (map['unit'] as String?) ?? 'قطعة',
      createdAt: map['createdAt'] as String,
      branchId: map['branchId'] as int?,
    );
  }

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'barcode': barcode,
      'name': name,
      'category': category,
      'costPrice': costPrice,
      'sellingPrice': sellingPrice,
      'stockQuantity': stockQuantity,
      'minStockAlert': minStockAlert,
      'unit': unit,
      'createdAt': createdAt,
      'branchId': branchId,
    };
    if (id != null) {
      map['id'] = id;
    }
    return map;
  }
}
