import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import '../services/media_share_service.dart';
import '../utils/platform_utils.dart';
import '../utils/external_launcher.dart';
import '../utils/export_directory.dart';

class MediaShareDialog extends StatefulWidget {
  final String title;
  final String? subtitle;
  final String memberName;
  final String? recipientPhone;
  final String fileNamePrefix;
  final Future<Uint8List> Function() getPdfBytes;
  final Future<Uint8List?> Function()? getPngBytes;
  final String whatsAppTextMessage;

  const MediaShareDialog({
    super.key,
    required this.title,
    this.subtitle,
    required this.memberName,
    this.recipientPhone,
    required this.fileNamePrefix,
    required this.getPdfBytes,
    this.getPngBytes,
    required this.whatsAppTextMessage,
  });

  static Future<void> show(
    BuildContext context, {
    required String title,
    String? subtitle,
    required String memberName,
    String? recipientPhone,
    required String fileNamePrefix,
    required Future<Uint8List> Function() getPdfBytes,
    Future<Uint8List?> Function()? getPngBytes,
    required String whatsAppTextMessage,
  }) {
    return showDialog(
      context: context,
      builder: (ctx) => MediaShareDialog(
        title: title,
        subtitle: subtitle,
        memberName: memberName,
        recipientPhone: recipientPhone,
        fileNamePrefix: fileNamePrefix,
        getPdfBytes: getPdfBytes,
        getPngBytes: getPngBytes,
        whatsAppTextMessage: whatsAppTextMessage,
      ),
    );
  }

  @override
  State<MediaShareDialog> createState() => _MediaShareDialogState();
}

class _MediaShareDialogState extends State<MediaShareDialog> {
  final _service = MediaShareService.instance;
  bool _isProcessing = false;
  String _statusMessage = '';

  Future<Uint8List?> _obtainPngBytes() async {
    if (widget.getPngBytes != null) {
      final img = await widget.getPngBytes!();
      if (img != null && img.isNotEmpty) return img;
    }
    // Fallback: Rasterize from PDF
    final pdf = await widget.getPdfBytes();
    return await _service.rasterPdfToPng(pdf);
  }

  String _generateFileName(String extension) {
    final nowStr = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final cleanName = widget.memberName.replaceAll(RegExp(r'[^a-zA-Z0-9_\u0600-\u06FF]'), '_');
    return '${widget.fileNamePrefix}_${cleanName}_$nowStr.$extension';
  }

  Future<void> _sendAsImageViaWhatsApp() async {
    setState(() {
      _isProcessing = true;
      _statusMessage = 'جاري إعداد صورة عالية الجودة...';
    });

    try {
      final pngBytes = await _obtainPngBytes();
      if (pngBytes == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر تحويل البيانات إلى صورة'), backgroundColor: Colors.red),
        );
        return;
      }

      final fileName = _generateFileName('png');
      final file = await _service.saveBytesToFile(bytes: pngBytes, fileName: fileName);

      await _service.copyImageToClipboardAndOpenWhatsApp(
        imageFile: file,
        rawPhone: widget.recipientPhone,
        caption: 'إليك ${widget.title} الخاصة بك من الجيم 🏋️',
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '✅ تم حفظ الصورة ونسخها للحافظة! يمكنك لصقها الآن في واتساب (Ctrl+V) مباشرة:\n${file.path}',
          ),
          backgroundColor: Colors.green.shade800,
          duration: const Duration(seconds: 6),
          action: SnackBarAction(
            label: 'فتح المجلد',
            textColor: Colors.amber,
            onPressed: () => _service.openFolder(file),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطأ أثناء إرسال الصورة: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _saveImageLocally() async {
    setState(() {
      _isProcessing = true;
      _statusMessage = 'جاري حفظ الصورة...';
    });

    try {
      final pngBytes = await _obtainPngBytes();
      if (pngBytes == null) return;

      final dir = await pickExportDirectory(dialogTitle: 'اختر مجلد حفظ الصورة');
      if (dir == null) return;

      final fileName = _generateFileName('png');
      final file = File(exportFilePath(dir, fileName));
      await file.writeAsBytes(pngBytes);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ تم حفظ الصورة بنجاح في:\n${file.path}'),
          backgroundColor: Colors.green,
          action: SnackBarAction(
            label: 'عرض الصورة',
            textColor: Colors.amber,
            onPressed: () => _service.openFile(file),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل حفظ الصورة: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _sharePdfDocument() async {
    setState(() {
      _isProcessing = true;
      _statusMessage = 'جاري إعداد ملف المستند (PDF)...';
    });

    try {
      final pdfBytes = await widget.getPdfBytes();
      final fileName = _generateFileName('pdf');
      await _service.sharePdf(pdfBytes: pdfBytes, fileName: fileName);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل مشاركة المستند: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _savePdfLocally() async {
    setState(() {
      _isProcessing = true;
      _statusMessage = 'جاري حفظ ملف PDF...';
    });

    try {
      final pdfBytes = await widget.getPdfBytes();
      final dir = await pickExportDirectory(dialogTitle: 'اختر مجلد حفظ ملف PDF');
      if (dir == null) return;

      final fileName = _generateFileName('pdf');
      final file = File(exportFilePath(dir, fileName));
      await file.writeAsBytes(pdfBytes);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ تم حفظ ملف PDF بنجاح في:\n${file.path}'),
          backgroundColor: Colors.green,
          action: SnackBarAction(
            label: 'فتح الملف',
            textColor: Colors.amber,
            onPressed: () => _service.openFile(file),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل حفظ ملف PDF: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _printDocument() async {
    try {
      final pdfBytes = await widget.getPdfBytes();
      final fileName = _generateFileName('pdf');
      await Printing.layoutPdf(onLayout: (_) async => pdfBytes, name: fileName);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل الطباعة: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _sendTextMessage() async {
    final phone = widget.recipientPhone;
    if (phone == null || phone.trim().isEmpty) {
      Clipboard.setData(ClipboardData(text: widget.whatsAppTextMessage));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم نسخ النص إلى الحافظة (لا يوجد رقم هاتف مسجل)'), backgroundColor: Colors.green),
      );
      return;
    }

    var clean = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (clean.startsWith('0')) {
      clean = '2$clean';
    } else if (!clean.startsWith('2')) {
      clean = '2$clean';
    }

    final url = 'https://wa.me/$clean?text=${Uri.encodeComponent(widget.whatsAppTextMessage)}';
    await ExternalLauncher.openUrl(url);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 540),
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.deepPurple.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.share_rounded, color: Colors.deepPurple, size: 26),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('مشاركة وإرسال ${widget.title} 🚀', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          Text(
                            widget.subtitle ?? 'اختر إرسال كصورة عالية الدقة أو كملف ومستند PDF أو كنص',
                            style: const TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                        ],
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

              // Recipient banner
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.withValues(alpha: 0.15)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.person_rounded, size: 18, color: Colors.deepPurple),
                        const SizedBox(width: 6),
                        Text('المستلم: ${widget.memberName}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      ],
                    ),
                    if (widget.recipientPhone != null && widget.recipientPhone!.isNotEmpty)
                      Row(
                        children: [
                          const Icon(Icons.phone_rounded, size: 14, color: Colors.grey),
                          const SizedBox(width: 4),
                          Text(widget.recipientPhone!, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (_isProcessing)
                Container(
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                      const SizedBox(width: 12),
                      Text(_statusMessage, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    ],
                  ),
                ),

              // Section 1: Image Option (PNG Image)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.indigo.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.indigo.withValues(alpha: 0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.image_rounded, color: Colors.indigo, size: 20),
                        SizedBox(width: 8),
                        Text('إرسال ومشاركة كصورة (PNG Image) 📸', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.indigo)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'تحويل البطاقة أو الإيصال إلى صورة ملونة عالية الجودة مع إمكانية لصقها فوراً في واتساب',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.indigo.shade700,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            icon: const Icon(Icons.send_rounded, size: 16),
                            label: const Text('إرسال كصورة عبر واتساب 📲'),
                            onPressed: _isProcessing ? null : _sendAsImageViaWhatsApp,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 10)),
                            icon: const Icon(Icons.save_alt_rounded, size: 16),
                            label: const Text('حفظ كصورة'),
                            onPressed: _isProcessing ? null : _saveImageLocally,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Section 2: PDF Document Option
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.picture_as_pdf_rounded, color: Colors.red, size: 20),
                        SizedBox(width: 8),
                        Text('إرسال ومشاركة كملف ومستند (PDF File) 📄', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.red)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'مستند رسمي منسق بصيغة PDF للطباعة أو الإرسال كملف مرفق عبر واتساب أو البريد',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red.shade700,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            icon: const Icon(Icons.share_rounded, size: 16),
                            label: const Text('مشاركة ملف PDF 📤'),
                            onPressed: _isProcessing ? null : _sharePdfDocument,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 10)),
                            icon: const Icon(Icons.save_alt_rounded, size: 16),
                            label: const Text('حفظ PDF'),
                            onPressed: _isProcessing ? null : _savePdfLocally,
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          icon: const Icon(Icons.print_rounded, size: 18),
                          tooltip: 'طباعة فورية',
                          onPressed: _isProcessing ? null : _printDocument,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Section 3: Text Message Option
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF25D366).withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF25D366).withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.chat_bubble_outline_rounded, color: Color(0xFF1EBE5D), size: 20),
                        SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('إرسال نصي سريع عبر واتساب 💬', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F7A3A))),
                            Text('إرسال تفاصيل البيانات كرسالة نصية مباشرة', style: TextStyle(fontSize: 10, color: Colors.grey)),
                          ],
                        ),
                      ],
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF25D366),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      ),
                      icon: const Icon(Icons.send_rounded, size: 15),
                      label: const Text('إرسال نصي'),
                      onPressed: _sendTextMessage,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('إغلاق'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
