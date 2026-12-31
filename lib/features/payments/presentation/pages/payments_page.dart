import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/utils/export_directory.dart';
import 'package:intl/intl.dart';
import '../../../../injection_container.dart';
import '../../../../core/widgets/custom_header_widget.dart';
import '../../../../core/widgets/custom_button_widget.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../../../core/utils/app_format.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/services/pdf_export_service.dart';
import '../../domain/entities/payment.dart';
import '../../../../core/services/shift_service.dart';
import '../../../shifts/presentation/widgets/open_shift_dialog.dart';
import '../../../shifts/presentation/widgets/close_shift_dialog.dart';
import '../bloc/payments_bloc.dart';
import '../bloc/payments_event.dart';
import '../bloc/payments_state.dart';
import '../widgets/payments_table_widget.dart';
import '../widgets/add_payment_dialog.dart';

class PaymentsPage extends StatefulWidget {
  const PaymentsPage({super.key});

  @override
  State<PaymentsPage> createState() => _PaymentsPageState();
}

class _PaymentsPageState extends State<PaymentsPage> {
  String _filter = 'الكل'; // 'الكل', 'إيراد', 'مصروف'
  String _searchQuery = '';

  Future<void> _exportToCsv(
    BuildContext context,
    List<Payment> payments,
  ) async {
    try {
      String? selectedDir = await pickExportDirectory(
        dialogTitle: 'اختر مجلد حفظ تقرير المدفوعات',
      );
      if (selectedDir == null) return;

      final buffer = StringBuffer();
      // UTF-8 BOM for Microsoft Excel Arabic support
      buffer.write('\uFEFF');
      buffer.writeln('المعرف,التاريخ,الوصف,النوع,المبلغ');

      for (final p in payments) {
        buffer.writeln(
          '${p.id},"${p.date}","${p.description}","${p.type}",${p.amount}',
        );
      }

      final nowStr = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final filePath = exportFilePath(selectedDir, 'تقرير_الخزينة_$nowStr.csv');
      final file = File(filePath);
      await file.writeAsString(buffer.toString());

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✅ تم تصدير ${payments.length} معاملة بنجاح إلى ملف Excel/CSV',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('[PaymentsPage] CSV export failed: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ تعذّر تصدير الملف، حاول مرة أخرى'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// تصدير كشف المدفوعات إلى PDF.
  Future<void> _exportToPdf(
    BuildContext context,
    List<Payment> payments,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final profile = sl<GymProfileService>().profile;
      final service = PdfExportService(
        gymName: profile.gymName,
        gymAddress: profile.address,
        gymPhone: profile.phone,
        slogan: profile.slogan,
        currency: profile.currency,
      );

      double income = 0;
      double expenses = 0;
      for (final p in payments) {
        if (p.type == 'مصروف') {
          expenses += p.amount;
        } else {
          income += p.amount;
        }
      }

      final bytes = await service.buildPaymentsReportPdf(
        payments: payments
            .map(
              (p) => {
                'date': p.date,
                'description': p.description,
                'type': p.type,
                'amount': p.amount,
              },
            )
            .toList(),
        totalIncome: income,
        totalExpenses: expenses,
      );

      if (!context.mounted) return;
      final nowStr = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName = 'كشف_المدفوعات_$nowStr.pdf';

      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Row(
            children: [
              Icon(Icons.picture_as_pdf_rounded, color: Colors.redAccent),
              SizedBox(width: 8),
              Text('تم إنشاء كشف المدفوعات'),
            ],
          ),
          content: Text(
            'عدد الحركات: ${payments.length}',
            style: const TextStyle(fontSize: 13),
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
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
              ),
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
          dialogTitle: 'اختر مجلد حفظ كشف المدفوعات',
        );
        if (dir == null) return;
        final saved = await service.savePdfToFile(bytes, exportFilePath(dir, fileName));
        messenger.showSnackBar(
          SnackBar(
            content: Text('✅ تم حفظ الكشف بنجاح: ${saved.path}'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('[PaymentsPage] PDF export failed: $e');
      messenger.showSnackBar(
        const SnackBar(
          content: Text('❌ تعذّر تصدير ملف PDF، حاول مرة أخرى'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _buildFinanceCard(
    String title,
    double amount,
    Color color,
    IconData icon, {
    String? subtitle,
  }) {
    final currency = sl<GymProfileService>().profile.currency;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.2)),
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            AppFormat.money(amount, currency),
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: color == Colors.red
                  ? Colors.red.shade700
                  : (color == Colors.green
                        ? Colors.green.shade800
                        : Colors.black87),
              letterSpacing: -0.3,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade500,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }

  /// كارت خطأ واضح مع زر إعادة المحاولة (بدل spinner لا ينتهي).
  Widget _buildErrorCard({
    required String message,
    required VoidCallback onRetry,
  }) {
    return CustomCardWidget(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 52, color: Colors.red.shade300),
            const SizedBox(height: 12),
            Text(
              'حدث خطأ',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.red.shade700,
              ),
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<PaymentsBloc>()..add(LoadPaymentsEvent()),
      child: Builder(
        builder: (context) => BlocListener<PaymentsBloc, PaymentsState>(
          listener: (context, state) {
            if (state is PaymentsError) {
              debugPrint(
                '[PaymentsPage] payments load error: ${state.message}',
              );
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('تعذّر تحميل بيانات المدفوعات، حاول مرة أخرى'),
                  backgroundColor: Colors.red,
                ),
              );
            } else if (state is PaymentsActionError) {
              debugPrint(
                '[PaymentsPage] payments action error: ${state.message}',
              );
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('تعذّر تنفيذ العملية على البيانات المالية'),
                  backgroundColor: Colors.red,
                ),
              );
            } else if (state is PaymentAddedSuccess) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('تم تسجيل المعاملة بنجاح'),
                  backgroundColor: Colors.green,
                ),
              );
            } else if (state is PaymentDeletedSuccess) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('تم حذف المعاملة بنجاح'),
                  backgroundColor: Colors.green,
                ),
              );
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CustomHeaderWidget(
                  title: 'المدفوعات والخزينة',
                  subtitle: 'إدارة الإيرادات والمصروفات وصافي الصندوق',
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.refresh_rounded),
                      tooltip: 'تحديث',
                      onPressed: () =>
                          context.read<PaymentsBloc>().add(LoadPaymentsEvent()),
                    ),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.lock_clock_rounded, size: 17),
                      label: const Text(
                        'الوردية و Z-Report',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amber.shade800,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () {
                        final shift = sl<ShiftService>().activeShift;
                        if (shift != null) {
                          showDialog(
                            context: context,
                            builder: (_) =>
                                CloseShiftDialog(activeShift: shift),
                          );
                        } else {
                          showDialog(
                            context: context,
                            builder: (_) => const OpenShiftDialog(),
                          );
                        }
                      },
                    ),
                    BlocBuilder<PaymentsBloc, PaymentsState>(
                      builder: (context, state) {
                        final payments = state is PaymentsLoaded
                            ? state.payments
                            : <Payment>[];
                        return Row(
                          children: [
                            ElevatedButton.icon(
                              icon: const Icon(
                                Icons.picture_as_pdf_outlined,
                                size: 17,
                              ),
                              label: const Text(
                                'PDF',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.5,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: Colors.black87,
                                side: BorderSide(color: Colors.grey.shade300),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: payments.isEmpty
                                  ? null
                                  : () => _exportToPdf(context, payments),
                            ),
                            const SizedBox(width: 10),
                            ElevatedButton.icon(
                              icon: const Icon(
                                Icons.file_download_outlined,
                                size: 17,
                              ),
                              label: const Text(
                                'تصدير Excel/CSV',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.5,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: Colors.black87,
                                side: BorderSide(color: Colors.grey.shade300),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: payments.isEmpty
                                  ? null
                                  : () => _exportToCsv(context, payments),
                            ),
                          ],
                        );
                      },
                    ),
                    CustomButtonWidget(
                      text: 'إضافة معاملة',
                      icon: Icons.add_rounded,
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (_) => AddPaymentDialog(
                            onAdd: (payment) {
                              context.read<PaymentsBloc>().add(
                                AddPaymentEvent(payment: payment),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                // Finance Summary Cards
                BlocBuilder<PaymentsBloc, PaymentsState>(
                  builder: (context, state) {
                    double totalIncome = 0.0;
                    double totalExpense = 0.0;
                    // تأمينات اللوكر أمانة عندنا لأصحابها: مش إيراد ولا مصروف
                    double totalDeposits = 0.0;
                    if (state is PaymentsLoaded) {
                      for (final p in state.payments) {
                        if (p.type == 'إيراد') {
                          totalIncome += p.amount;
                        } else if (p.type == 'أمانة') {
                          totalDeposits += p.amount;
                        } else {
                          totalExpense += p.amount;
                        }
                      }
                    }
                    final netBalance = totalIncome - totalExpense;

                    final cards = [
                      _buildFinanceCard(
                        'إجمالي الإيرادات',
                        totalIncome,
                        Colors.green,
                        Icons.trending_up_rounded,
                        subtitle: 'مبيعات واشتراكات',
                      ),
                      _buildFinanceCard(
                        'إجمالي المصروفات',
                        totalExpense,
                        Colors.red,
                        Icons.trending_down_rounded,
                        subtitle: 'مصاريف وسلف ورواتب',
                      ),
                      _buildFinanceCard(
                        'رصيد الخزينة الحالي',
                        netBalance,
                        Colors.blue,
                        Icons.account_balance_wallet_rounded,
                        subtitle: 'من غير تأمينات اللوكر',
                      ),
                      _buildFinanceCard(
                        'تأمينات لوكر عندنا (أمانة)',
                        totalDeposits,
                        Colors.amber.shade800,
                        Icons.lock_clock_outlined,
                        subtitle: 'فلوس أصحابها، تُرد عند الإخلاء',
                      ),
                    ];

                    return LayoutBuilder(
                      builder: (context, constraints) {
                        // موبايل: البطاقات فوق بعضها بدل ما تتضغط
                        if (constraints.maxWidth < 700) {
                          return Column(
                            children: [
                              cards[0],
                              const SizedBox(height: 12),
                              cards[1],
                              const SizedBox(height: 12),
                              cards[2],
                              const SizedBox(height: 12),
                              cards[3],
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: cards[0]),
                            const SizedBox(width: 16),
                            Expanded(child: cards[1]),
                            const SizedBox(width: 16),
                            Expanded(child: cards[2]),
                            const SizedBox(width: 16),
                            Expanded(child: cards[3]),
                          ],
                        );
                      },
                    );
                  },
                ),
                const SizedBox(height: 24),
                // Search & Filter Row
                LayoutBuilder(
                  builder: (context, constraints) {
                    final searchField = TextField(
                      onChanged: (val) =>
                          setState(() => _searchQuery = val.trim()),
                      decoration: InputDecoration(
                        hintText: 'بحث بالوصف أو اسم العضو...',
                        prefixIcon: const Icon(Icons.search),
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    );
                    final chips = Wrap(
                      spacing: 8,
                      children: ['الكل', 'إيراد', 'مصروف', 'أمانة'].map((tab) {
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

                    if (constraints.maxWidth < 700) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          searchField,
                          const SizedBox(height: 10),
                          chips,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(flex: 2, child: searchField),
                        const SizedBox(width: 16),
                        chips,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 20),
                Expanded(
                  child: BlocBuilder<PaymentsBloc, PaymentsState>(
                    buildWhen: (previous, current) =>
                        current is PaymentsLoaded ||
                        current is PaymentsLoading ||
                        current is PaymentsError,
                    builder: (context, state) {
                      if (state is PaymentsLoading) {
                        return const Center(child: CircularProgressIndicator());
                      } else if (state is PaymentsError) {
                        return _buildErrorCard(
                          message:
                              'تعذّر تحميل المعاملات المالية من قاعدة البيانات',
                          onRetry: () => context.read<PaymentsBloc>().add(
                            LoadPaymentsEvent(),
                          ),
                        );
                      } else if (state is PaymentsLoaded) {
                        final filtered = state.payments.where((p) {
                          if (_filter != 'الكل' && p.type != _filter) {
                            return false;
                          }
                          if (_searchQuery.isNotEmpty &&
                              !p.description.toLowerCase().contains(
                                _searchQuery.toLowerCase(),
                              )) {
                            return false;
                          }
                          return true;
                        }).toList();

                        return PaymentsTableWidget(
                          payments: filtered,
                          hasActiveFilter:
                              _filter != 'الكل' || _searchQuery.isNotEmpty,
                          onDelete: (id) {
                            context.read<PaymentsBloc>().add(
                              DeletePaymentEvent(id: id),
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
