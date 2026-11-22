import 'package:equatable/equatable.dart';

class PosMetrics extends Equatable {
  final double totalSalesRevenue;
  final double totalSalesCost;
  final double totalNetProfit;
  final int totalOrdersCount;
  final double totalInventoryCostValue;
  final double totalInventorySellingValue;
  final int lowStockItemsCount;
  final int outOfStockItemsCount;
  final int totalProductsCount;
  final double todaySales;
  final int todayOrdersCount;

  const PosMetrics({
    required this.totalSalesRevenue,
    required this.totalSalesCost,
    required this.totalNetProfit,
    required this.totalOrdersCount,
    required this.totalInventoryCostValue,
    required this.totalInventorySellingValue,
    required this.lowStockItemsCount,
    required this.outOfStockItemsCount,
    required this.totalProductsCount,
    required this.todaySales,
    required this.todayOrdersCount,
  });

  factory PosMetrics.empty() {
    return const PosMetrics(
      totalSalesRevenue: 0.0,
      totalSalesCost: 0.0,
      totalNetProfit: 0.0,
      totalOrdersCount: 0,
      totalInventoryCostValue: 0.0,
      totalInventorySellingValue: 0.0,
      lowStockItemsCount: 0,
      outOfStockItemsCount: 0,
      totalProductsCount: 0,
      todaySales: 0.0,
      todayOrdersCount: 0,
    );
  }

  @override
  List<Object?> get props => [
        totalSalesRevenue,
        totalSalesCost,
        totalNetProfit,
        totalOrdersCount,
        totalInventoryCostValue,
        totalInventorySellingValue,
        lowStockItemsCount,
        outOfStockItemsCount,
        totalProductsCount,
        todaySales,
        todayOrdersCount,
      ];
}
