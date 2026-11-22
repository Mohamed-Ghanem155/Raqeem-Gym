import 'package:flutter/material.dart';
import '../../domain/entities/trainer_performance.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';

class TrainerRoiWidget extends StatelessWidget {
  final List<TrainerPerformance> trainers;

  const TrainerRoiWidget({super.key, required this.trainers});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.teal.shade100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final title = Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.teal.shade50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.workspace_premium_rounded, color: Colors.teal.shade700, size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'كفاءة وعائد الاستثمار في المدربين (Trainer ROI & Retention Scorecard) 🏋️',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'تقييم أداء المدربين، مبيعات التدريب الخاص، وعائد الصالة الصافي من كل مدرب',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ],
              );
              final badge = Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.teal.shade50,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.teal.shade200),
                ),
                child: Text(
                  '${trainers.length} مدرب مسجل',
                  style: TextStyle(color: Colors.teal.shade800, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              );
              if (box.maxWidth < 700) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [title, const SizedBox(height: 8), badge],
                );
              }
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [Expanded(child: title), badge],
              );
            },
          ),
          const SizedBox(height: 16),
          if (trainers.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(
                child: Text('لا يوجد مدربون مسجلون في النظام حتى الآن.'),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, box) {
                final table = Table(
                  columnWidths: const {
                0: FlexColumnWidth(2.5),
                1: FlexColumnWidth(1.2),
                2: FlexColumnWidth(1.2),
                3: FlexColumnWidth(1.8),
                4: FlexColumnWidth(1.8),
                5: FlexColumnWidth(1.8),
                6: FlexColumnWidth(1.8),
              },
              children: [
                TableRow(
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  children: const [
                    Padding(padding: EdgeInsets.all(10), child: Text('المدرب والتصنيف', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                    Padding(padding: EdgeInsets.all(10), child: Text('المشتركون', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                    Padding(padding: EdgeInsets.all(10), child: Text('الحصص', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                    Padding(padding: EdgeInsets.all(10), child: Text('مبيعات PT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                    Padding(padding: EdgeInsets.all(10), child: Text('عمولة المدرب', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                    Padding(padding: EdgeInsets.all(10), child: Text('أرباح الجيم الصافية', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                    Padding(padding: EdgeInsets.all(10), child: Text('مؤشر الاحتفاظ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                  ],
                ),
                ...trainers.map((t) {
                  return TableRow(
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            const SizedBox(height: 2),
                            Text(t.tier, style: TextStyle(fontSize: 11, color: Colors.teal.shade800, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                        child: Text('${t.activeClientsCount} عميل', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                        child: Text('${t.totalSessionsGiven} جلسة', style: const TextStyle(fontSize: 12)),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                        child: Text(
                          '${t.totalPtRevenue.toStringAsFixed(0)} ${sl<GymProfileService>().profile.currency}',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.blue.shade800),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                        child: Text(
                          '${t.netTrainerEarning.toStringAsFixed(0)} ${sl<GymProfileService>().profile.currency} (${(t.commissionRate * 100).toStringAsFixed(0)}%)',
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                        child: Text(
                          '${t.gymProfitFromTrainer.toStringAsFixed(0)} ${sl<GymProfileService>().profile.currency}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.green),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                        child: Row(
                          children: [
                            Text('${t.retentionScore}%', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            const SizedBox(width: 4),
                            Icon(
                              t.retentionScore >= 80 ? Icons.thumb_up_rounded : Icons.trending_flat_rounded,
                              size: 14,
                              color: t.retentionScore >= 80 ? Colors.green : Colors.orange,
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }),
              ],
                );
                // موبايل: الجدول المكوّن من 7 أعمدة — مرّره أفقياً بدل ضغطه داخل 315dp
                if (box.maxWidth < 700) {
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(width: 820, child: table),
                  );
                }
                return table;
              },
            ),
        ],
      ),
    );
  }
}
