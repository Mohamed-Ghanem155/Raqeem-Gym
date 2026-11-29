import 'package:equatable/equatable.dart';

class Product extends Equatable {
  final int? id;
  final String? barcode;
  final String name;
  final String category;
  final double costPrice;
  final double sellingPrice;
  final int stockQuantity;
  final int minStockAlert;
  final String unit;
  final String createdAt;
  final int? branchId;

  const Product({
    this.id,
    this.barcode,
    required this.name,
    required this.category,
    required this.costPrice,
    required this.sellingPrice,
    required this.stockQuantity,
    this.minStockAlert = 5,
    this.unit = 'قطعة',
    required this.createdAt,
    this.branchId,
  });

  bool get isOutOfStock => stockQuantity <= 0;
  bool get isLowStock => stockQuantity > 0 && stockQuantity <= minStockAlert;
  double get profitMargin => sellingPrice - costPrice;
  double get totalStockCostValue => stockQuantity * costPrice;
  double get totalStockSellingValue => stockQuantity * sellingPrice;

  Product copyWith({
    int? id,
    String? barcode,
    String? name,
    String? category,
    double? costPrice,
    double? sellingPrice,
    int? stockQuantity,
    int? minStockAlert,
    String? unit,
    String? createdAt,
    int? branchId,
  }) {
    return Product(
      id: id ?? this.id,
      barcode: barcode ?? this.barcode,
      name: name ?? this.name,
      category: category ?? this.category,
      costPrice: costPrice ?? this.costPrice,
      sellingPrice: sellingPrice ?? this.sellingPrice,
      stockQuantity: stockQuantity ?? this.stockQuantity,
      minStockAlert: minStockAlert ?? this.minStockAlert,
      unit: unit ?? this.unit,
      createdAt: createdAt ?? this.createdAt,
      branchId: branchId ?? this.branchId,
    );
  }

  @override
  List<Object?> get props => [
        id,
        barcode,
        name,
        category,
        costPrice,
        sellingPrice,
        stockQuantity,
        minStockAlert,
        unit,
        createdAt,
        branchId,
      ];
}
