import 'dart:io';
import 'package:gym/core/utils/input_validators.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/utils/export_directory.dart';
import 'package:intl/intl.dart';
import '../../../../injection_container.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/widgets/custom_header_widget.dart';
import '../bloc/bi_bloc.dart';
import '../bloc/bi_event.dart';
import '../bloc/bi_state.dart';
import '../widgets/executive_metrics_widget.dart';
import '../widgets/business_advisor_widget.dart';
import '../widgets/churn_rescue_widget.dart';
import '../widgets/trainer_roi_widget.dart';
import '../widgets/smart_campaigns_dialog.dart';
import '../../domain/entities/bi_dashboard_data.dart';

class BiPage extends StatelessWidget {
  final Function(int)? onNavigate;

  const BiPage({super.key, this.onNavigate});

  Future<void> _exportBiDossier(BuildContext context, BiDashboardData data) async {
    try {
      String? selectedDir = await pickExportDirectory(
        dialogTitle: 'اختر مجلد حفظ الملف التنفيذي لذكاء الأعمال',
      );
      if (selectedDir == null) return;

      final now = DateTime.now();
      final dateStr = DateFormat('yyyy-MM-dd HH:mm').format(now);
      final buffer = StringBuffer();
      // UTF-8 BOM for Microsoft Excel Arabic compatibility
      buffer.write('\uFEFF');
      buffer.writeln('تقرير ذكاء الأعمال التنفيذي ومؤشرات النمو (BI Executive Dossier)');
      buffer.writeln('تاريخ التوليد,$dateStr');
      buffer.writeln('');
      final cur = sl<GymProfileService>().profile.currency;
      buffer.writeln('المؤشر المالي,القيمة');
      buffer.writeln('الإيراد الشهري التكراري (MRR),${data.metrics.mrr.toStringAsFixed(2)} $cur');
      buffer.writeln('معدل نمو الـ MRR,${data.metrics.mrrGrowthRate.toStringAsFixed(1)}%');
      buffer.writeln('متوسط دخل العضو شهرياً (ARPU),${data.metrics.arpu.toStringAsFixed(2)} $cur');
      buffer.writeln('القيمة الدائمة للمشترك (LTV),${data.metrics.ltv.toStringAsFixed(2)} $cur');
      buffer.writeln('معدل التسرب الشهري (Churn Rate),${data.metrics.churnRate.toStringAsFixed(1)}%');
      buffer.writeln('معدل الاحتفاظ والولاء (Retention Rate),${data.metrics.retentionRate.toStringAsFixed(1)}%');
      buffer.writeln('توقع الدخل للشهر القادم (Forecast),${data.metrics.revenueForecastNextMonth.toStringAsFixed(2)} $cur');
      buffer.writeln('نسبة تحويل زوار اليومي (Day Pass),${data.metrics.dayPassConversionRate.toStringAsFixed(1)}%');
      buffer.writeln('');
      buffer.writeln('قائمة الأعضاء المعرضين للتسرب (Churn Risk Pool)');
      buffer.writeln('الاسم,الكود,الهاتف,الباقة,نسبة الخطر,السبب');
      for (final m in data.churnRiskMembers) {
        buffer.writeln('${m.name},${m.code},${m.phone},${m.subscriptionType},${m.riskScore}%,${m.reason}');
      }
      buffer.writeln('');
      buffer.writeln('أداء وعائد المدربين الاستثماري (Trainer ROI)');
      buffer.writeln('المدرب,التصنيف,عدد العملاء,إجمالي مبيعات PT,أرباح الجيم الصافية');
      for (final t in data.trainerPerformances) {
        buffer.writeln('${t.name},${t.tier},${t.activeClientsCount},${t.totalPtRevenue.toStringAsFixed(0)} $cur,${t.gymProfitFromTrainer.toStringAsFixed(0)} $cur');
      }

      final fileStamp = DateFormat('yyyyMMdd_HHmmss').format(now);
      final filePath = exportFilePath(selectedDir, 'الملف_التنفيذي_BI_$fileStamp.csv');
      final file = File(filePath);
      await file.writeAsString(buffer.toString());

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ تم تصدير الملف التنفيذي بنجاح إلى:\n$filePath'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(InputValidators.friendlyError(e, fallback: 'تعذّر تصدير تقرير BI — جرّب مرة أخرى')), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<BiBloc>()..add(const LoadBiDashboardEvent()),
      child: Builder(
        builder: (context) {
          return Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BlocBuilder<BiBloc, BiState>(
                  builder: (context, state) {
                    final data = state is BiLoaded ? state.data : null;

                    return CustomHeaderWidget(
                      title: 'مركز ذكاء الأعمال والنمو (BI Hub) 🚀',
                      subtitle: 'مؤشرات الـ Unit Economics، خوارزمية التنبؤ بالتسرب، ومستشار البيزنس الذكي',
                      actions: [
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.deepPurple.shade700,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.campaign_rounded, size: 17),
                          label: const Text('إطلاق حملة ذكية 📢', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                          onPressed: () => SmartCampaignsDialog.show(context),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.teal.shade800,
                            side: BorderSide(color: Colors.teal.shade400),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.file_download_outlined, size: 17),
                          label: const Text('تصدير الملف التنفيذي (CSV)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                          onPressed: data == null ? null : () => _exportBiDossier(context, data),
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.indigo.shade700,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.refresh_rounded, size: 17),
                          label: const Text('تحديث المؤشرات', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                          onPressed: () {
                            context.read<BiBloc>().add(const LoadBiDashboardEvent());
                          },
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: BlocBuilder<BiBloc, BiState>(
                    builder: (context, state) {
                      if (state is BiLoading) {
                        return const Center(child: CircularProgressIndicator());
                      } else if (state is BiError) {
                        return Center(
                          child: Text(
                            state.message,
                            style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                          ),
                        );
                      } else if (state is BiLoaded) {
                        final data = state.data;

                        return RefreshIndicator(
                          onRefresh: () async {
                            context.read<BiBloc>().add(const LoadBiDashboardEvent());
                            await Future.delayed(const Duration(milliseconds: 500));
                          },
                          child: ListView(
                            children: [
                              ExecutiveMetricsWidget(metrics: data.metrics),
                              const SizedBox(height: 20),
                              BusinessAdvisorWidget(
                                insights: data.insights,
                                onNavigate: onNavigate,
                              ),
                              const SizedBox(height: 20),
                              ChurnRescueWidget(members: data.churnRiskMembers),
                              const SizedBox(height: 20),
                              TrainerRoiWidget(trainers: data.trainerPerformances),
                              const SizedBox(height: 32),
                            ],
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
