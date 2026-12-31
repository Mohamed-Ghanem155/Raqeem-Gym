import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../domain/pos_money.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/pos_order.dart';
import '../../domain/entities/pos_order_item.dart';
import '../../domain/repositories/pos_repository.dart';
import 'pos_event.dart';
import 'pos_state.dart';

class PosBloc extends Bloc<PosEvent, PosState> {
  final PosRepository posRepository;

  PosBloc({required this.posRepository}) : super(PosState.initial()) {
    on<LoadPosData>(_onLoadPosData);
    on<FilterByCategory>(_onFilterByCategory);
    on<SearchProducts>(_onSearchProducts);
    on<ScanBarcode>(_onScanBarcode);
    on<AddToCart>(_onAddToCart);
    on<RemoveFromCart>(_onRemoveFromCart);
    on<UpdateCartQuantity>(_onUpdateCartQuantity);
    on<ClearCart>(_onClearCart);
    on<SetDiscount>(_onSetDiscount);
    on<SelectCustomer>(_onSelectCustomer);
    on<CheckoutOrder>(_onCheckoutOrder);
    on<SaveProduct>(_onSaveProduct);
    on<DeleteProductEvent>(_onDeleteProduct);
    on<RestockProductEvent>(_onRestockProduct);
    on<FilterOrdersEvent>(_onFilterOrders);
    on<VoidOrderEvent>(_onVoidOrder);
    on<UpdateOrderEvent>(_onUpdateOrder);
    on<CollectRemainingEvent>(_onCollectRemaining);
  }

  Future<void> _onUpdateOrder(UpdateOrderEvent event, Emitter<PosState> emit) async {
    emit(state.copyWith(isCheckingOut: true, clearError: true, clearSuccess: true));

    final res = await posRepository.updateOrder(event.order);

    PosState? errorState;
    PosOrder? savedOrder;
    res.fold(
      (failure) => errorState = state.copyWith(
        isCheckingOut: false,
        errorMessage: failure.message,
        clearSuccess: true,
      ),
      (updated) => savedOrder = updated,
    );

    if (errorState != null) {
      emit(errorState!);
      return;
    }
    var updatedOrder = savedOrder!;
    var moneyNote = '';
    final refund = PosMoney.round(event.order.paidAmount - updatedOrder.paidAmount);
    if (refund > 0.001) {
      moneyNote = ' — ردّينا للعميل ${PosMoney.format(refund)} واتسجلت في الخزينة';
    } else if (updatedOrder.remainingAmount > 0.001) {
      if (event.collectDifference && updatedOrder.id != null) {
        // الكاشير أكّد إن العميل دفع الفرق دلوقتي: تحصيل صريح منفصل.
        final collectRes = await posRepository.collectRemaining(
          orderId: updatedOrder.id!,
          amount: updatedOrder.remainingAmount,
          paymentMethod: updatedOrder.paymentMethod,
        );
        String? collectError;
        collectRes.fold(
          (failure) => collectError = failure.message,
          (collected) => updatedOrder = collected,
        );
        moneyNote = collectError == null
            ? ' — العميل دفع الباقي واتسجل تحصيله في الخزينة'
            : ' — التعديل اتحفظ بس تحصيل الباقي فشل: $collectError';
      } else {
        moneyNote =
            ' — العميل عليه باقي ${PosMoney.format(updatedOrder.remainingAmount)} هيبان في الفواتير للتحصيل';
      }
    }

    final productsRes = await posRepository.getProducts();
    final metricsRes = await posRepository.getPosMetrics();
    final ordersRes = await posRepository.getOrders();

    final allProducts = productsRes.getOrElse(() => state.allProducts);
    final filtered = _applyFilters(allProducts, state.selectedCategory, state.searchQuery);
    final metrics = metricsRes.getOrElse(() => state.metrics);
    final orders = ordersRes.getOrElse(() => state.orders);

    emit(state.copyWith(
      isCheckingOut: false,
      allProducts: allProducts,
      products: filtered,
      orders: orders,
      metrics: metrics,
      clearError: true,
      successMessage:
          'تم تعديل الفاتورة رقم ${updatedOrder.orderNumber} وتسوية المخزون$moneyNote ✅',
    ));
  }

  Future<void> _onCollectRemaining(
      CollectRemainingEvent event, Emitter<PosState> emit) async {
    if (!event.amount.isFinite || event.amount <= 0 || !PosMoney.isExact(event.amount)) {
      emit(state.copyWith(
        errorMessage: 'اكتب مبلغ التحصيل رقم صح بالقرش، أكبر من صفر',
        clearSuccess: true,
      ));
      return;
    }
    emit(state.copyWith(isCheckingOut: true, clearError: true, clearSuccess: true));
    final res = await posRepository.collectRemaining(
      orderId: event.orderId,
      amount: event.amount,
      paymentMethod: event.paymentMethod,
    );
    PosState? errorState;
    PosOrder? collected;
    res.fold(
      (failure) => errorState = state.copyWith(
        isCheckingOut: false,
        errorMessage: failure.message,
        clearSuccess: true,
      ),
      (order) => collected = order,
    );
    if (errorState != null) {
      emit(errorState!);
      return;
    }
    final order = collected!;
    final ordersRes = await posRepository.getOrders();
    final metricsRes = await posRepository.getPosMetrics();
    emit(state.copyWith(
      isCheckingOut: false,
      orders: ordersRes.getOrElse(() => state.orders),
      metrics: metricsRes.getOrElse(() => state.metrics),
      clearError: true,
      successMessage: order.remainingAmount > 0.001
          ? 'تم تحصيل ${PosMoney.format(event.amount)} من فاتورة ${order.orderNumber} — لسه باقي على العميل ${PosMoney.format(order.remainingAmount)} ✅'
          : 'تم تحصيل ${PosMoney.format(event.amount)} وفاتورة ${order.orderNumber} بقت مسددة بالكامل ✅',
    ));
  }

  Future<void> _onVoidOrder(VoidOrderEvent event, Emitter<PosState> emit) async {
    emit(state.copyWith(isLoading: true, clearError: true, clearSuccess: true));

    final res = await posRepository.voidOrder(event.orderId, reason: event.reason);

    res.fold(
      (failure) => emit(state.copyWith(isLoading: false, errorMessage: failure.message, clearSuccess: true)),
      (_) {
        emit(state.copyWith(
          isLoading: false,
          clearError: true,
          successMessage: 'تم إلغاء الفاتورة وإرجاع الأصناف للمخزون وتقييد المرتجع في الخزينة ✅',
        ));
        add(LoadPosData());
      },
    );
  }

  Future<void> _onLoadPosData(LoadPosData event, Emitter<PosState> emit) async {
    emit(state.copyWith(isLoading: true, clearError: true, clearSuccess: true));

    final productsResult = await posRepository.getProducts();
    final ordersResult = await posRepository.getOrders();
    final metricsResult = await posRepository.getPosMetrics();

    productsResult.fold(
      (failure) => emit(state.copyWith(
        isLoading: false,
        errorMessage: failure.message,
        clearSuccess: true,
      )),
      (allProducts) {
        final filtered = _applyFilters(allProducts, state.selectedCategory, state.searchQuery);
        final orders = ordersResult.getOrElse(() => []);
        final metrics = metricsResult.getOrElse(() => state.metrics);

        emit(state.copyWith(
          isLoading: false,
          allProducts: allProducts,
          products: filtered,
          orders: orders,
          metrics: metrics,
        ));
      },
    );
  }

  void _onFilterByCategory(FilterByCategory event, Emitter<PosState> emit) {
    final filtered = _applyFilters(state.allProducts, event.category, state.searchQuery);
    emit(state.copyWith(
      selectedCategory: event.category,
      products: filtered,
      clearError: true,
      clearSuccess: true,
    ));
  }

  void _onSearchProducts(SearchProducts event, Emitter<PosState> emit) {
    final filtered = _applyFilters(state.allProducts, state.selectedCategory, event.query);
    emit(state.copyWith(
      searchQuery: event.query,
      products: filtered,
      clearError: true,
      clearSuccess: true,
    ));
  }

  void _onScanBarcode(ScanBarcode event, Emitter<PosState> emit) {
    final code = event.barcode.trim();
    if (code.isEmpty) return;

    final match = state.allProducts.where((p) => p.barcode?.trim() == code).toList();
    if (match.isEmpty) {
      emit(state.copyWith(
        errorMessage: 'لم يتم العثور على صنف بالباركود: $code',
        clearSuccess: true,
      ));
      return;
    }

    final product = match.first;
    if (product.isOutOfStock) {
      emit(state.copyWith(
        errorMessage: 'الصنف "${product.name}" نفد من المخزون تماماً!',
        clearSuccess: true,
      ));
      return;
    }

    add(AddToCart(product));
  }

  void _onAddToCart(AddToCart event, Emitter<PosState> emit) {
    final product = event.product;
    if (product.id == null) return;

    if (product.isOutOfStock) {
      emit(state.copyWith(
        errorMessage: 'الصنف "${product.name}" غير متوفر في المخزون!',
        clearSuccess: true,
      ));
      return;
    }

    final existingIndex = state.cartItems.indexWhere((i) => i.productId == product.id);
    final updatedList = List<PosOrderItem>.from(state.cartItems);

    if (existingIndex >= 0) {
      final existingItem = updatedList[existingIndex];
      if (existingItem.quantity + 1 > product.stockQuantity) {
        emit(state.copyWith(
          errorMessage: 'لا يمكن إضافة المزيد: المخزون المتاح من "${product.name}" هو ${product.stockQuantity} فقط.',
          clearSuccess: true,
        ));
        return;
      }
      final newQty = existingItem.quantity + 1;
      updatedList[existingIndex] = existingItem.copyWith(
        quantity: newQty,
        subtotal: newQty * existingItem.unitPrice,
      );
    } else {
      updatedList.add(PosOrderItem(
        productId: product.id!,
        productName: product.name,
        quantity: 1,
        unitPrice: product.sellingPrice,
        unitCost: product.costPrice,
        subtotal: product.sellingPrice,
      ));
    }

    emit(state.copyWith(
      cartItems: updatedList,
      clearError: true,
      clearSuccess: true,
    ));
  }

  void _onRemoveFromCart(RemoveFromCart event, Emitter<PosState> emit) {
    final updatedList = state.cartItems.where((i) => i.productId != event.productId).toList();
    emit(state.copyWith(
      cartItems: updatedList,
      discount: updatedList.isEmpty ? 0.0 : state.discount,
      clearError: true,
      clearSuccess: true,
    ));
  }

  void _onUpdateCartQuantity(UpdateCartQuantity event, Emitter<PosState> emit) {
    final index = state.cartItems.indexWhere((i) => i.productId == event.productId);
    if (index < 0) return;

    final item = state.cartItems[index];
    final newQty = item.quantity + event.delta;

    final updatedList = List<PosOrderItem>.from(state.cartItems);

    if (newQty <= 0) {
      updatedList.removeAt(index);
    } else {
      final product = state.allProducts.firstWhere(
        (p) => p.id == event.productId,
        orElse: () => Product(name: '', category: '', costPrice: 0, sellingPrice: 0, stockQuantity: 9999, createdAt: ''),
      );

      if (newQty > product.stockQuantity) {
        emit(state.copyWith(
          errorMessage: 'الكمية المطلوبة ($newQty) تتجاوز رصيد المخزون (${product.stockQuantity})!',
          clearSuccess: true,
        ));
        return;
      }

      updatedList[index] = item.copyWith(
        quantity: newQty,
        subtotal: newQty * item.unitPrice,
      );
    }

    emit(state.copyWith(
      cartItems: updatedList,
      discount: updatedList.isEmpty ? 0.0 : state.discount,
      clearError: true,
      clearSuccess: true,
    ));
  }

  void _onClearCart(ClearCart event, Emitter<PosState> emit) {
    emit(state.copyWith(
      cartItems: const [],
      discount: 0.0,
      selectedCustomerName: 'عميل زائر',
      clearSelectedMember: true,
      clearCustomerPhone: true,
      clearError: true,
      clearSuccess: true,
    ));
  }

  void _onSetDiscount(SetDiscount event, Emitter<PosState> emit) {
    if (!event.discount.isFinite || event.discount < 0 || !PosMoney.isExact(event.discount)) {
      emit(state.copyWith(
        errorMessage: 'قيمة الخصم مش مظبوطة — اكتبها رقم صح بالقرش',
        clearSuccess: true,
      ));
      return;
    }
    if (event.discount > state.cartSubtotal + 0.001) {
      emit(state.copyWith(
        errorMessage:
            'الخصم أكبر من إجمالي الفاتورة (${PosMoney.format(state.cartSubtotal)})',
        clearSuccess: true,
      ));
      return;
    }
    emit(state.copyWith(
        discount: PosMoney.round(event.discount),
        clearError: true,
        clearSuccess: true));
  }

  void _onSelectCustomer(SelectCustomer event, Emitter<PosState> emit) {
    emit(state.copyWith(
      selectedMemberId: event.memberId,
      clearSelectedMember: event.memberId == null,
      selectedCustomerName: event.name,
      selectedCustomerPhone: event.phone,
      clearCustomerPhone: event.phone == null,
      clearError: true,
      clearSuccess: true,
    ));
  }

  Future<void> _onCheckoutOrder(CheckoutOrder event, Emitter<PosState> emit) async {
    if (state.cartItems.isEmpty) {
      emit(state.copyWith(errorMessage: 'السلة فارغة، يرجى إضافة أصناف أولاً', clearSuccess: true));
      return;
    }

    // المدفوع الغلط يوقف البيع برسالة واضحة — عمره ما يتحول سداد كامل.
    // الفارغ (null) معناه المعلن في الواجهة: العميل دفع الصافي كله.
    final netTotal = PosMoney.round(state.cartNetTotal);
    final enteredPaid = event.paidAmount;
    if (enteredPaid != null &&
        (!enteredPaid.isFinite || enteredPaid < 0 || !PosMoney.isExact(enteredPaid))) {
      emit(state.copyWith(
        errorMessage:
            'المبلغ المدفوع مش مظبوط — اكتبه رقم صح بالقرش، أو سيبه فاضي لو العميل دفع الصافي كله',
        clearSuccess: true,
      ));
      return;
    }
    if (state.discount > state.cartSubtotal + 0.001) {
      emit(state.copyWith(
        errorMessage: 'الخصم أكبر من إجمالي الفاتورة — عدّل الخصم الأول',
        clearSuccess: true,
      ));
      return;
    }
    if (enteredPaid != null &&
        event.paymentMethod != 'نقدي' &&
        enteredPaid > netTotal + 0.001) {
      emit(state.copyWith(
        errorMessage:
            'الدفع بـ${event.paymentMethod} لازم يكون قد الصافي بالظبط (${PosMoney.format(netTotal)}) — مفيش باقي يرجع',
        clearSuccess: true,
      ));
      return;
    }
    final changeDue = (enteredPaid != null && enteredPaid > netTotal)
        ? PosMoney.round(enteredPaid - netTotal)
        : 0.0;

    emit(state.copyWith(isCheckingOut: true, clearError: true, clearSuccess: true));

    final now = DateTime.now();
    final dateStr = DateFormat('yyyy-MM-dd').format(now);
    final timeStr = DateFormat('HH:mm:ss').format(now);
    final orderNumber = 'POS-${DateFormat('yyMMdd').format(now)}-${(now.millisecondsSinceEpoch % 10000).toString().padLeft(4, '0')}';

    final order = PosOrder(
      orderNumber: orderNumber,
      memberId: state.selectedMemberId,
      customerName: state.selectedCustomerName,
      totalAmount: state.cartSubtotal,
      totalCost: state.cartTotalCost,
      discount: state.discount,
      paidAmount: event.paidAmount ?? state.cartNetTotal,
      paymentMethod: event.paymentMethod,
      date: dateStr,
      time: timeStr,
      notes: event.notes,
      items: state.cartItems,
    );

    final result = await posRepository.createOrder(order);

    PosState? errorState;
    PosOrder? savedOrder;
    result.fold(
      (failure) => errorState = state.copyWith(
        isCheckingOut: false,
        errorMessage: failure.message,
        clearSuccess: true,
      ),
      (order) => savedOrder = order,
    );

    if (errorState != null) {
      emit(errorState!);
      return;
    }
    final completedOrder = savedOrder!;

    // Reload products and metrics to reflect new stock and revenue
    final productsRes = await posRepository.getProducts();
    final metricsRes = await posRepository.getPosMetrics();
    final ordersRes = await posRepository.getOrders();

    final allProducts = productsRes.getOrElse(() => state.allProducts);
    final filtered = _applyFilters(allProducts, state.selectedCategory, state.searchQuery);
    final metrics = metricsRes.getOrElse(() => state.metrics);
    final orders = ordersRes.getOrElse(() => [completedOrder, ...state.orders]);

    emit(state.copyWith(
      isCheckingOut: false,
      cartItems: const [],
      discount: 0.0,
      selectedCustomerName: 'عميل زائر',
      clearSelectedMember: true,
      clearCustomerPhone: true,
      allProducts: allProducts,
      products: filtered,
      orders: orders,
      metrics: metrics,
      lastCompletedOrder: completedOrder,
      clearError: true,
      successMessage: 'تم إتمام عملية البيع رقم ${completedOrder.orderNumber} بنجاح! 💰'
          '${changeDue > 0.001 ? ' الباقي للعميل: ${PosMoney.format(changeDue)}' : ''}'
          '${completedOrder.remainingAmount > 0.001 ? ' العميل دفع ${PosMoney.format(completedOrder.paidAmount)} وباقي عليه ${PosMoney.format(completedOrder.remainingAmount)} — هيبان في الفواتير وتقدر تحصّله من هناك' : ''}',
    ));
  }

  Future<void> _onSaveProduct(SaveProduct event, Emitter<PosState> emit) async {
    emit(state.copyWith(isLoading: true, clearError: true, clearSuccess: true));

    final isNew = event.product.id == null;
    final res = isNew
        ? await posRepository.addProduct(event.product)
        : await posRepository.updateProduct(event.product);

    String? errorMessage;
    res.fold(
      (f) => errorMessage = f.message,
      (_) {},
    );

    if (errorMessage != null) {
      emit(state.copyWith(isLoading: false, errorMessage: errorMessage, clearSuccess: true));
      event.onDone?.call(errorMessage);
      return;
    }

    // إعادة تحميل مباشرة وإصدار الحالة هنا، عشان الصنف الجديد يظهر في
    // جدول المخزون على طول بدل انتظار حدث LoadPosData منفصل.
    final productsRes = await posRepository.getProducts();
    final ordersRes = await posRepository.getOrders();
    final metricsRes = await posRepository.getPosMetrics();

    final allProducts = productsRes.getOrElse(() => state.allProducts);
    final filtered = _applyFilters(allProducts, state.selectedCategory, state.searchQuery);
    final orders = ordersRes.getOrElse(() => state.orders);
    final metrics = metricsRes.getOrElse(() => state.metrics);

    emit(state.copyWith(
      isLoading: false,
      allProducts: allProducts,
      products: filtered,
      orders: orders,
      metrics: metrics,
      clearError: true,
      successMessage: isNew
          ? 'تمت إضافة الصنف "${event.product.name}" وظهر في المخزون ✅'
          : 'تم حفظ تعديل الصنف "${event.product.name}" ✅',
    ));
    event.onDone?.call(null);
  }

  Future<void> _onDeleteProduct(DeleteProductEvent event, Emitter<PosState> emit) async {
    emit(state.copyWith(isLoading: true, clearError: true, clearSuccess: true));
    final res = await posRepository.deleteProduct(event.productId);
    res.fold(
      (f) => emit(state.copyWith(isLoading: false, errorMessage: f.message, clearSuccess: true)),
      (_) => add(LoadPosData()),
    );
  }

  Future<void> _onRestockProduct(RestockProductEvent event, Emitter<PosState> emit) async {
    emit(state.copyWith(isLoading: true, clearError: true, clearSuccess: true));
    final res = await posRepository.restockProduct(
      productId: event.productId,
      addedQuantity: event.addedQuantity,
      totalCost: event.totalCost,
      deductFromTreasury: event.deductFromTreasury,
    );

    res.fold(
      (f) => emit(state.copyWith(isLoading: false, errorMessage: f.message, clearSuccess: true)),
      (_) {
        emit(state.copyWith(isLoading: false, clearError: true, successMessage: 'تم توريد البضاعة للمخزن وتحديث الأرصدة بنجاح! 📦'));
        add(LoadPosData());
      },
    );
  }

  Future<void> _onFilterOrders(FilterOrdersEvent event, Emitter<PosState> emit) async {
    final res = await posRepository.getOrders(date: event.date, query: event.query);
    res.fold(
      (f) => emit(state.copyWith(errorMessage: f.message, clearSuccess: true)),
      (orders) => emit(state.copyWith(orders: orders, clearError: true, clearSuccess: true)),
    );
  }

  List<Product> _applyFilters(List<Product> list, String category, String query) {
    return list.where((p) {
      final matchesCategory = category == 'الكل' || p.category == category;
      final q = query.trim().toLowerCase();
      final matchesQuery = q.isEmpty ||
          p.name.toLowerCase().contains(q) ||
          (p.barcode != null && p.barcode!.toLowerCase().contains(q));
      return matchesCategory && matchesQuery;
    }).toList();
  }
}
