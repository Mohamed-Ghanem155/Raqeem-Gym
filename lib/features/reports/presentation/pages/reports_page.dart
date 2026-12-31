import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/utils/export_directory.dart';
import '../../../../core/utils/input_validators.dart';
import '../../../../injection_container.dart';
import '../../../../core/widgets/custom_header_widget.dart';
import '../../../../core/widgets/custom_button_widget.dart';
import '../../domain/entities/report_summary.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/services/pdf_export_service.dart';
import '../bloc/reports_bloc.dart';
import '../bloc/reports_event.dart';
import '../bloc/reports_state.dart';
import '../widgets/reports_summary_widget.dart';
import '../widgets/daily_revenue_chart_widget.dart';
import '../widgets/peak_attendance_widget.dart';
import '../widgets/subscription_distribution_widget.dart';
import 'package:intl/intl.dart';

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  DateTime _startDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime _endDate = DateTime.now();

  Future<void> _exportReportToCsv(BuildContext context, ReportSummary summary) async {
    try {
      String? selectedDir = await pickExportDirectory(
        dialogTitle: 'اختر مجلد حفظ تقرير الحسابات',
      );
      if (selectedDir == null) return;

      final startStr = DateFormat('yyyy-MM-dd').format(_startDate);
      final endStr = DateFormat('yyyy-MM-dd').format(_endDate);

      final buffer = StringBuffer();
      // UTF-8 BOM for Microsoft Excel Arabic support
      buffer.write('\uFEFF');
      buffer.writeln('تقرير أداء وحسابات الجيم');
      buffer.writeln('الفترة من: $startStr إلى: $endStr');
      buffer.writeln('');
      buffer.writeln('البند,القيمة');
      final currency = sl<GymProfileService>().profile.currency;
      buffer.writeln('إجمالي الإيرادات,${summary.totalIncome.toStringAsFixed(2)} $currency');
      buffer.writeln('إجمالي المصروفات,${summary.totalExpenses.toStringAsFixed(2)} $currency');
      buffer.writeln('صافي الأرباح,${summary.netProfit.toStringAsFixed(2)} $currency');
      buffer.writeln('الأعضاء النشطين حالياً,${summary.totalActiveMembers}');
      buffer.writeln('الاشتراكات المنتهية,${summary.totalExpiredMembers}');

      final nowStr = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final filePath = exportFilePath(selectedDir, 'تقرير_الحسابات_$nowStr.csv');
      final file = File(filePath);
      await file.writeAsString(buffer.toString());

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ تم تصدير تقرير الحسابات بنجاح إلى: $filePath'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  '❌ ${InputValidators.friendlyError(e, fallback: 'تعذّر تصدير تقرير Excel — جرّب مرة أخرى أو صدّر PDF')}'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  /// تصدير تقرير الحسابات إلى PDF (حفظ + طباعة).
  Future<void> _exportReportToPdf(BuildContext context, ReportSummary summary) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(const SnackBar(content: Text('جاري تجهيز ملف PDF...')));

    try {
      final profile = sl<GymProfileService>().profile;
      final service = PdfExportService(
        gymName: profile.gymName,
        gymAddress: profile.address,
        gymPhone: profile.phone,
        slogan: profile.slogan,
        currency: profile.currency,
      );

      final startStr = DateFormat('yyyy-MM-dd').format(_startDate);
      final endStr = DateFormat('yyyy-MM-dd').format(_endDate);

      final bytes = await service.buildFinancialReportPdf(
        startDate: startStr,
        endDate: endStr,
        totalIncome: summary.totalIncome,
        totalExpenses: summary.totalExpenses,
        netProfit: summary.netProfit,
        activeMembers: summary.totalActiveMembers,
        expiredMembers: summary.totalExpiredMembers,
        dailyFinancials: summary.dailyFinancials,
        peakDays: summary.peakDays,
        timeSlots: summary.timeSlots,
        subscriptionDistribution: summary.subscriptionDistribution,
      );

      if (!context.mounted) return;
      final nowStr = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName = 'تقرير_الحسابات_$nowStr.pdf';

      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.picture_as_pdf_rounded, color: Colors.redAccent),
              SizedBox(width: 8),
              Text('تم إنشاء التقرير'),
            ],
          ),
          content: const Text(
            'اختر الطريقة التي تريد حفظ/طباعة التقرير بها:',
            style: TextStyle(fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'cancel'),
              child: const Text('إلغاء'),
            ),
            TextButton.icon(
              onPressed: () => Navigator.pop(ctx, 'save'),
              icon: const Icon(Icons.save_alt_rounded, size: 18),
              label: const Text('حفظ ملف PDF'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade600),
              onPressed: () => Navigator.pop(ctx, 'print'),
              icon: const Icon(Icons.print_rounded, size: 18),
              label: const Text('طباعة'),
            ),
          ],
        ),
      );

      if (choice == 'print') {
        await service.printPdf(bytes, fileName);
      } else if (choice == 'save') {
        final dir = await pickExportDirectory(
          dialogTitle: 'اختر مجلد حفظ ملف PDF',
        );
        if (dir == null) return;
        final saved = await service.savePdfToFile(bytes, exportFilePath(dir, fileName));
        messenger.showSnackBar(
          SnackBar(
            content: Text('✅ تم حفظ التقرير بنجاح: ${saved.path}'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
            content: Text(
                '❌ ${InputValidators.friendlyError(e, fallback: 'تعذّر تصدير تقرير PDF — جرّب مرة أخرى')}'),
            backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _selectDateRange(BuildContext context, ReportsBloc bloc) async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF10B981), // header background color
              onPrimary: Colors.white, // header text color
              onSurface: Colors.black, // body text color
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
      _loadReports(bloc);
    }
  }

  void _loadReports(ReportsBloc bloc) {
    bloc.add(
      LoadReportsEvent(
        startDate: DateFormat('yyyy-MM-dd').format(_startDate),
        endDate: DateFormat('yyyy-MM-dd').format(_endDate),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        final bloc = sl<ReportsBloc>();
        _loadReports(bloc);
        return bloc;
      },
      child: Builder(
        builder: (context) {
          final bloc = context.read<ReportsBloc>();
          return Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CustomHeaderWidget(
                  title: 'التقارير والإحصائيات',
                  subtitle: 'كشف الحساب وملخص الأداء العام',
                  actions: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey.shade300),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 4, offset: const Offset(0, 2)),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.date_range_rounded, size: 16, color: Color(0xFF10B981)),
                          const SizedBox(width: 8),
                          Text(
                            '${DateFormat('yyyy-MM-dd').format(_startDate)}  إلى  ${DateFormat('yyyy-MM-dd').format(_endDate)}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Colors.black87),
                          ),
                        ],
                      ),
                    ),
                    CustomButtonWidget(
                      text: 'تحديد الفترة',
                      icon: Icons.calendar_month_rounded,
                      backgroundColor: Colors.blue.shade700,
                      onPressed: () => _selectDateRange(context, bloc),
                    ),
                    BlocBuilder<ReportsBloc, ReportsState>(
                      builder: (context, state) {
                        final summary = state is ReportsLoaded ? state.summary : null;
                        return Row(
                          children: [
                            ElevatedButton.icon(
                              icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
                              label: const Text('تصدير PDF', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: Colors.black87,
                                side: BorderSide(color: Colors.grey.shade300),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: summary == null ? null : () => _exportReportToPdf(context, summary),
                            ),
                            const SizedBox(width: 10),
                            ElevatedButton.icon(
                              icon: const Icon(Icons.file_download_outlined, size: 17),
                              label: const Text('تصدير Excel', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: Colors.black87,
                                side: BorderSide(color: Colors.grey.shade300),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: summary == null ? null : () => _exportReportToCsv(context, summary),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: BlocBuilder<ReportsBloc, ReportsState>(
                    builder: (context, state) {
                      if (state is ReportsLoading) {
                        return const Center(child: CircularProgressIndicator());
                      } else if (state is ReportsError) {
                        return Center(child: Text(state.message, style: const TextStyle(color: Colors.red)));
                      } else if (state is ReportsLoaded) {
                        return SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ReportsSummaryWidget(summary: state.summary),
                              const SizedBox(height: 20),
                              DailyRevenueChartWidget(dailyFinancials: state.summary.dailyFinancials),
                              const SizedBox(height: 20),
                              PeakAttendanceWidget(
                                peakDays: state.summary.peakDays,
                                timeSlots: state.summary.timeSlots,
                              ),
                              const SizedBox(height: 20),
                              SubscriptionDistributionWidget(
                                subscriptionDistribution: state.summary.subscriptionDistribution,
                              ),
                              const SizedBox(height: 24),
                            ],
                          ),
                        );
                      }
                      return const SizedBox();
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
