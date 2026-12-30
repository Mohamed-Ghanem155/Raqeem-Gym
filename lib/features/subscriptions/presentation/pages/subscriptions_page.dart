import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../injection_container.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../bloc/subscriptions_bloc.dart';
import '../bloc/subscriptions_event.dart';
import '../bloc/subscriptions_state.dart';
import '../widgets/subscriptions_header_widget.dart';
import '../widgets/subscriptions_table_widget.dart';
import '../widgets/renew_subscription_dialog.dart';
import '../widgets/freeze_subscription_dialog.dart';

class SubscriptionsPage extends StatefulWidget {
  const SubscriptionsPage({super.key});

  @override
  State<SubscriptionsPage> createState() => _SubscriptionsPageState();
}

class _SubscriptionsPageState extends State<SubscriptionsPage> {
  String _searchQuery = '';
  String _filter = 'الكل'; // 'الكل', 'نشط', 'مجمد', 'ينتهي قريباً', 'منتهي'

  /// كارت خطأ واضح مع زر إعادة المحاولة (بدل spinner لا ينتهي).
  Widget _buildErrorCard({required String message, required VoidCallback onRetry}) {
    return CustomCardWidget(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 52, color: Colors.red.shade300),
            const SizedBox(height: 12),
            Text(
              'حدث خطأ',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.red.shade700),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('إعادة المحاولة'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// حالة فارغة: تفرّق بين «لا توجد اشتراكات» و«لا توجد نتائج مطابقة للفلتر».
  Widget _buildEmptyState({required bool hasActiveFilter}) {
    return CustomCardWidget(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasActiveFilter ? Icons.search_off_rounded : Icons.card_membership_rounded,
              size: 52,
              color: Colors.grey.shade300,
            ),
            const SizedBox(height: 12),
            Text(
              hasActiveFilter ? 'لا توجد نتائج مطابقة للبحث' : 'لا توجد اشتراكات مسجلة',
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            ),
            if (hasActiveFilter) ...[
              const SizedBox(height: 6),
              const Text(
                'جرّب تعديل البحث أو إلغاء الفلتر لعرض جميع الاشتراكات',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<SubscriptionsBloc>()..add(LoadSubscriptionsEvent()),
      child: Builder(
        builder: (context) => BlocListener<SubscriptionsBloc, SubscriptionsState>(
          listener: (context, state) {
            if (state is SubscriptionsError) {
              debugPrint('[SubscriptionsPage] subscriptions load error: ${state.message}');
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('تعذّر تحميل بيانات الاشتراكات، حاول مرة أخرى'),
                  backgroundColor: Colors.red,
                ),
              );
            } else if (state is SubscriptionRenewedSuccess) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تم تجديد الاشتراك بنجاح'), backgroundColor: Colors.green),
              );
            } else if (state is SubscriptionFrozenSuccess) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(state.message), backgroundColor: Colors.cyan.shade800),
              );
            } else if (state is SubscriptionUnfrozenSuccess) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(state.message), backgroundColor: Colors.green),
              );
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(child: SubscriptionsHeaderWidget()),
                    IconButton(
                      icon: const Icon(Icons.refresh_rounded),
                      tooltip: 'تحديث',
                      onPressed: () => context.read<SubscriptionsBloc>().add(LoadSubscriptionsEvent()),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                // Search and Filter — موبايل: عمودي حتى لا تخنق الفلاتر حقل البحث
                LayoutBuilder(
                  builder: (context, box) {
                    final searchField = TextField(
                      onChanged: (val) => setState(() => _searchQuery = val.trim()),
                      decoration: InputDecoration(
                        hintText: 'بحث باسم العضو أو الكود...',
                        prefixIcon: const Icon(Icons.search),
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    );
                    final filterChips = Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: ['الكل', 'نشط', 'مجمد', 'ينتهي قريباً', 'منتهي'].map((tab) {
                        final isSelected = _filter == tab;
                        return ChoiceChip(
                          label: Text(tab),
                          selected: isSelected,
                          selectedColor: Colors.blue.withValues(alpha: 0.2),
                          onSelected: (selected) {
                            if (selected) setState(() => _filter = tab);
                          },
                        );
                      }).toList(),
                    );
                    if (box.maxWidth < 700) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [searchField, const SizedBox(height: 12), filterChips],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(flex: 2, child: searchField),
                        const SizedBox(width: 16),
                        Flexible(child: filterChips),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 20),
                Expanded(
                  child: BlocBuilder<SubscriptionsBloc, SubscriptionsState>(
                    buildWhen: (previous, current) =>
                        current is SubscriptionsLoaded ||
                        current is SubscriptionsLoading ||
                        current is SubscriptionsError,
                    builder: (context, state) {
                      if (state is SubscriptionsLoading) {
                        return const Center(child: CircularProgressIndicator());
                      } else if (state is SubscriptionsError) {
                        return _buildErrorCard(
                          message: 'تعذّر تحميل الاشتراكات من قاعدة البيانات',
                          onRetry: () => context.read<SubscriptionsBloc>().add(LoadSubscriptionsEvent()),
                        );
                      } else if (state is SubscriptionsLoaded) {
                        final filtered = state.subscriptions.where((sub) {
                          // Search query filter
                          final matchesSearch = _searchQuery.isEmpty ||
                              sub.memberName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                              (sub.memberCode != null && sub.memberCode!.contains(_searchQuery)) ||
                              sub.memberId.toString().contains(_searchQuery);

                          if (!matchesSearch) return false;

                          // Status tab filter
                          if (_filter == 'نشط') {
                            return sub.status == 'نشط' && sub.remainingDays >= 0;
                          } else if (_filter == 'مجمد') {
                            return sub.status == 'مجمد';
                          } else if (_filter == 'ينتهي قريباً') {
                            return sub.status != 'مجمد' && sub.remainingDays >= 0 && sub.remainingDays <= 7;
                          } else if (_filter == 'منتهي') {
                            return sub.status == 'منتهي' || (sub.status != 'مجمد' && sub.remainingDays < 0);
                          }
                          return true;
                        }).toList();

                        final hasActiveFilter = _filter != 'الكل' || _searchQuery.isNotEmpty;

                        if (filtered.isEmpty) {
                          return _buildEmptyState(hasActiveFilter: hasActiveFilter);
                        }

                        return SubscriptionsTableWidget(
                          subscriptions: filtered,
                          onRenew: (subscription) {
                            showDialog(
                              context: context,
                              builder: (_) => RenewSubscriptionDialog(
                                subscription: subscription,
                                onRenew: (newType, price, newEndDate, paymentMethod) {
                                  context.read<SubscriptionsBloc>().add(
                                    RenewSubscriptionEvent(
                                      memberId: subscription.memberId,
                                      newType: newType,
                                      price: price,
                                      newEndDate: newEndDate,
                                      paymentMethod: paymentMethod,
                                    ),
                                  );
                                },
                              ),
                            );
                          },
                          onFreeze: (subscription) {
                            showDialog(
                              context: context,
                              builder: (_) => FreezeSubscriptionDialog(
                                subscription: subscription,
                                onFreeze: (freezeDays, reason) {
                                  context.read<SubscriptionsBloc>().add(
                                    FreezeSubscriptionEvent(
                                      memberId: subscription.memberId,
                                      freezeDays: freezeDays,
                                      reason: reason,
                                    ),
                                  );
                                },
                              ),
                            );
                          },
                          onUnfreeze: (subscription) {
                            showDialog(
                              context: context,
                              builder: (dialogCtx) => AlertDialog(
                                title: const Text('تأكيد فك تجميد الاشتراك'),
                                content: Text('هل تريد إلغاء التجميد واستئناف اشتراك العضو "${subscription.memberName}" الآن؟'),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(dialogCtx),
                                    child: const Text('إلغاء'),
                                  ),
                                  ElevatedButton(
                                    onPressed: () {
                                      Navigator.pop(dialogCtx);
                                      context.read<SubscriptionsBloc>().add(
                                        UnfreezeSubscriptionEvent(memberId: subscription.memberId),
                                      );
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.green,
                                      foregroundColor: Colors.white,
                                    ),
                                    child: const Text('نعم، استئناف الاشتراك'),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      }
                      return const SizedBox();
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
