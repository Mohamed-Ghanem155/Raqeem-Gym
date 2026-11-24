import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/services/thermal_printer_service.dart';
import '../../../../core/services/shift_service.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/shift.dart';
import 'package:gym/core/utils/external_launcher.dart';
import 'package:gym/core/utils/platform_utils.dart';

class ShiftReportDialog extends StatefulWidget {
  final Shift shift;
  final double? cashRevenue;
  final double? cardRevenue;

  const ShiftReportDialog({
    super.key,
    required this.shift,
    this.cashRevenue,
    this.cardRevenue,
  });

  @override
  State<ShiftReportDialog> createState() => _ShiftReportDialogState();
}

class _ShiftReportDialogState extends State<ShiftReportDialog> {
  late final Future<String> _zReportFuture;

  @override
  void initState() {
    super.initState();
    _zReportFuture = _buildReportText();
  }

  /// نفس النص يظهر على الشاشة ويُطبع ويُشارك لواتساب — بناء واحد غير متزامن
  /// يحسب عدد من سجّلوا حضورهم في هذه الوردية (عمود shiftId).
  Future<String> _buildReportText() async {
    final profile = sl<GymProfileService>().profile;
    final shiftService = sl<ShiftService>();
    final attendanceCount = await shiftService.countShiftAttendance(widget.shift.id);
    return shiftService.generateZReportText(
      widget.shift,
      profile,
      cashRevenue: widget.cashRevenue,
      cardRevenue: widget.cardRevenue,
      attendanceCount: attendanceCount,
    );
  }

  Future<void> _printZReport(BuildContext context, String zReportText) async {
    final lines = zReportText
        .split('\n')
        .map((l) => l.trimRight())
        .where((l) => l.trim().isNotEmpty)
        .toList();
    // مسافة توقيع على القصاصة الورقية
    lines.insertAll(0, ['تقرير تسليم الوردية']);
    lines.addAll(['', 'توقيع المستلم: ....................', 'توقيع المسلّم:   ....................']);
    var ok = false;
    late final String message;
    try {
      ok = await sl<ThermalPrinterService>().printReceipt(
        jobName: 'Z-Report ${widget.shift.id ?? ''}',
        lines: lines,
        fontSize: 8.5,
      );
      message = ok ? 'تم طباعة تقرير الوردية على الطابعة المكتشفة 🖨️' : 'تعذرت الطباعة';
    } on NoPrinterConnectedException catch (_) {
      message = 'لا توجد طابعة متصلة — ثبّت درايفر الطابعة ثم أعد الكشف من الإعدادات';
    } catch (e) {
      message = 'تعذرت الطباعة: $e';
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: ok ? Colors.green : Colors.orange,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 480),
        constraints: BoxConstraints(maxHeight: PlatformUtils.dialogHeight(context, 700)),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.receipt_long, color: Colors.blueGrey, size: 26),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'تقرير إغلاق الوردية (Z-Report)',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: FutureBuilder<String>(
                future: _zReportFuture,
                builder: (context, snap) {
                  final text = snap.data;
                  if (text == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        text,
                        style: const TextStyle(
                          fontFamily: 'Courier',
                          fontSize: 13,
                          height: 1.5,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            FutureBuilder<String>(
              future: _zReportFuture,
              builder: (context, snap) {
                final zReportText = snap.data ?? '';
                return Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.copy, size: 16),
                        label: const Text('نسخ التقرير'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: zReportText.isEmpty
                            ? null
                            : () {
                                Clipboard.setData(ClipboardData(text: zReportText));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('تم نسخ تقرير الوردية بنجاح! 📋'),
                                    backgroundColor: Colors.blueGrey,
                                  ),
                                );
                              },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.print_rounded, size: 16),
                        label: const Text('طباعة'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: zReportText.isEmpty ? null : () => _printZReport(context, zReportText),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.share, size: 16),
                        label: const Text('واتساب للإدارة'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF25D366),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: zReportText.isEmpty
                            ? null
                            : () async {
                                final urlStr = 'whatsapp://send?text=${Uri.encodeComponent(zReportText)}';
                                final opened = await ExternalLauncher.openUrl(urlStr);
                                if (!opened) {
                                  await Clipboard.setData(ClipboardData(text: zReportText));
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('تم نسخ التقرير للحافظة — افتح واتساب والصقه'),
                                      ),
                                    );
                                  }
                                }
                              },
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
