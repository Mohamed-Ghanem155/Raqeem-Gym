import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/trainer.dart';
import '../../data/datasources/pt_local_data_source.dart';
import '../../data/models/trainer_payout_model.dart';

class TrainerPayoutsWidget extends StatefulWidget {
  final List<Trainer> trainers;

  const TrainerPayoutsWidget({super.key, required this.trainers});

  @override
  State<TrainerPayoutsWidget> createState() => _TrainerPayoutsWidgetState();
}

class _TrainerPayoutsWidgetState extends State<TrainerPayoutsWidget> {
  final Map<int, Map<String, dynamic>> _summaries = {};
  List<TrainerPayoutModel> _payoutsHistory = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    setState(() => _isLoading = true);
    try {
      final ds = sl<PtLocalDataSource>();
      _summaries.clear();
      for (final t in widget.trainers) {
        if (t.id != null) {
          final summary = await ds.getTrainerFinancialSummary(t.id!);
          _summaries[t.id!] = summary;
        }
      }
      _payoutsHistory = await ds.getTrainerPayouts(null);
    } catch (_) {}
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  void _showPayoutDialog(Trainer trainer, double pendingAmount, int completedSessions) {
    // تقريب لأسفل لأقرب قرش حتى لا يتجاوز المبلغ المعبّأ المستحق نفسه.
    final amountCtrl = TextEditingController(
      text: pendingAmount > 0
          ? ((pendingAmount * 100).floor() / 100).toStringAsFixed(2)
          : '0',
    );
    final notesCtrl = TextEditingController();
    String paymentMethod = 'نقدي';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.payments_rounded, color: Colors.green, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text('تسوية وصرف مستحقات: ${trainer.name}', style: const TextStyle(fontSize: 16)),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.green.shade200),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('إجمالي المستحق المعلق:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      Text(
                        '${pendingAmount.toStringAsFixed(1)} ${sl<GymProfileService>().profile.currency}',
                        style: TextStyle(fontWeight: FontWeight.w900, color: Colors.green.shade900, fontSize: 15),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text('المبلغ المراد صرفه وتسويته الآن *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    suffixText: sl<GymProfileService>().profile.currency,
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('طريقة الصرف', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: paymentMethod,
                  decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                  items: ['نقدي', 'تحويل بنكي / محفظة', 'شيك'].map((m) {
                    return DropdownMenuItem(value: m, child: Text(m));
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => paymentMethod = val);
                  },
                ),
                const SizedBox(height: 14),
                const Text('ملاحظات الصرف (اختياري)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(
                    hintText: 'تسوية شهرية، دفعة مقدمة...',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton.icon(
              onPressed: () async {
                final amount = double.tryParse(amountCtrl.text.trim()) ?? 0.0;
                if (!amount.isFinite || amount <= 0) {
                  ScaffoldMessenger.of(dialogCtx).showSnackBar(
                    const SnackBar(content: Text('يرجى إدخال مبلغ صحيح أكبر من الصفر'), backgroundColor: Colors.red),
                  );
                  return;
                }
                if (amount > pendingAmount) {
                  final currency = sl<GymProfileService>().profile.currency;
                  ScaffoldMessenger.of(dialogCtx).showSnackBar(
                    SnackBar(
                      content: Text(
                        pendingAmount > 0
                            ? 'المبلغ أكبر من المستحق المعلق (${pendingAmount.toStringAsFixed(2)} $currency) — لا يمكن صرف أكثر من المستحق'
                            : 'لا يوجد مستحق معلق لهذا المدرب — لا يمكن تسجيل صرف بدون مستحق',
                      ),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }

                Navigator.pop(ctx);
                final ds = sl<PtLocalDataSource>();
                await ds.payTrainerCommission(
                  trainerId: trainer.id!,
                  amount: amount,
                  sessionsCount: completedSessions,
                  notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                  paymentMethod: paymentMethod,
                );

                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('تم صرف $amount ${sl<GymProfileService>().profile.currency} لكابتن ${trainer.name} وإثبات المصروف بالخزينة ✅'),
                    backgroundColor: Colors.green.shade800,
                  ),
                );
                _loadAllData();
              },
              icon: const Icon(Icons.check_circle_outline, size: 18),
              label: const Text('تأكيد الصرف (تم الدفع ✅)'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade700,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currency = sl<GymProfileService>().profile.currency;

    if (_isLoading) {
      return const Center(heightFactor: 4, child: CircularProgressIndicator());
    }

    if (widget.trainers.isEmpty) {
      return const CustomCardWidget(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: Center(
            child: Text('لا يوجد مدربين مسجلين لحساب مستحقاتهم', style: TextStyle(color: AppTheme.textLightColor)),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header summary cards
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'تسوية حسابات وأرباح المدربين (Trainer Payouts)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'حساب تلقائي لعمولات الحصص المحضورة ومتابعة المبالغ المسددة والمستحقة',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.refresh_rounded),
                tooltip: 'تحديث الحسابات',
                onPressed: _loadAllData,
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Trainer cards with earnings breakdown
          LayoutBuilder(
            builder: (context, constraints) {
              final crossAxisCount = constraints.maxWidth > 900 ? 3 : (constraints.maxWidth > 600 ? 2 : 1);

              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  mainAxisExtent: 260,
                ),
                itemCount: widget.trainers.length,
                itemBuilder: (context, index) {
                  final trainer = widget.trainers[index];
                  final summary = _summaries[trainer.id] ?? {};
                  final completedSessions = (summary['totalSessionsCompleted'] as num?)?.toInt() ?? 0;
                  final earned = (summary['totalCommissionEarned'] as num?)?.toDouble() ?? 0.0;
                  final paid = (summary['totalPaid'] as num?)?.toDouble() ?? 0.0;
                  final pending = (summary['pendingCommission'] as num?)?.toDouble() ?? 0.0;
                  final isSettled = pending <= 0.0;

                  return CustomCardWidget(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: Colors.deepPurple.withValues(alpha: 0.1),
                              child: Text(
                                trainer.name.isNotEmpty ? trainer.name[0] : 'C',
                                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.deepPurple),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    trainer.name,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '${(trainer.commissionRate * 100).round()}% نسبة العمولة',
                                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: isSettled ? Colors.green.withValues(alpha: 0.1) : Colors.orange.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                isSettled ? 'تم الدفع بالكامل ✅' : 'مستحق الدفع ⏳',
                                style: TextStyle(
                                  color: isSettled ? Colors.green.shade800 : Colors.orange.shade900,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 14),

                        // Stats
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('الحصص المنفذة:', style: TextStyle(fontSize: 12, color: Colors.grey)),
                            Text('$completedSessions حصة', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('إجمالي ما استحقه المدرب:', style: TextStyle(fontSize: 12, color: Colors.grey)),
                            Text('${earned.toStringAsFixed(1)} $currency', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('المسدد له سابقاً:', style: TextStyle(fontSize: 12, color: Colors.grey)),
                            Text('${paid.toStringAsFixed(1)} $currency', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.green.shade700)),
                          ],
                        ),
                        const Divider(height: 10),

                        // Pending balance
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: isSettled ? Colors.grey.shade50 : Colors.orange.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: isSettled ? Colors.grey.shade200 : Colors.orange.shade200),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('المتبقي غير المصروف:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                              Text(
                                '${pending.toStringAsFixed(1)} $currency',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                  color: isSettled ? Colors.grey.shade700 : Colors.orange.shade900,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Pay button
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => _showPayoutDialog(trainer, pending, completedSessions),
                            icon: const Icon(Icons.handshake_outlined, size: 16),
                            label: Text(isSettled ? 'تسجيل صرف إضافي' : 'صرف المستحقات (${pending.toStringAsFixed(0)} $currency)'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isSettled ? Colors.blueGrey : Colors.green.shade700,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              elevation: 0,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
          const SizedBox(height: 24),

          // Payouts History Table
          const Text(
            'سجل عمليات الصرف والتسويات السابقة',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          if (_payoutsHistory.isEmpty)
            const CustomCardWidget(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Text('لا توجد عمليات صرف مسجلة حتى الآن', style: TextStyle(color: Colors.grey)),
                ),
              ),
            )
          else
            CustomCardWidget(
              padding: EdgeInsets.zero,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(Colors.grey.shade50),
                  columns: const [
                    DataColumn(label: Text('التاريخ والوقت', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('المدرب', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('المبلغ المصروف', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('عن عدد الحصص', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('طريقة الصرف', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('ملاحظات', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('الحالة', style: TextStyle(fontWeight: FontWeight.bold))),
                  ],
                  rows: _payoutsHistory.map((p) {
                    return DataRow(
                      cells: [
                        DataCell(Text('${p.date}  ${p.time}', style: const TextStyle(fontSize: 12))),
                        DataCell(Text(p.trainerName ?? 'مدرب #${p.trainerId}', style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text('${p.amount.toStringAsFixed(1)} $currency', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green))),
                        DataCell(Text('${p.sessionsCount} حصة')),
                        DataCell(Text(p.paymentMethod)),
                        DataCell(Text(p.notes ?? '-')),
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.green.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text('تم الدفع ✅', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 11)),
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
