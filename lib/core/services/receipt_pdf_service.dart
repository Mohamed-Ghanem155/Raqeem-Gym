import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../utils/arabic_text.dart';

/// خدمة طباعة الإيصالات الحرارية (80mm) وستيكرات الباركود (50×30mm).
///
/// تُبنى كل المخرجات كـ PDF بعرض ضيق مع تشكيل كامل للنص العربي (نفس
/// التقنية المستخدمة في تقارير PDF داخل التطبيق)، وتُرسل عبر
/// `Printing.layoutPdf` (طابعة ويندوز الافتراضية — اختر الطابعة من
/// نافذة الطباعة أو ثبّتها كافتراضية لتعمل تلقائياً مع زرا «طباعة»).
class ReceiptPdfService {
  ReceiptPdfService._();
  static final ReceiptPdfService instance = ReceiptPdfService._();

  static pw.Font? _cachedFont;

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
    return null;
  }

  static String _t(String value) => ArabicText.shape(value);

  /// طباعة نص حراري 80mm (غير مُعرّف مسبقاً) — كل سطر يُشكَّل ويُطبع RTL.
  ///
  /// أسطر فاصلة مثل '====...' تُطبع كخط متصل بدل نص (أجمل بصرياً على الورق).
  Future<bool> printLines({
    required String jobName,
    required List<String> lines,
    String fontFamily = '',
    double fontSize = 9,
  }) async {
    try {
      final font = await _arabicFont();
      final doc = pw.Document(theme: pw.ThemeData.withFont(base: font, bold: font));
      const pageFormat = PdfPageFormat(80 * PdfPageFormat.mm, double.infinity, marginAll: 3 * PdfPageFormat.mm);

      bool isDivider(String l) {
        final t = l.trim();
        return t.isNotEmpty && RegExp(r'^[=\-\*#_]{8,}$').hasMatch(t);
      }

      doc.addPage(
        pw.Page(
          pageFormat: pageFormat,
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

      final bytes = await doc.save();
      await Printing.layoutPdf(onLayout: (_) async => bytes, name: jobName);
      return true;
    } catch (e) {
      debugPrint('[ReceiptPdfService] printLines failed: $e');
      return false;
    }
  }

  /// طباعة ستيكر باركود 50×30mm — كود Code128 + اسم/كود المشترك.
  Future<bool> printBarcodeSticker({
    required String memberName,
    required String memberCode,
    String? gymName,
    required String jobName,
  }) async {
    try {
      final font = await _arabicFont();
      final doc = pw.Document(theme: pw.ThemeData.withFont(base: font, bold: font));
      const pageFormat = PdfPageFormat(50 * PdfPageFormat.mm, 30 * PdfPageFormat.mm, marginAll: 2 * PdfPageFormat.mm);

      doc.addPage(
        pw.Page(
          pageFormat: pageFormat,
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

      final bytes = await doc.save();
      await Printing.layoutPdf(onLayout: (_) async => bytes, name: jobName);
      return true;
    } catch (e) {
      debugPrint('[ReceiptPdfService] printBarcodeSticker failed: $e');
      return false;
    }
  }
}
