import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../utils/arabic_text.dart';

/// خدمة تجهيز الإيصالات الحرارية (80mm/58mm) وستيكرات الباركود (50×30mm).
///
/// تُبنى كل المخرجات كـ PDF بعرض ضيق مع تشكيل كامل للنص العربي (نفس
/// التقنية المستخدمة في تقارير PDF داخل التطبيق). الفصل بين [buildLinesPdf]
/// و[printLines] يسمح للطابعة الحرارية المكتشفة تلقائياً بطباعة نفس الملف
/// مباشرة (دون نافذة اختيار طابعة) عبر [ThermalPrinterService].
class ReceiptPdfService {
  ReceiptPdfService._();
  static final ReceiptPdfService instance = ReceiptPdfService._();

  static pw.Font? _cachedFont;

  static PdfPageFormat receiptFormat({int paperWidthMm = 80}) =>
      PdfPageFormat(paperWidthMm * PdfPageFormat.mm, double.infinity, marginAll: 3 * PdfPageFormat.mm);

  static const PdfPageFormat stickerFormat =
      PdfPageFormat(50 * PdfPageFormat.mm, 30 * PdfPageFormat.mm, marginAll: 2 * PdfPageFormat.mm);

  /// خط عربي من خطوط النظام (Windows).
  static Future<pw.Font?> _arabicFont() async {
    if (_cachedFont != null) return _cachedFont;
    const candidates = [
      'C:\\Windows\\Fonts\\tahoma.ttf',
      'C:\\Windows\\Fonts\\arial.ttf',
      'C:\\Windows\\Fonts\\segoeui.ttf',
      'C:\\Windows\\Fonts\\calibri.ttf',
    ];
    for (final path in candidates) {
      try {
        final file = File(path);
        if (file.existsSync()) {
          final bytes = await file.readAsBytes();
          _cachedFont = pw.Font.ttf(ByteData.sublistView(bytes));
          return _cachedFont;
        }
      } catch (e) {
        debugPrint('[ReceiptPdfService] font load failed for $path: $e');
      }
    }
    // احتياطي نهائي: خط Cairo المضمّن في التطبيق — يضمن العربية حتى لو
    // ما وُجد أي خط عربي في مسارات ويندوز المعتادة.
    try {
      final data = await rootBundle.load('assets/fonts/Cairo_regular.ttf');
      _cachedFont = pw.Font.ttf(data);
      return _cachedFont;
    } catch (e) {
      debugPrint('[ReceiptPdfService] bundled Cairo font failed: $e');
    }
    return null;
  }

  static String _t(String value) => ArabicText.shape(value);

  /// يبني الإيصال كملف PDF جاهز للإرسال لأي طابعة (مباشرة أو عبر نافذة طباعة).
  Future<Uint8List> buildLinesPdf({
    required List<String> lines,
    double fontSize = 9,
    int paperWidthMm = 80,
  }) async {
    final font = await _arabicFont();
    final doc = pw.Document(theme: pw.ThemeData.withFont(base: font, bold: font));

    bool isDivider(String l) {
      final t = l.trim();
      return t.isNotEmpty && RegExp(r'^[=\-\*#_]{8,}$').hasMatch(t);
    }

    doc.addPage(
      pw.Page(
        pageFormat: receiptFormat(paperWidthMm: paperWidthMm),
        textDirection: pw.TextDirection.rtl,
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: lines.map((raw) {
            final line = raw;
            if (isDivider(line)) {
              return pw.Divider(thickness: 0.6, color: PdfColors.black, height: 6);
            }
            final trimmed = line.trim();
            if (trimmed.isEmpty) return pw.SizedBox(height: 4);
            final isHeader = trimmed == trimmed.toUpperCase() && !RegExp(r'[a-z]').hasMatch(trimmed);
            return pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 0.5),
              child: pw.Text(
                _t(trimmed),
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: fontSize,
                  fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );

    return doc.save();
  }

  /// طباعة عبر نافذة ويندوز (مسار احتياطي لو الطباعة المباشرة فشلت).
  Future<bool> printLines({
    required String jobName,
    required List<String> lines,
    double fontSize = 9,
    int paperWidthMm = 80,
  }) async {
    try {
      final bytes = await buildLinesPdf(
        lines: lines,
        fontSize: fontSize,
        paperWidthMm: paperWidthMm,
      );
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: jobName,
        format: receiptFormat(paperWidthMm: paperWidthMm),
      );
      return true;
    } catch (e) {
      debugPrint('[ReceiptPdfService] printLines failed: $e');
      return false;
    }
  }

  /// يبني ستيكر باركود 50×30mm كملف PDF جاهز للطباعة المباشرة.
  Future<Uint8List> buildBarcodeStickerPdf({
    required String memberName,
    required String memberCode,
    String? gymName,
  }) async {
    final font = await _arabicFont();
    final doc = pw.Document(theme: pw.ThemeData.withFont(base: font, bold: font));

    doc.addPage(
      pw.Page(
        pageFormat: stickerFormat,
        textDirection: pw.TextDirection.rtl,
        build: (context) => pw.Column(
          mainAxisAlignment: pw.MainAxisAlignment.center,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            if (gymName != null && gymName.trim().isNotEmpty)
              pw.Text(
                _t(gymName.trim()),
                style: const pw.TextStyle(fontSize: 5, color: PdfColors.grey700),
              ),
            pw.SizedBox(height: 2),
            pw.BarcodeWidget(
              barcode: pw.Barcode.code128(),
              data: memberCode,
              width: 44 * PdfPageFormat.mm,
              height: 12 * PdfPageFormat.mm,
              drawText: false,
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              memberCode,
              style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, letterSpacing: 2),
            ),
            pw.SizedBox(height: 1.5),
            pw.Text(
              _t(memberName),
              maxLines: 1,
              style: const pw.TextStyle(fontSize: 7),
            ),
          ],
        ),
      ),
    );

    return doc.save();
  }

  /// طباعة الستيكر عبر نافذة ويندوز (مسار احتياطي).
  Future<bool> printBarcodeSticker({
    required String memberName,
    required String memberCode,
    String? gymName,
    required String jobName,
  }) async {
    try {
      final bytes = await buildBarcodeStickerPdf(
        memberName: memberName,
        memberCode: memberCode,
        gymName: gymName,
      );
      await Printing.layoutPdf(onLayout: (_) async => bytes, name: jobName, format: stickerFormat);
      return true;
    } catch (e) {
      debugPrint('[ReceiptPdfService] printBarcodeSticker failed: $e');
      return false;
    }
  }
}
