import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sqflite/sqflite.dart';
import '../../domain/entities/pos_order_item.dart';
import '../../domain/pos_money.dart';
import '../bloc/pos_bloc.dart';
import '../bloc/pos_event.dart';
import '../bloc/pos_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';

class PosCartWidget extends StatefulWidget {
  final VoidCallback onPrintCheckout;

  /// عرض ثابت على سطح المكتب. عند تمريره null يتمدد بعرض المتاح (موبايل).
  final double? width;

  const PosCartWidget({
    super.key,
    required this.onPrintCheckout,
    this.width = 380,
  });

  @override
  State<PosCartWidget> createState() => _PosCartWidgetState();
}

class _PosCartWidgetState extends State<PosCartWidget> {
  String _selectedPaymentMethod = 'نقدي';
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _paidController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // سطر الباقي/المتبقي يتحدث مع كل حرف يكتبه الكاشير.
    _paidController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _notesController.dispose();
    _paidController.dispose();
    super.dispose();
  }

  /// حالة الدفع الحالية من نص الكاشير: قيمة أو رسالة غلط أو فارغ.
  /// الفارغ معناه المعلن: العميل دفع الصافي كله.
  PosMoneyParse get _paidParse => PosMoney.parse(_paidController.text);

  String? _paidError(PosState state) {
    final parse = _paidParse;
    if (parse.error != null) return parse.error;
    final paid = parse.value;
    if (paid != null &&
        _selectedPaymentMethod != 'نقدي' &&
        paid > PosMoney.round(state.cartNetTotal) + 0.001) {
      return 'الدفع بـ$_selectedPaymentMethod لازم يكون قد الصافي بالظبط — مفيش باقي يرجع';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final currency = sl<GymProfileService>().profile.currency;

    return BlocConsumer<PosBloc, PosState>(
      listenWhen: (prev, curr) =>
          curr.successMessage != null &&
          curr.successMessage != prev.successMessage &&
          curr.cartItems.isEmpty,
      listener: (context, state) {
        // البيع خلص: فضّي حقل الدفع عشان العميل اللي بعده ما يورثش رقمه.
        _paidController.clear();
        _notesController.clear();
      },
      builder: (context, state) {
        final items = state.cartItems;
        final hasItems = items.isNotEmpty;

        return Container(
          width: widget.width,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              // Header: Title + Customer Selector
              _buildCartHeader(context, state),

              // Cart Items List
              Expanded(
                child: hasItems
                    ? ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => Divider(color: Colors.grey.shade100, height: 1),
                        itemBuilder: (context, index) {
                          return _buildCartItemTile(context, items[index], currency);
                        },
                      )
                    : Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.shopping_basket_outlined, size: 54, color: Colors.grey.shade300),
                            const SizedBox(height: 12),
                            Text(
                              'السلة فارغة حالياً',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey.shade500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'امسح الباركود أو اختر صنفاً لإضافته',
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade400),
                            ),
                          ],
                        ),
                      ),
              ),

              // Bottom Checkout Panel
              if (hasItems) _buildCheckoutPanel(context, state, currency),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCartHeader(BuildContext context, PosState state) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withValues(alpha: 0.04),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.shopping_cart_rounded, color: AppTheme.primaryColor, size: 22),
                  const SizedBox(width: 8),
                  const Text(
                    'فاتورة الطلب',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (state.cartTotalQuantity > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppTheme.accentColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${state.cartTotalQuantity}',
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                ],
              ),
              if (state.cartItems.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.delete_sweep_rounded, color: Colors.redAccent, size: 20),
                  tooltip: 'إفراغ السلة',
                  onPressed: () {
                    context.read<PosBloc>().add(ClearCart());
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),

          // Customer selection card
          InkWell(
            onTap: () => _showMemberPicker(context),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                children: [
                  Icon(
                    state.selectedMemberId != null ? Icons.person_rounded : Icons.person_outline_rounded,
                    size: 18,
                    color: state.selectedMemberId != null ? AppTheme.primaryColor : Colors.grey.shade600,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          state.selectedCustomerName,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: state.selectedMemberId != null ? AppTheme.primaryColor : Colors.black87,
                          ),
                        ),
                        if (state.selectedCustomerPhone != null)
                          Text(
                            state.selectedCustomerPhone!,
                            style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    state.selectedMemberId != null ? 'تغيير 🔄' : 'تحديد عضو 👤',
                    style: const TextStyle(fontSize: 11, color: AppTheme.primaryColor, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCartItemTile(BuildContext context, PosOrderItem item, String currency) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          // Quantity modifiers
          Container(
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: () => context.read<PosBloc>().add(UpdateCartQuantity(item.productId, -1)),
                  borderRadius: BorderRadius.circular(8),
                  child: const Padding(
                    padding: EdgeInsets.all(4.0),
                    child: Icon(Icons.remove, size: 16, color: Colors.black87),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6.0),
                  child: Text(
                    '${item.quantity}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ),
                InkWell(
                  onTap: () => context.read<PosBloc>().add(UpdateCartQuantity(item.productId, 1)),
                  borderRadius: BorderRadius.circular(8),
                  child: const Padding(
                    padding: EdgeInsets.all(4.0),
                    child: Icon(Icons.add, size: 16, color: Colors.black87),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),

          // Name and unit price
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.productName,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${PosMoney.format(item.unitPrice)} $currency',
                  style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),

          // Subtotal
          Text(
            '${PosMoney.format(item.subtotal)} $currency',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: AppTheme.primaryColor),
          ),
          const SizedBox(width: 4),

          // Remove
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 16, color: Colors.grey),
            onPressed: () => context.read<PosBloc>().add(RemoveFromCart(item.productId)),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  Widget _buildCheckoutPanel(BuildContext context, PosState state, String currency) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Subtotal Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('المجموع:', style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
              Text('${state.cartSubtotal.toStringAsFixed(2)} $currency',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 6),

          // Discount Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              InkWell(
                onTap: () => _showDiscountDialog(context, state.discount),
                child: Row(
                  children: [
                    Text('الخصم:', style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
                    const SizedBox(width: 4),
                    const Icon(Icons.edit_note_rounded, size: 16, color: AppTheme.primaryColor),
                  ],
                ),
              ),
              Text(
                state.discount > 0 ? '- ${state.discount.toStringAsFixed(2)} $currency' : '0.00 $currency',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: state.discount > 0 ? Colors.red : Colors.grey.shade600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Divider(color: Colors.grey.shade200, height: 1),
          const SizedBox(height: 8),

          // Net Total
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'الصافي المطلوب:',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
              ),
              Text(
                '${state.cartNetTotal.toStringAsFixed(2)} $currency',
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: AppTheme.primaryColor),
              ),
            ],
          ),

          const SizedBox(height: 8),
          TextField(
            controller: _paidController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'العميل دفع كام؟ (فارغ = دفع الصافي كله)',
              prefixIcon: const Icon(Icons.payments_outlined),
              suffixText: currency,
              isDense: true,
              errorText: _paidError(state),
            ),
          ),
          _buildPaidStatusLine(state, currency),

          const SizedBox(height: 12),

          // Payment Method Selector
          Row(
            children: [
              _buildPaymentChip('نقدي', Icons.payments_outlined),
              const SizedBox(width: 6),
              _buildPaymentChip('محفظة', Icons.account_balance_wallet_outlined),
            ],
          ),

          const SizedBox(height: 14),

          // Checkout Action Buttons
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: (state.isCheckingOut || _paidError(state) != null) ? null : () => _doCheckout(context, false),
                  icon: const Icon(Icons.flash_on_rounded, size: 18),
                  label: const Text('دفع سريع ⚡'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade600,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: (state.isCheckingOut || _paidError(state) != null) ? null : () => _doCheckout(context, true),
                  icon: const Icon(Icons.print_rounded, size: 18),
                  label: const Text('دفع وإيصال 🖨️'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentChip(String method, IconData icon) {
    final isSelected = _selectedPaymentMethod == method;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedPaymentMethod = method),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.primaryColor : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? AppTheme.primaryColor : Colors.grey.shade300,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: isSelected ? Colors.white : Colors.black87),
              const SizedBox(width: 4),
              Text(
                method,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? Colors.white : Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// سطر حي تحت حقل الدفع: الباقي للعميل أو المتبقي عليه أو سداد كامل.
  Widget _buildPaidStatusLine(PosState state, String currency) {
    final net = PosMoney.round(state.cartNetTotal);
    final parse = _paidParse;
    final String text;
    final Color color;
    if (parse.error != null || _paidError(state) != null) {
      return const SizedBox.shrink(); // رسالة الغلط ظاهرة تحت الحقل نفسه
    } else if (parse.isEmpty) {
      text = 'هيتسجل إن العميل دفع الصافي كله: ${PosMoney.format(net)} $currency';
      color = Colors.grey.shade700;
    } else if (parse.value! > net + 0.001) {
      text = 'الباقي للعميل: ${PosMoney.format(parse.value! - net)} $currency';
      color = Colors.green.shade700;
    } else if (parse.value! < net - 0.001) {
      text = 'العميل هيدفع ${PosMoney.format(parse.value!)} وباقي عليه '
          '${PosMoney.format(net - parse.value!)} $currency — هيتسجل دين على الفاتورة ويتحصّل من الفواتير';
      color = Colors.orange.shade800;
    } else {
      text = 'سداد كامل ✓';
      color = Colors.green.shade700;
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          text,
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: color),
        ),
      ),
    );
  }

  void _doCheckout(BuildContext context, bool printReceipt) {
    final bloc = context.read<PosBloc>();
    // التحقق قبل أي حاجة — النص الغلط عمره ما يبقى سداد كامل.
    if (_paidError(bloc.state) != null) return;
    final parse = _paidParse;
    final paid = parse.isEmpty ? PosMoney.round(bloc.state.cartNetTotal) : parse.value!;
    if (printReceipt) {
      widget.onPrintCheckout();
    }
    bloc.add(CheckoutOrder(
          paymentMethod: _selectedPaymentMethod,
          notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
          paidAmount: paid,
        ));
  }

  void _showDiscountDialog(BuildContext context, double currentDiscount) {
    final bloc = context.read<PosBloc>();
    final subtotal = PosMoney.round(bloc.state.cartSubtotal);
    final controller = TextEditingController(
        text: currentDiscount > 0 ? PosMoney.format(currentDiscount) : '');
    String? error;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('تحديد قيمة الخصم',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          content: TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'قيمة الخصم (فارغ = مفيش خصم)',
              prefixIcon: const Icon(Icons.discount_outlined),
              errorText: error,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                bloc.add(const SetDiscount(0.0));
                Navigator.pop(ctx);
              },
              child: const Text('إلغاء الخصم', style: TextStyle(color: Colors.red)),
            ),
            ElevatedButton(
              onPressed: () {
                final parse = PosMoney.parse(controller.text);
                if (parse.error != null) {
                  setDialogState(() => error = parse.error);
                  return;
                }
                final value = parse.isEmpty ? 0.0 : parse.value!;
                if (value > subtotal + 0.001) {
                  setDialogState(() => error =
                      'الخصم أكبر من إجمالي الفاتورة (${PosMoney.format(subtotal)})');
                  return;
                }
                bloc.add(SetDiscount(value));
                Navigator.pop(ctx);
              },
              child: const Text('تطبيق'),
            ),
          ],
        ),
      ),
    );
  }

  void _showMemberPicker(BuildContext context) async {
    final db = sl<Database>();
    final membersData = await db.query(
      'members',
      columns: ['id', 'name', 'phone', 'code'],
      orderBy: 'name ASC',
      limit: 100,
    );

    if (!context.mounted) return;

    showDialog(
      context: context,
      builder: (ctx) {
        String searchQuery = '';
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            final filtered = membersData.where((m) {
              final name = (m['name'] as String? ?? '').toLowerCase();
              final phone = (m['phone'] as String? ?? '');
              final code = (m['code'] as String? ?? '').toLowerCase();
              final q = searchQuery.toLowerCase();
              return name.contains(q) || phone.contains(q) || code.contains(q);
            }).toList();

            return AlertDialog(
              title: const Text('اختيار عضو لربط المبيعات', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              content: SizedBox(
                width: PlatformUtils.dialogWidth(context, 400),
                height: PlatformUtils.dialogHeight(context, 400),
                child: Column(
                  children: [
                    TextField(
                      decoration: const InputDecoration(
                        hintText: 'ابحث بالاسم، الهاتف أو كود العضو...',
                        prefixIcon: Icon(Icons.search),
                        isDense: true,
                      ),
                      onChanged: (val) => setDialogState(() => searchQuery = val),
                    ),
                    const SizedBox(height: 10),
                    ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: Colors.grey,
                        child: Icon(Icons.person_off_rounded, color: Colors.white, size: 20),
                      ),
                      title: const Text('عميل زائر (غير مسجل)', style: TextStyle(fontWeight: FontWeight.bold)),
                      onTap: () {
                        context.read<PosBloc>().add(const SelectCustomer(name: 'عميل زائر'));
                        Navigator.pop(dialogCtx);
                      },
                    ),
                    const Divider(),
                    Expanded(
                      child: ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (c, i) {
                          final m = filtered[i];
                          final id = m['id'] as int;
                          final name = m['name'] as String;
                          final phone = m['phone'] as String?;
                          final code = m['code'] as String?;

                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
                              child: Text(name.isNotEmpty ? name[0] : 'ع', style: const TextStyle(color: AppTheme.primaryColor)),
                            ),
                            title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            subtitle: Text('${code != null ? 'كود: $code | ' : ''}${phone ?? ''}', style: const TextStyle(fontSize: 11)),
                            onTap: () {
                              context.read<PosBloc>().add(SelectCustomer(
                                    memberId: id,
                                    name: name,
                                    phone: phone,
                                  ));
                              Navigator.pop(dialogCtx);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('إغلاق'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
