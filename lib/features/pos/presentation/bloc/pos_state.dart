import 'package:equatable/equatable.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/pos_order.dart';
import '../../domain/entities/pos_order_item.dart';
import '../../domain/entities/pos_metrics.dart';

class PosState extends Equatable {
  final bool isLoading;
  final bool isCheckingOut;
  final List<Product> products;
  final List<Product> allProducts;
  final String selectedCategory;
  final String searchQuery;
  final List<PosOrderItem> cartItems;
  final double discount;
  final int? selectedMemberId;
  final String selectedCustomerName;
  final String? selectedCustomerPhone;
  final List<PosOrder> orders;
  final PosMetrics metrics;
  final PosOrder? lastCompletedOrder;
  final String? errorMessage;
  final String? successMessage;

  const PosState({
    this.isLoading = false,
    this.isCheckingOut = false,
    this.products = const [],
    this.allProducts = const [],
    this.selectedCategory = 'الكل',
    this.searchQuery = '',
    this.cartItems = const [],
    this.discount = 0.0,
    this.selectedMemberId,
    this.selectedCustomerName = 'عميل زائر',
    this.selectedCustomerPhone,
    this.orders = const [],
    required this.metrics,
    this.lastCompletedOrder,
    this.errorMessage,
    this.successMessage,
  });

  factory PosState.initial() {
    return PosState(
      metrics: PosMetrics.empty(),
    );
  }

  double get cartSubtotal =>
      cartItems.fold(0.0, (sum, item) => sum + item.subtotal);

  double get cartTotalCost =>
      cartItems.fold(0.0, (sum, item) => sum + item.totalCost);

  double get cartNetTotal =>
      (cartSubtotal - discount).clamp(0.0, 999999999.0);

  int get cartTotalQuantity =>
      cartItems.fold(0, (sum, item) => sum + item.quantity);

  PosState copyWith({
    bool? isLoading,
    bool? isCheckingOut,
    List<Product>? products,
    List<Product>? allProducts,
    String? selectedCategory,
    String? searchQuery,
    List<PosOrderItem>? cartItems,
    double? discount,
    int? selectedMemberId,
    bool clearSelectedMember = false,
    String? selectedCustomerName,
    String? selectedCustomerPhone,
    bool clearCustomerPhone = false,
    List<PosOrder>? orders,
    PosMetrics? metrics,
    PosOrder? lastCompletedOrder,
    bool clearLastCompletedOrder = false,
    String? errorMessage,
    bool clearError = false,
    String? successMessage,
    bool clearSuccess = false,
  }) {
    return PosState(
      isLoading: isLoading ?? this.isLoading,
      isCheckingOut: isCheckingOut ?? this.isCheckingOut,
      products: products ?? this.products,
      allProducts: allProducts ?? this.allProducts,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      searchQuery: searchQuery ?? this.searchQuery,
      cartItems: cartItems ?? this.cartItems,
      discount: discount ?? this.discount,
      selectedMemberId: clearSelectedMember ? null : (selectedMemberId ?? this.selectedMemberId),
      selectedCustomerName: selectedCustomerName ?? this.selectedCustomerName,
      selectedCustomerPhone: clearCustomerPhone ? null : (selectedCustomerPhone ?? this.selectedCustomerPhone),
      orders: orders ?? this.orders,
      metrics: metrics ?? this.metrics,
      lastCompletedOrder: clearLastCompletedOrder ? null : (lastCompletedOrder ?? this.lastCompletedOrder),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      successMessage: clearSuccess ? null : (successMessage ?? this.successMessage),
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        isCheckingOut,
        products,
        allProducts,
        selectedCategory,
        searchQuery,
        cartItems,
        discount,
        selectedMemberId,
        selectedCustomerName,
        selectedCustomerPhone,
        orders,
        metrics,
        lastCompletedOrder,
        errorMessage,
        successMessage,
      ];
}
