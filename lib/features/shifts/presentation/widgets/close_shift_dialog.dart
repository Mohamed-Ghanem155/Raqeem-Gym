import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/services/shift_service.dart';
import '../../../../core/services/crm_service.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/shift.dart';
import 'shift_report_dialog.dart';
import 'package:gym/core/utils/platform_utils.dart';

class CloseShiftDialog extends StatefulWidget {
  final Shift activeShift;
  final VoidCallback? onClosed;

  const CloseShiftDialog({
    super.key,
    required this.activeShift,
    this.onClosed,
  });

  @override
  State<CloseShiftDialog> createState() => _CloseShiftDialogState();
}

class _CloseShiftDialogState extends State<CloseShiftDialog> {
  final _formKey = GlobalKey<FormState>();
  final _countedCashController = TextEditingController();
  final _notesController = TextEditingController();

  bool _isLoading = true;
  bool _isSubmitting = false;
  Map<String, double> _financials = {};

  @override
  void initState() {
    super.initState();
    _loadFinancials();
  }

  @override
  void dispose() {
    _countedCashController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadFinancials() async {
    final res = await sl<ShiftService>().calculateShiftFinancials(widget.activeShift);
    if (mounted) {
      setState(() {
        _financials = res;
        _isLoading = false;
        final expected = res['expectedCash'] ?? 0.0;
        _countedCashController.text = expected.toStringAsFixed(2);
      });
    }
  }

  double get _expectedCash => _financials['expectedCash'] ?? widget.activeShift.openingCash;
  double get _countedCash => double.tryParse(_countedCashController.text.trim()) ?? 0.0;
  double get _diff => _countedCash - _expectedCash;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);

    try {
      final closedShift = await sl<ShiftService>().closeShift(
        shiftId: widget.activeShift.id!,
        closingCashCounted: _countedCash,
        notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
      );

      if (mounted) {
        Navigator.pop(context);
        widget.onClosed?.call();

        // Auto-send Z-Report to Owner via CRM WhatsApp Bot
        sl<CrmService>().triggerOwnerDailyReport(
          totalRevenue: closedShift.totalRevenue,
          totalExpenses: closedShift.totalExpenses,
          netBalance: (closedShift.closingCashCounted ?? closedShift.expectedCash ?? 0.0),
          newMembersToday: 0,
          totalAttendanceToday: 0,
        );

        // Show Z-Report
        showDialog(
          context: context,
          builder: (_) => ShiftReportDialog(
            shift: closedShift,
            cashRevenue: _financials['cashRevenue'],
            cardRevenue: _financials['cardRevenue'],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل إغلاق الوردية: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = sl<GymProfileService>().profile.currency;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 540),
        padding: const EdgeInsets.all(24),
        child: _isLoading
            ? const SizedBox(
                height: 250,
                child: Center(child: CircularProgressIndicator()),
              )
            : Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.lock_clock, color: Colors.amber, size: 28),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'تقفيل الوردية #${widget.activeShift.id ?? ""}',
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                              ),
                              Text(
                                'الكاشير: ${widget.activeShift.cashierName}${widget.activeShift.cashierPhone != null && widget.activeShift.cashierPhone!.isNotEmpty ? " • ${widget.activeShift.cashierPhone}" : ""} • جرد الخزينة والدرج',
                                style: const TextStyle(fontSize: 12, color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Financial Summary Cards
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.grey.withValues(alpha: 0.15)),
                      ),
                      child: Column(
                        children: [
                          _buildSummaryRow(
                            'رصيد البداية (العهدة):',
                            '${(_financials['openingCash'] ?? 0.0).toStringAsFixed(2)} $currency',
                            Colors.grey.shade700,
                          ),
                          const Divider(height: 16),
                          _buildSummaryRow(
                            'إجمالي المقبوضات (إيرادات):',
                            '+${(_financials['totalRevenue'] ?? 0.0).toStringAsFixed(2)} $currency',
                            Colors.green.shade700,
                          ),
                          const Divider(height: 16),
                          _buildSummaryRow(
                            'منها نقدي (يدخل الدرج):',
                            '${(_financials['cashRevenue'] ?? 0.0).toStringAsFixed(2)} $currency',
                            Colors.teal.shade700,
                          ),
                          const Divider(height: 16),
                          _buildSummaryRow(
                            'منها انستاباي/محفظة (لا يدخل الدرج):',
                            '${(_financials['cardRevenue'] ?? 0.0).toStringAsFixed(2)} $currency',
                            Colors.indigo.shade700,
                          ),
                          const Divider(height: 16),
                          _buildSummaryRow(
                            'تأمينات لوكر نقدي (أمانة في الدرج، مش إيراد):',
                            '${(_financials['cashDeposits'] ?? 0.0).toStringAsFixed(2)} $currency',
                            Colors.amber.shade800,
                          ),
                          const Divider(height: 16),
                          _buildSummaryRow(
                            'تأمينات لوكر انستاباي/محفظة (أمانة، برّه الدرج):',
                            '${(_financials['nonCashDeposits'] ?? 0.0).toStringAsFixed(2)} $currency',
                            Colors.amber.shade800,
                          ),
                          const Divider(height: 16),
                          _buildSummaryRow(
                            'مصروفات نقدي (تخرج من الدرج):',
                            '-${(_financials['cashExpenses'] ?? 0.0).toStringAsFixed(2)} $currency',
                            Colors.red.shade700,
                          ),
                          const Divider(height: 16),
                          _buildSummaryRow(
                            'مصروفات انستاباي/محفظة (لا تخرج من الدرج):',
                            '-${(_financials['nonCashExpenses'] ?? 0.0).toStringAsFixed(2)} $currency',
                            Colors.red.shade300,
                          ),
                          const Divider(height: 16, thickness: 1.5),
                          _buildSummaryRow(
                            'النقدية المتوقعة بالدرج:',
                            '${_expectedCash.toStringAsFixed(2)} $currency',
                            AppTheme.accentColor,
                            isBold: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Counted Cash Input
                    TextFormField(
                      controller: _countedCashController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'النقدية الفعلية المحصية بالدرج *',
                        suffixText: currency,
                        prefixIcon: const Icon(Icons.calculate_outlined),
                        border: const OutlineInputBorder(),
                        helperText: 'أدخل المبلغ الموجود في يدك فعلياً بعد عد الدرج',
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'يرجى إدخال المبلغ الفعلي';
                        final amount = double.tryParse(v.trim());
                        if (amount == null || !amount.isFinite || amount < 0) {
                          return 'أدخل مبلغاً صحيحاً صفراً أو أكثر';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),

                    // Difference indicator
                    _buildDiffIndicator(currency),
                    const SizedBox(height: 14),

                    // Notes
                    TextFormField(
                      controller: _notesController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'ملاحظات تسليم الوردية (اختياري)',
                        prefixIcon: Icon(Icons.edit_note),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Actions
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: const Text('إلغاء'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _isSubmitting ? null : _submit,
                            icon: _isSubmitting
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Icon(Icons.receipt_long),
                            label: const Text('تقفيل وإصدار Z-Report'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.amber.shade800,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, Color color, {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isBold ? 14 : 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 16 : 14,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildDiffIndicator(String currency) {
    final diff = _diff;
    Color color;
    IconData icon;
    String text;

    if (diff.abs() < 0.01) {
      color = Colors.green;
      icon = Icons.check_circle;
      text = 'الدرج متطابق 100% تماماً بدون أي عجز أو زيادة ✅';
    } else if (diff < 0) {
      color = Colors.red;
      icon = Icons.warning_amber_rounded;
      text = 'يوجد عجز نقدي بالدرج بقيمة ${diff.abs().toStringAsFixed(2)} $currency ⚠️';
    } else {
      color = Colors.orange;
      icon = Icons.info_outline;
      text = 'يوجد زيادة نقدية بالدرج بقيمة ${diff.toStringAsFixed(2)} $currency';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
