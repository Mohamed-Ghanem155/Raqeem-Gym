import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/pos_bloc.dart';
import '../bloc/pos_event.dart';
import '../bloc/pos_state.dart';
import '../widgets/product_card_widget.dart';
import '../widgets/pos_cart_widget.dart';
import '../widgets/pos_inventory_widget.dart';
import '../widgets/pos_invoices_widget.dart';
import '../widgets/pos_receipt_dialog.dart';
import '../../../../injection_container.dart';
import '../../../../core/services/external_scanner_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/scanner_burst_detector.dart';

class PosPage extends StatefulWidget {
  const PosPage({super.key});

  @override
  State<PosPage> createState() => _PosPageState();
}

class _PosPageState extends State<PosPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _barcodeFocusNode = FocusNode();
  bool _shouldPrintNextReceipt = false;

  /// وضع الموبايل: هل نعرض السلة بدلاً من شبكة الأصناف؟
  bool _mobileShowCart = false;

  /// نسخة مشتركة من البلوك: يوفرها BlocProvider.value في build،
  /// ويستخدمها مستمع الماسح العام بدون أي context خارجي.
  late final PosBloc _bloc;
  late final ScannerBurstDetector _scanner;
  StreamSubscription<String>? _externalSub;

  final List<String> _categories = [
    'الكل',
    'مشروبات',
    'مكملات وسكوبات',
    'سناكس وصحي',
    'مستلزمات رياضية',
    'أخرى',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _bloc = sl<PosBloc>()..add(LoadPosData());

    // مستمع عالمي للماسح: يُسجل الصنف حتى لو المؤشر خارج حقل البحث
    _scanner = ScannerBurstDetector(
      onComplete: (code) {
        // الماسح للكاشير فقط؛ مسح أثناء المخزون/الفواتير لا يضيف للسلة.
        if (!mounted || _tabController.index != 0) return;
        _bloc.add(ScanBarcode(code));
        _searchController.clear();
        _bloc.add(const SearchProducts(''));
        setState(() {});
        _barcodeFocusNode.requestFocus();
      },
    );
    HardwareKeyboard.instance.addHandler(_scanner.handleKeyEvent);

    // ماسح Serial/Bluetooth الخارجي — نفس مسار الباركود.
    _externalSub = sl<ExternalScannerService>().codes.listen((code) {
      if (!mounted || _tabController.index != 0) return;
      _bloc.add(ScanBarcode(code));
      _searchController.clear();
      _bloc.add(const SearchProducts(''));
      setState(() {});
      _barcodeFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _externalSub?.cancel();
    HardwareKeyboard.instance.removeHandler(_scanner.handleKeyEvent);
    _scanner.dispose();
    _bloc.close();
    _tabController.dispose();
    _searchController.dispose();
    _barcodeFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<PosBloc>.value(
      value: _bloc,
      child: BlocConsumer<PosBloc, PosState>(
        listener: (context, state) {
          if (state.errorMessage != null) {
            // فشل البيع يلغي طلب الطباعة حتى لا تظهر فاتورة عملية لاحقة
            // لم يطلب الموظف طباعتها.
            _shouldPrintNextReceipt = false;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.errorMessage!),
                backgroundColor: Colors.red.shade700,
                behavior: SnackBarBehavior.floating,
              ),
            );
          }

          if (state.successMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.successMessage!),
                backgroundColor: Colors.green.shade700,
                behavior: SnackBarBehavior.floating,
              ),
            );
          }

          // If print checkout was requested and order completed
          if (_shouldPrintNextReceipt && state.lastCompletedOrder != null) {
            _shouldPrintNextReceipt = false;
            PosReceiptDialog.show(
              context,
              order: state.lastCompletedOrder!,
              customerPhone: state.selectedCustomerPhone,
            );
          }
        },
        builder: (context, state) {
          return Scaffold(
            backgroundColor: AppTheme.backgroundColor,
            body: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  // Top Tab Navigation Bar
                  _buildTopNavigation(),
                  const SizedBox(height: 16),

                  // Tab Views
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        // 1. POS Cashier Tab
                        _buildCashierView(context, state),

                        // 2. Inventory & Products Tab
                        const PosInventoryWidget(),

                        // 3. Sales Invoices Tab
                        const PosInvoicesWidget(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTopNavigation() {
    final isNarrow = MediaQuery.sizeOf(context).width < 700;

    final tabBar = Container(
      height: 42,
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(10),
      ),
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        indicator: BoxDecoration(
          color: AppTheme.primaryColor,
          borderRadius: BorderRadius.circular(8),
        ),
        labelColor: Colors.white,
        unselectedLabelColor: Colors.grey.shade700,
        labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        tabs: const [
          Tab(
            child: Row(
              children: [
                Icon(Icons.flash_on_rounded, size: 16),
                SizedBox(width: 6),
                Text('شاشة البيع السريع ⚡'),
              ],
            ),
          ),
          Tab(
            child: Row(
              children: [
                Icon(Icons.inventory_2_rounded, size: 16),
                SizedBox(width: 6),
                Text('المخزون والأصناف 📦'),
              ],
            ),
          ),
          Tab(
            child: Row(
              children: [
                Icon(Icons.receipt_long_rounded, size: 16),
                SizedBox(width: 6),
                Text('سجل الفواتير 🧾'),
              ],
            ),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          // موبايل: التابات تأخذ العرض المتاح وتُمرَّر أفقياً بدل الخروج عن الشاشة
          if (isNarrow) Expanded(child: tabBar) else tabBar,
          // على الموبايل لا نترك Spacer يأخذ نصف العرض ويضغط التابات
          if (!isNarrow) const Spacer(),
          if (!isNarrow)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.point_of_sale_rounded,
                    size: 16,
                    color: AppTheme.primaryColor,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'كاشير ومخزون البوفيه',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCashierView(BuildContext context, PosState state) {
    final compact = MediaQuery.sizeOf(context).width < 900;
    final productsArea = _buildProductsArea(context, state);
    final cart = PosCartWidget(
      width: compact ? null : 380,
      onPrintCheckout: () {
        _shouldPrintNextReceipt = true;
      },
    );

    if (compact) {
      // موبايل: تبديل بين شبكة الأصناف والسلة حتى لا تنضغط الشاشة
      return Column(
        children: [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _MobileCartToggleButton(
                    label: 'الأصناف',
                    icon: Icons.grid_view_rounded,
                    selected: !_mobileShowCart,
                    onTap: () => setState(() => _mobileShowCart = false),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _MobileCartToggleButton(
                    label: 'السلة (${state.cartItems.length})',
                    icon: Icons.shopping_cart_rounded,
                    selected: _mobileShowCart,
                    onTap: () => setState(() => _mobileShowCart = true),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _mobileShowCart ? cart : productsArea),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left Area: Search & Categories & Products Grid
        Expanded(child: productsArea),
        const SizedBox(width: 16),
        // Right Area: Cart Panel
        cart,
      ],
    );
  }

  Widget _buildProductsArea(BuildContext context, PosState state) {
    return Column(
      children: [
        // Search & Barcode Scan Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            children: [
              // Search / Barcode Input
              Expanded(
                child: TextField(
                  controller: _searchController,
                  focusNode: _barcodeFocusNode,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText:
                        'امسح الباركود بجهاز القارئ، أو اكتب اسم الصنف للبحث...',
                    prefixIcon: const Icon(
                      Icons.qr_code_scanner_rounded,
                      color: AppTheme.primaryColor,
                    ),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              context.read<PosBloc>().add(
                                const SearchProducts(''),
                              );
                              setState(() {});
                            },
                          )
                        : null,
                    isDense: true,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                  onChanged: (val) {
                    context.read<PosBloc>().add(SearchProducts(val));
                  },
                  onSubmitted: (val) {
                    if (val.trim().isNotEmpty) {
                      // First try barcode scan match
                      context.read<PosBloc>().add(ScanBarcode(val.trim()));
                      _searchController.clear();
                      context.read<PosBloc>().add(const SearchProducts(''));
                      _barcodeFocusNode.requestFocus();
                    }
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Category Filter Chips
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final cat = _categories[index];
              final isSelected = state.selectedCategory == cat;

              return FilterChip(
                label: Text(cat),
                selected: isSelected,
                selectedColor: AppTheme.primaryColor,
                labelStyle: TextStyle(
                  color: isSelected ? Colors.white : Colors.black87,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
                backgroundColor: Colors.white,
                checkmarkColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(
                    color: isSelected
                        ? AppTheme.primaryColor
                        : Colors.grey.shade300,
                  ),
                ),
                onSelected: (_) {
                  context.read<PosBloc>().add(FilterByCategory(cat));
                },
              );
            },
          ),
        ),
        const SizedBox(height: 12),

        // Products Grid
        Expanded(
          child: state.isLoading && state.products.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : state.products.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.search_off_rounded,
                        size: 48,
                        color: Colors.grey.shade300,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'لا توجد أصناف مطابقة لبحثك في "${state.selectedCategory}"',
                        style: TextStyle(
                          color: Colors.grey.shade500,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.only(bottom: 12),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 290,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.22,
                  ),
                  itemCount: state.products.length,
                  itemBuilder: (context, index) {
                    final product = state.products[index];
                    return ProductCardWidget(
                      product: product,
                      onAdd: () {
                        context.read<PosBloc>().add(AddToCart(product));
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}

/// زر تبديل موبايل (أصناف / سلة) في شاشة الكاشير.
class _MobileCartToggleButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _MobileCartToggleButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : Colors.grey.shade700,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: selected ? Colors.white : Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
