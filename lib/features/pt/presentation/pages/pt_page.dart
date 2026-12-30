import '../widgets/trainer_payouts_widget.dart';
import '../../data/datasources/pt_local_data_source.dart';
import '../../domain/entities/trainer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../injection_container.dart';
import '../../../../core/widgets/custom_header_widget.dart';
import '../../../../core/widgets/custom_button_widget.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../domain/entities/pt_subscription.dart';
import '../bloc/pt_bloc.dart';
import '../bloc/pt_event.dart';
import '../bloc/pt_state.dart';
import '../widgets/add_trainer_dialog.dart';
import '../widgets/add_pt_subscription_dialog.dart';
import '../widgets/pt_subscriptions_table_widget.dart';
import '../widgets/trainers_list_widget.dart';

class PtPage extends StatefulWidget {
  const PtPage({super.key});

  @override
  State<PtPage> createState() => _PtPageState();
}

class _PtPageState extends State<PtPage> with SingleTickerProviderStateMixin {
  late final PtBloc _ptBloc;
  late TabController _tabController;
  String _searchQuery = '';
  String _filter = 'الكل'; // 'الكل', 'نشط', 'مكتمل'
  final _quickPtCheckInController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _ptBloc = sl<PtBloc>()..add(LoadPtDataEvent());
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _quickPtCheckInController.dispose();
    _tabController.dispose();
    _ptBloc.close();
    super.dispose();
  }

  Future<void> _handleQuickPtCheckIn(String input) async {
    String query = input.trim();
    if (query.isEmpty && _searchQuery.isNotEmpty) {
      query = _searchQuery;
    }

    // إذا ضغط المستخدم على الزر وحقل البحث فارغ، نفتح له نافذة سريعة لاختيار المشترك والخصم بضغطة زر
    if (query.isEmpty) {
      try {
        final ds = sl<PtLocalDataSource>();
        final subs = await ds.getPtSubscriptions();
        final activeSubs = subs.where((s) => s.status == 'نشط' && !s.toEntity().isCompleted).toList();

        if (!mounted) return;

        if (activeSubs.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('لا توجد اشتراكات تدريب خاص نشطة حالياً لتسجيل حضورها'),
              backgroundColor: Colors.orange,
            ),
          );
          return;
        }

        // لو كان هناك مشترك نشط واحد فقط، نفتح له نافذة الخصم فوراً
        if (activeSubs.length == 1) {
          _showDeductSessionConfirmDialog(context, activeSubs.first.toEntity());
          return;
        }

        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Row(
              children: [
                Icon(Icons.fitness_center_rounded, color: Colors.deepPurple, size: 24),
                SizedBox(width: 8),
                Text('اختر اشتراك لتسجيل الحصة (-1)'),
              ],
            ),
            content: SizedBox(
              width: 440,
              height: 360,
              child: ListView.separated(
                itemCount: activeSubs.length,
                separatorBuilder: (_, __) => const Divider(height: 12),
                itemBuilder: (dialogCtx, i) {
                  final sub = activeSubs[i].toEntity();
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: Colors.deepPurple,
                      child: Icon(Icons.person, color: Colors.white, size: 18),
                    ),
                    title: Text(sub.memberName, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('كابتن: ${sub.trainerName} • متبقي ${sub.remainingSessions} حصة'),
                    trailing: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.deepPurple,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _showDeductSessionConfirmDialog(context, sub);
                      },
                      child: const Text('تسجيل (-1)'),
                    ),
                  );
                },
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ],
          ),
        );
      } catch (e) {
        debugPrint('[QuickPtCheckIn] error: $e');
      }
      return;
    }

    try {
      final ds = sl<PtLocalDataSource>();
      final ptSub = await ds.findActivePtSubscription(query);
      if (ptSub != null && mounted) {
        _quickPtCheckInController.clear();
        _showDeductSessionConfirmDialog(context, ptSub.toEntity());
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('لم يتم العثور على اشتراك تدريب خاص نشط مطابق لـ "$query"'),
            backgroundColor: Colors.orange.shade800,
          ),
        );
      }
    } catch (e) {
      debugPrint('[QuickPtCheckIn] find error: $e');
    }
  }

  void _showEditTrainerDialog(BuildContext context, Trainer trainer) {
    showDialog(
      context: context,
      builder: (_) => AddTrainerDialog(
        trainer: trainer,
        onAdd: (updated) {
          _ptBloc.add(UpdateTrainerEvent(updated));
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _ptBloc,
      child: Builder(
        builder: (context) => BlocListener<PtBloc, PtState>(
          listener: (context, state) {
            if (state is PtActionSuccess) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(state.message), backgroundColor: Colors.green),
              );
            } else if (state is PtError) {
              debugPrint('[PtPage] pt error: ${state.message}');
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('تعذّر تنفيذ العملية على بيانات التدريب الخاص'),
                  backgroundColor: Colors.red,
                ),
              );
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BlocBuilder<PtBloc, PtState>(
                  builder: (context, state) {
                    final trainers = state is PtLoaded ? state.trainers : [];

                    return CustomHeaderWidget(
                      title: 'التدريب الخاص وحصص المدربين (PT)',
                      subtitle: 'متابعة رصيد واستهلاك الحصص، باقات التدريب، وفريق المدربين',
                      actions: [
                        IconButton(
                          icon: const Icon(Icons.refresh_rounded),
                          tooltip: 'تحديث',
                          onPressed: () => context.read<PtBloc>().add(LoadPtDataEvent()),
                        ),
                        CustomButtonWidget(
                          text: 'إضافة مدرب جديد',
                          icon: Icons.person_add_alt_1_rounded,
                          backgroundColor: Colors.blueGrey,
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (_) => AddTrainerDialog(
                                onAdd: (trainer) {
                                  context.read<PtBloc>().add(AddTrainerEvent(trainer));
                                },
                              ),
                            );
                          },
                        ),
                        CustomButtonWidget(
                          text: 'اشتراك تدريب خاص جديد',
                          icon: Icons.fitness_center_rounded,
                          backgroundColor: Colors.deepPurple,
                          onPressed: () {
                            if (trainers.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('يرجى إضافة مدرب أولاً'), backgroundColor: Colors.orange),
                              );
                              return;
                            }
                            showDialog(
                              context: context,
                              builder: (_) => AddPtSubscriptionDialog(
                                trainers: state is PtLoaded ? state.trainers : [],
                                onAdd: (sub) {
                                  context.read<PtBloc>().add(AddPtSubscriptionEvent(sub));
                                },
                              ),
                            );
                          },
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 20),

                // Tabs Selector
                TabBar(
                  controller: _tabController,
                  // موبايل: تمرير أفقي حتى لا يتزاحم النص
                  isScrollable: MediaQuery.sizeOf(context).width < 900,
                  tabAlignment: MediaQuery.sizeOf(context).width < 900
                      ? TabAlignment.start
                      : null,
                  labelColor: Colors.deepPurple,
                  unselectedLabelColor: Colors.grey,
                  indicatorColor: Colors.deepPurple,
                  tabs: const [
                    Tab(icon: Icon(Icons.assignment_ind_rounded), text: 'اشتراكات التدريب الخاص'),
                    Tab(icon: Icon(Icons.calendar_month_rounded), text: 'فريق المدربين والجدولة'),
                    Tab(icon: Icon(Icons.payments_rounded), text: 'مستحقات وأرباح المدربين'),
                  ],
                ),
                const SizedBox(height: 16),

                // Tab Content
                Expanded(
                  child: BlocBuilder<PtBloc, PtState>(
                    buildWhen: (prev, curr) =>
                        curr is PtLoaded || curr is PtLoading || curr is PtError,
                    builder: (context, state) {
                      if (state is PtLoading) {
                        return const Center(child: CircularProgressIndicator());
                      } else if (state is PtError) {
                        return _buildErrorCard(
                          message: 'تعذّر تحميل بيانات التدريب الخاص من قاعدة البيانات',
                          onRetry: () => context.read<PtBloc>().add(LoadPtDataEvent()),
                        );
                      } else if (state is PtLoaded) {
                        return TabBarView(
                          controller: _tabController,
                          children: [
                            // Tab 1: Subscriptions
                            _buildSubscriptionsTab(context, state.subscriptions),

                            // Tab 2: Trainers & Schedules
                            SingleChildScrollView(
                              child: TrainersListWidget(
                                trainers: state.trainers,
                                onEditTrainer: (trainer) => _showEditTrainerDialog(context, trainer),
                                onDeleteTrainer: (id) {
                                  context.read<PtBloc>().add(DeleteTrainerEvent(id));
                                },
                              ),
                            ),

                            // Tab 3: Trainer Payouts & Commissions
                            TrainerPayoutsWidget(
                              trainers: state.trainers,
                            ),
                          ],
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
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: SingleChildScrollView(
            child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                hasActiveFilter ? Icons.search_off_rounded : Icons.fitness_center_rounded,
                size: 48,
                color: Colors.black12,
              ),
              const SizedBox(height: 12),
              Text(
                hasActiveFilter ? 'لا توجد نتائج مطابقة للبحث' : 'لا توجد اشتراكات تدريب خاص مسجلة',
                style: const TextStyle(color: Colors.grey, fontSize: 16),
              ),
              if (hasActiveFilter) ...[
                const SizedBox(height: 6),
                const Text(
                  'جرّب تعديل البحث أو إلغاء الفلتر لعرض جميع الاشتراكات',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSubscriptionsTab(BuildContext context, List<PtSubscription> subscriptions) {
    final filtered = subscriptions.where((sub) {
      final matchesSearch = _searchQuery.isEmpty ||
          sub.memberName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          sub.trainerName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          (sub.memberCode != null && sub.memberCode!.contains(_searchQuery));

      if (!matchesSearch) return false;

      if (_filter == 'نشط') {
        return sub.status == 'نشط' && !sub.isCompleted;
      } else if (_filter == 'مكتمل') {
        return sub.status == 'مكتمل' || sub.isCompleted;
      }
      return true;
    }).toList();

    final hasActiveFilter = _filter != 'الكل' || _searchQuery.isNotEmpty;

    return Column(
      children: [
        // شريط تسجيل الحضور السريع لحصص التدريب الخاص (PT)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            color: Colors.deepPurple.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.deepPurple.shade100),
          ),
          child: Row(
            children: [
              const Icon(Icons.qr_code_scanner_rounded, color: Colors.deepPurple, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _quickPtCheckInController,
                  decoration: const InputDecoration(
                    hintText: 'امسح الباركود أو أدخل كود أو هاتف العضو لتسجيل حضور حصة تدريب خاص فوراً...',
                    isDense: true,
                    border: InputBorder.none,
                  ),
                  onSubmitted: _handleQuickPtCheckIn,
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _handleQuickPtCheckIn(_quickPtCheckInController.text),
                icon: const Icon(Icons.check_circle_outline, size: 18),
                label: const Text('تسجيل حضور حصة (-1)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
              ),
            ],
          ),
        ),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: TextField(
                onChanged: (val) => setState(() => _searchQuery = val.trim()),
                decoration: InputDecoration(
                  hintText: 'بحث باسم المشترك أو الكابتن أو الكود...',
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Wrap(
              spacing: 8,
              children: ['الكل', 'نشط', 'مكتمل'].map((tab) {
                final isSelected = _filter == tab;
                return ChoiceChip(
                  label: Text(tab),
                  selected: isSelected,
                  selectedColor: Colors.deepPurple.withValues(alpha: 0.2),
                  onSelected: (selected) {
                    if (selected) setState(() => _filter = tab);
                  },
                );
              }).toList(),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: filtered.isEmpty
              ? _buildEmptyState(hasActiveFilter: hasActiveFilter)
              : PtSubscriptionsTableWidget(
                  subscriptions: filtered,
                  onDeductSession: (sub) {
                    _showDeductSessionConfirmDialog(context, sub);
                  },
                ),
        ),
      ],
    );
  }

  void _showDeductSessionConfirmDialog(BuildContext context, PtSubscription sub) {
    final notesController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تسجيل حضور حصة تدريب'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('هل تريد خصم حصة تدريب واحدة للمشترك "${sub.memberName}" مع كابتن "${sub.trainerName}"؟'),
            const SizedBox(height: 8),
            Text(
              'الرصيد الحالي: ${sub.completedSessions} من ${sub.totalSessions} حصة (المتبقي: ${sub.remainingSessions})',
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.deepPurple),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: notesController,
              decoration: const InputDecoration(
                hintText: 'ملاحظات التمرين (اختياري)...',
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _ptBloc.add(
                DeductPtSessionEvent(
                  ptSubscriptionId: sub.id!,
                  notes: notesController.text.trim(),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.deepPurple,
              foregroundColor: Colors.white,
            ),
            child: const Text('تأكيد خصم الحصة (-1)'),
          ),
        ],
      ),
    );
  }
}
