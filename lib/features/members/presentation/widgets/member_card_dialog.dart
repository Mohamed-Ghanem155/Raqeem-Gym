import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/utils/export_directory.dart';
import 'package:intl/intl.dart';
import '../../domain/entities/member.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/services/pdf_export_service.dart';
import '../../../../core/services/thermal_printer_service.dart';
import '../../../../injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';
import '../../../../core/widgets/media_share_dialog.dart';
import '../../../../core/services/media_share_service.dart';

class MemberCardDialog extends StatelessWidget {
  final Member member;
  final GlobalKey _cardKey = GlobalKey();

  MemberCardDialog({super.key, required this.member});

  String _formatCardWhatsAppMessage() {
    final profile = sl<GymProfileService>().current;
    final code = member.code ?? member.id?.toString() ?? '';
    final buffer = StringBuffer();
    buffer.writeln('🪪 *بطاقة العضوية الرقمية - ${profile.gymName}*');
    buffer.writeln('------------------------------------');
    buffer.writeln('👤 اسم العضو: ${member.name}');
    buffer.writeln('🎟️ كود العضوية: $code');
    buffer.writeln('📋 نوع الاشتراك: ${member.subscriptionType}');
    buffer.writeln('📅 تاريخ الانتهاء: ${member.endDate}');
    buffer.writeln('⚡ الحالة: ${member.status}');
    if (member.trainingProgram != null && member.trainingProgram!.isNotEmpty) {
      buffer.writeln('🏋️ البرنامج التدريبي: ${member.trainingProgram}');
    }
    buffer.writeln('------------------------------------');
    buffer.writeln('احتفظ بكود العضوية ($code) لتسجيل الحضور السريع عند الدخول! 💪🔥');
    buffer.writeln(profile.slogan);
    if (profile.phone.isNotEmpty) {
      buffer.writeln('📞 للاستفسار: ${profile.phone}');
    }
    return buffer.toString();
  }

  void _copyCardData(BuildContext context) {
    Clipboard.setData(ClipboardData(text: _formatCardWhatsAppMessage()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم نسخ بيانات بطاقة العضوية بنجاح!'), backgroundColor: Colors.green),
    );
  }

  /// تصدير بطاقة العضوية إلى ملف PDF.
  Future<void> _exportCardPdf(BuildContext context) async {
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

      final code = member.code ?? member.id?.toString() ?? '-';
      final bytes = await service.buildMemberCardPdf(
        memberName: member.name,
        memberCode: code,
        phone: member.phone,
        subscriptionType: member.subscriptionType,
        endDate: member.endDate,
        status: member.status,
      );

      if (!context.mounted) return;
      final nowStr = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName = 'بطاقة_عضوية_${code}_$nowStr.pdf';

      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.picture_as_pdf_rounded, color: Colors.redAccent),
              SizedBox(width: 8),
              Text('بطاقة العضوية'),
            ],
          ),
          content: const Text('اختر طريقة حفظ البطاقة:', style: TextStyle(fontSize: 13)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, 'cancel'), child: const Text('إلغاء')),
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
        final dir = await pickExportDirectory(dialogTitle: 'اختر مجلد حفظ البطاقة');
        if (dir == null) return;
        final saved = await service.savePdfToFile(bytes, exportFilePath(dir, fileName));
        messenger.showSnackBar(
          SnackBar(content: Text('✅ تم حفظ البطاقة بنجاح: ${saved.path}'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('❌ فشل تصدير البطاقة: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _printBarcodeSticker(BuildContext context) async {
    final code = member.code ?? member.id?.toString() ?? '';
    final messenger = ScaffoldMessenger.of(context);
    if (code.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('هذا العضو لا يملك كوداً يطبع على الستيكر'), backgroundColor: Colors.orange),
      );
      return;
    }
    final profile = sl<GymProfileService>().current;
    var ok = false;
    late final String message;
    try {
      ok = await sl<ThermalPrinterService>().printBarcodeSticker(
        memberName: member.name,
        memberCode: code,
        gymName: profile.gymName,
        jobName: 'ستيكر $code',
      );
      message = ok ? 'تمت طباعة الستيكر على الطابعة المكتشفة 🖨️' : 'تعذرت طباعة الستيكر';
    } on NoPrinterConnectedException catch (_) {
      message = 'لا توجد طابعة متصلة — ثبّت درايفر الطابعة ثم أعد الكشف من الإعدادات';
    } catch (e) {
      message = 'تعذرت طباعة الستيكر: $e';
    }
    if (!context.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: ok ? Colors.green : Colors.orange,
      ),
    );
  }

  void _openMediaShareOptions(BuildContext context) {
    final code = member.code ?? member.id?.toString() ?? '-';
    final profile = sl<GymProfileService>().profile;
    final pdfService = PdfExportService(
      gymName: profile.gymName,
      gymAddress: profile.address,
      gymPhone: profile.phone,
      slogan: profile.slogan,
      currency: profile.currency,
    );

    MediaShareDialog.show(
      context,
      title: 'بطاقة العضوية الرقمية',
      subtitle: 'إرسال البطاقة كصورة ملونة عالية الجودة أو ملف PDF أو نص',
      memberName: member.name,
      recipientPhone: member.phone,
      fileNamePrefix: 'بطاقة_عضوية',
      getPdfBytes: () => pdfService.buildMemberCardPdf(
        memberName: member.name,
        memberCode: code,
        phone: member.phone,
        subscriptionType: member.subscriptionType,
        endDate: member.endDate,
        status: member.status,
      ),
      getPngBytes: () => MediaShareService.instance.captureWidgetToPng(_cardKey),
      whatsAppTextMessage: _formatCardWhatsAppMessage(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final code = member.code ?? member.id?.toString() ?? '-';
    final isFrozen = member.status == 'مجمد';
    final isActive = member.status == 'نشط';

    Color statusColor;
    String statusText;
    if (isFrozen) {
      statusColor = Colors.cyanAccent;
      statusText = 'مجمد ❄️';
    } else if (isActive) {
      statusColor = Colors.greenAccent;
      statusText = 'نشط ✅';
    } else {
      statusColor = Colors.redAccent;
      statusText = 'منتهي ⚠️';
    }

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 520),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Top Bar
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.badge_rounded, color: AppTheme.accentColor, size: 24),
                    SizedBox(width: 8),
                    Text(
                      'بطاقة العضوية الرقمية (Digital Pass)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Card Simulator
            RepaintBoundary(
              key: _cardKey,
              child: Container(
                width: PlatformUtils.dialogWidth(context, 470),
                height: 270,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF0F172A),
                    Color(0xFF1E293B),
                    Color(0xFF0F172A),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
                border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
              ),
              child: Stack(
                children: [
                  // Subtle watermark gym icon in background
                  Positioned(
                    bottom: -20,
                    left: -20,
                    child: Opacity(
                      opacity: 0.05,
                      child: Icon(Icons.fitness_center_rounded, size: 200, color: Colors.white),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Header Row of the Card
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.amber.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
                                ),
                                child: const Icon(Icons.fitness_center, color: Colors.amber, size: 20),
                              ),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    sl<GymProfileService>().current.gymName.toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 16,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                  Text(
                                    sl<GymProfileService>().current.slogan,
                                    style: const TextStyle(
                                      color: Colors.amber,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 9,
                                      letterSpacing: 1.5,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          // Chip Icon
                          const Icon(Icons.nfc_rounded, color: Colors.white54, size: 28),
                        ],
                      ),

                      // Member Name & Code
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: Colors.white.withValues(alpha: 0.1),
                            child: Text(
                              member.name.isNotEmpty ? member.name[0] : '?',
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  member.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 19,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    Text(
                                      'كود: $code',
                                      style: TextStyle(
                                        color: Colors.cyanAccent.shade100,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: statusColor.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                                      ),
                                      child: Text(
                                        statusText,
                                        style: TextStyle(
                                          color: statusColor,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      // Footer Row: Barcode simulation & Expiry date
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          // Barcode representation
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _buildBarcodeLines(code),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                code,
                                style: const TextStyle(color: Colors.white54, fontSize: 10, letterSpacing: 2),
                              ),
                            ],
                          ),
                          // Details (Sub type & valid until)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                member.subscriptionType,
                                style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'صالح حتى: ${member.endDate}',
                                style: const TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

            const SizedBox(height: 12),

            // ستيكر الباركود (50×30mm) للصقه على ميدالية المفاتيح/الكارنيه
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _printBarcodeSticker(context),
                icon: const Icon(Icons.qr_code_2_rounded, size: 16),
                label: const Text('طباعة ستيكر الباركود (50×30mm)'),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: Colors.grey.shade400),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Actions Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _copyCardData(context),
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('نسخ البيانات'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _exportCardPdf(context),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                    label: const Text('حفظ بطاقة PDF'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _openMediaShareOptions(context),
                    icon: const Icon(Icons.share_rounded, size: 16),
                    label: const Text('مشاركة (صورة / ملف) 🚀'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF25D366),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBarcodeLines(String text) {
    // Generate clean visual barcode stripes
    final bars = <Widget>[];
    final seed = text.hashCode.abs();
    for (int i = 0; i < 28; i++) {
      final isThick = ((seed >> (i % 16)) & 1) == 1;
      bars.add(
        Container(
          width: isThick ? 2.5 : 1.2,
          height: 22,
          color: Colors.black87,
          margin: const EdgeInsets.symmetric(horizontal: 1),
        ),
      );
    }
    return Row(mainAxisSize: MainAxisSize.min, children: bars);
  }
}
