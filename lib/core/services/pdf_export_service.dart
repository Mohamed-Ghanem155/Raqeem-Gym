import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../utils/arabic_text.dart';

/// خدمة تصدير التقارير إلى PDF (طباعة/حفظ) مع دعم كامل للعربية.
class PdfExportService {
  final String gymName;
  final String gymAddress;
  final String gymPhone;
  final String slogan;
  final String currency;

  PdfExportService({
    required this.gymName,
    required this.gymAddress,
    required this.gymPhone,
    required this.slogan,
    required this.currency,
  });

  static const PdfColor _primary = PdfColor.fromInt(0xFF1E293B);
  static const PdfColor _accent = PdfColor.fromInt(0xFFFF7643);
  static const PdfColor _lightRow = PdfColor.fromInt(0xFFF1F5F9);

  static pw.Font? _cachedFont;

  /// خط عربي من خطوط النظام (Windows) — يضمن عرضاً صحيحاً للحروف العربية.
  static Future<pw.Font?> _arabicFont() async {
    if (_cachedFont != null) return _cachedFont;
    const candidates = [
      'C:\\Windows\\Fonts\\tahoma.ttf',
      'C:\\Windows\\Fonts\\arial.ttf',
      'C:\\Windows\\Fonts\\segoeui.ttf',
      'C:\\Windows\\Fonts\\calibri.ttf',
    ];
    for (final path in candidates) {
      final file = File(path);
      try {
        if (file.existsSync()) {
          final bytes = await file.readAsBytes();
          _cachedFont = pw.Font.ttf(ByteData.sublistView(bytes));
          return _cachedFont;
        }
      } catch (e) {
        debugPrint('[PdfExportService] font load failed for $path: $e');
      }
    }
    debugPrint('[PdfExportService] No system Arabic font found.');
    return null;
  }

  /// يهيّئ ثيم المستند بخط عربي.
  static Future<pw.ThemeData> _theme() async {
    final font = await _arabicFont();
    if (font == null) return pw.ThemeData.withFont();
    return pw.ThemeData.withFont(
      base: font,
      bold: font,
      italic: font,
      boldItalic: font,
    );
  }

  /// تشكيل النص العربي قبل طباعته.
  static String _t(String value) => ArabicText.shape(value);

  pw.Widget _pageHeader(String title, String subtitle, pw.Font? font) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 8),
      margin: const pw.EdgeInsets.only(bottom: 14),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _primary, width: 2)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          // في RTL: عنوان التقرير يميناً واسم الجيم يساراً
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(_t(title),
                  style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: _accent)),
              if (subtitle.isNotEmpty)
                pw.Text(_t(subtitle), style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(_t(gymName),
                  style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: _primary)),
              if (slogan.isNotEmpty)
                pw.Text(_t(slogan), style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
              if (gymPhone.isNotEmpty)
                pw.Text(_t(gymPhone), style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _buildTable({
    required List<String> headers,
    required List<List<String>> rows,
    List<int> columnWidths = const [],
  }) {
    return pw.Table(
      columnWidths: columnWidths.isEmpty
          ? null
          : {
              for (var i = 0; i < columnWidths.length; i++)
                i: pw.FlexColumnWidth(columnWidths[i].toDouble()),
            },
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _primary),
          children: headers
              .map((h) => pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                    child: pw.Text(
                      _t(h),
                      style: pw.TextStyle(
                          color: PdfColors.white, fontSize: 9.5, fontWeight: pw.FontWeight.bold),
                      textAlign: pw.TextAlign.center,
                    ),
                  ))
              .toList(),
        ),
        ...rows.asMap().entries.map((entry) {
          final isEven = entry.key % 2 == 0;
          return pw.TableRow(
            decoration: pw.BoxDecoration(color: isEven ? PdfColors.white : _lightRow),
            children: entry.value
                .map((c) => pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                      child: pw.Text(_t(c),
                          style: const pw.TextStyle(fontSize: 9), textAlign: pw.TextAlign.center),
                    ))
                .toList(),
          );
        }),
      ],
    );
  }

  pw.Widget _summaryBox(String label, String value, {PdfColor? color}) {
    final c = color ?? _primary;
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: c.shade(0.92),
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: c.shade(0.7), width: 0.6),
      ),
      child: pw.Column(
        children: [
          pw.Text(_t(label), style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey800)),
          pw.SizedBox(height: 4),
          pw.Text(_t(value),
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: c)),
        ],
      ),
    );
  }

  pw.Widget _footer(pw.Context context, String extra) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: PdfColors.grey400, width: 0.5)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            _t('صفحة ${context.pageNumber} من ${context.pagesCount}'),
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
          pw.Text(_t('تاريخ الطباعة: ${DateFormat('dd/MM/yyyy - hh:mm a', 'ar_AE').format(DateTime.now())} $extra'),
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
        ],
      ),
    );
  }

  /// تقرير الحسابات والأداء.
  Future<Uint8List> buildFinancialReportPdf({
    required String startDate,
    required String endDate,
    required double totalIncome,
    required double totalExpenses,
    required double netProfit,
    required int activeMembers,
    required int expiredMembers,
    required List<Map<String, dynamic>> dailyFinancials,
    required Map<String, int> peakDays,
    required Map<String, int> timeSlots,
    required Map<String, int> subscriptionDistribution,
  }) async {
    final theme = await _theme();
    final doc = pw.Document(theme: theme, title: 'تقرير الحسابات', author: gymName);

    doc.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(24, 24, 24, 30),
          textDirection: pw.TextDirection.rtl,
        ),
        header: (context) => context.pageNumber == 1
            ? pw.SizedBox()
            : pw.Container(
                padding: const pw.EdgeInsets.only(bottom: 6),
                margin: const pw.EdgeInsets.only(bottom: 10),
                decoration: const pw.BoxDecoration(
                  border: pw.Border(bottom: pw.BorderSide(color: _primary, width: 1.5)),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(_t(gymName),
                        style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _primary)),
                    pw.Text(_t('تقرير الحسابات ($startDate - $endDate)'),
                        style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                  ],
                ),
              ),
        footer: (context) => _footer(context, ''),
        build: (context) => [
          pw.Theme(
            data: theme,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
          _pageHeader('تقرير الحسابات والأداء', 'الفترة من $startDate إلى $endDate', null),
          pw.SizedBox(height: 6),
          pw.Row(
            children: [
              pw.Expanded(
                  child: _summaryBox('إجمالي الإيرادات', '${totalIncome.toStringAsFixed(2)} $currency',
                      color: const PdfColor.fromInt(0xFF16A34A))),
              pw.SizedBox(width: 8),
              pw.Expanded(
                  child: _summaryBox('إجمالي المصروفات', '${totalExpenses.toStringAsFixed(2)} $currency',
                      color: const PdfColor.fromInt(0xFFDC2626))),
              pw.SizedBox(width: 8),
              pw.Expanded(
                  child: _summaryBox('صافي الأرباح', '${netProfit.toStringAsFixed(2)} $currency', color: _accent)),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Row(
            children: [
              pw.Expanded(child: _summaryBox('الأعضاء النشطون', '$activeMembers')),
              pw.SizedBox(width: 8),
              pw.Expanded(child: _summaryBox('الاشتراكات المنتهية', '$expiredMembers')),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Text(_t('توزيع الإيراد والمصروف اليومي'),
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: _primary)),
          pw.SizedBox(height: 6),
          if (dailyFinancials.isEmpty)
            pw.Text(_t('لا توجد بيانات في هذه الفترة'),
                style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700))
          else
            _buildTable(
              headers: ['التاريخ', 'الإيرادات', 'المصروفات', 'الصافي'],
              rows: dailyFinancials.map((d) {
                final income = (d['income'] as num?)?.toDouble() ?? 0;
                final expense = (d['expense'] as num?)?.toDouble() ?? 0;
                return [
                  '${d['date'] ?? ''}',
                  income.toStringAsFixed(2),
                  expense.toStringAsFixed(2),
                  (income - expense).toStringAsFixed(2),
                ];
              }).toList(),
              columnWidths: [3, 2, 2, 2],
            ),
          pw.SizedBox(height: 16),
          pw.Text(_t('أيام الذروة (بالحضور)'),
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: _primary)),
          pw.SizedBox(height: 6),
          if (peakDays.isEmpty)
            pw.Text(_t('لا توجد بيانات'), style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700))
          else
            _buildTable(
              headers: ['اليوم', 'عدد الحضور'],
              rows: peakDays.entries.map((e) => [e.key, '${e.value}']).toList(),
              columnWidths: [3, 2],
            ),
          pw.SizedBox(height: 16),
          pw.Text(_t('أوقات الذروة (ساعات الحضور)'),
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: _primary)),
          pw.SizedBox(height: 6),
          if (timeSlots.isEmpty)
            pw.Text(_t('لا توجد بيانات'), style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700))
          else
            _buildTable(
              headers: ['الفترة', 'عدد الحضور'],
              rows: timeSlots.entries.map((e) => [e.key, '${e.value}']).toList(),
              columnWidths: [3, 2],
            ),
          pw.SizedBox(height: 16),
          pw.Text(_t('توزيع الاشتراكات'),
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: _primary)),
          pw.SizedBox(height: 6),
          if (subscriptionDistribution.isEmpty)
            pw.Text(_t('لا توجد بيانات'), style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700))
          else
            _buildTable(
              headers: ['نوع الاشتراك', 'العدد'],
              rows: subscriptionDistribution.entries.map((e) => [e.key, '${e.value}']).toList(),
              columnWidths: [3, 2],
            ),
          ]),
            ),
          ],
        )
      );

    return doc.save();
  }

  /// كشف الأعضاء.
  Future<Uint8List> buildMembersReportPdf({
    required List<Map<String, dynamic>> members,
    String title = 'كشف الأعضاء',
  }) async {
    final theme = await _theme();
    final doc = pw.Document(theme: theme, title: title, author: gymName);
    doc.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(24, 24, 24, 30),
          textDirection: pw.TextDirection.rtl,
        ),
        header: (context) => context.pageNumber == 1
            ? pw.SizedBox()
            : pw.Container(
                padding: const pw.EdgeInsets.only(bottom: 6),
                margin: const pw.EdgeInsets.only(bottom: 10),
                decoration: const pw.BoxDecoration(
                  border: pw.Border(bottom: pw.BorderSide(color: _primary, width: 1.5)),
                ),
                child: pw.Text(_t('$gymName — $title'),
                    style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: _primary)),
              ),
        footer: (context) => _footer(context, '— عدد الأعضاء: ${members.length}'),
        build: (context) => [
          pw.Theme(
            data: theme,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
          _pageHeader(title, 'عدد الأعضاء: ${members.length}', null),
          pw.SizedBox(height: 6),
          if (members.isEmpty)
            pw.Text(_t('لا يوجد أعضاء'), style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700))
          else
            _buildTable(
              headers: ['الكود', 'الاسم', 'الهاتف', 'الاشتراك', 'الانتهاء', 'الحالة'],
              rows: members.map((m) {
                return [
                  '${m['code'] ?? '—'}',
                  '${m['name'] ?? '—'}',
                  '${m['phone'] ?? '—'}',
                  '${m['subscriptionType'] ?? '—'}',
                  '${m['endDate'] ?? '—'}',
                  '${m['status'] ?? '—'}',
                ];
              }).toList(),
              columnWidths: [2, 4, 3, 3, 3, 2],
            ),
          ]),
            ),
          ],
        )
      );
    return doc.save();
  }

  /// كشف المدفوعات.
  Future<Uint8List> buildPaymentsReportPdf({
    required List<Map<String, dynamic>> payments,
    required double totalIncome,
    required double totalExpenses,
    String title = 'كشف المدفوعات',
  }) async {
    final theme = await _theme();
    final doc = pw.Document(theme: theme, title: title, author: gymName);
    doc.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(24, 24, 24, 30),
          textDirection: pw.TextDirection.rtl,
        ),
        header: (context) => context.pageNumber == 1
            ? pw.SizedBox()
            : pw.Container(
                padding: const pw.EdgeInsets.only(bottom: 6),
                margin: const pw.EdgeInsets.only(bottom: 10),
                decoration: const pw.BoxDecoration(
                  border: pw.Border(bottom: pw.BorderSide(color: _primary, width: 1.5)),
                ),
                child: pw.Text(_t('$gymName — $title'),
                    style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: _primary)),
              ),
        footer: (context) => _footer(context, ''),
        build: (context) => [
          pw.Theme(
            data: theme,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
          _pageHeader(title, 'عدد الحركات: ${payments.length}', null),
          pw.SizedBox(height: 6),
          pw.Row(
            children: [
              pw.Expanded(
                  child: _summaryBox('إجمالي الإيرادات', '${totalIncome.toStringAsFixed(2)} $currency',
                      color: const PdfColor.fromInt(0xFF16A34A))),
              pw.SizedBox(width: 8),
              pw.Expanded(
                  child: _summaryBox('إجمالي المصروفات', '${totalExpenses.toStringAsFixed(2)} $currency',
                      color: const PdfColor.fromInt(0xFFDC2626))),
              pw.SizedBox(width: 8),
              pw.Expanded(
                  child: _summaryBox('الصافي', '${(totalIncome - totalExpenses).toStringAsFixed(2)} $currency',
                      color: _accent)),
            ],
          ),
          pw.SizedBox(height: 14),
          if (payments.isEmpty)
            pw.Text(_t('لا توجد حركات مالية'), style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700))
          else
            _buildTable(
              headers: ['التاريخ', 'الوصف', 'النوع', 'المبلغ'],
              rows: payments.map((p) {
                final amount = (p['amount'] as num?)?.toDouble() ?? 0;
                return [
                  '${p['date'] ?? ''}',
                  '${p['description'] ?? ''}',
                  '${p['type'] ?? ''}',
                  amount.toStringAsFixed(2),
                ];
              }).toList(),
              columnWidths: [2, 6, 2, 2],
            ),
          ]),
            ),
          ],
        )
      );
    return doc.save();
  }

  /// إيصال/بطاقة عضو.
  Future<Uint8List> buildMemberCardPdf({
    required String memberName,
    required String memberCode,
    String? phone,
    String? subscriptionType,
    String? endDate,
    String? status,
  }) async {
    final theme = await _theme();
    final doc = pw.Document(theme: theme, title: 'بطاقة العضوية', author: gymName);
    doc.addPage(
      pw.Page(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(30),
          textDirection: pw.TextDirection.rtl,
        ),
        build: (context) => pw.Theme(
          data: theme,
          child: pw.Center(
          child: pw.Container(
            width: 320,
            height: 200,
            padding: const pw.EdgeInsets.all(18),
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              borderRadius: pw.BorderRadius.circular(14),
              border: pw.Border.all(color: _primary, width: 2),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(_t(gymName),
                        style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: _primary)),
                    pw.Text(_t(slogan), style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                    pw.SizedBox(height: 8),
                    pw.Text(_t('بطاقة عضوية'),
                        style: pw.TextStyle(fontSize: 11, color: _accent, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _infoRow('الاسم', memberName),
                    _infoRow('الكود', memberCode),
                    if (phone != null && phone.isNotEmpty) _infoRow('الهاتف', phone),
                    if (subscriptionType != null) _infoRow('الاشتراك', subscriptionType),
                    if (endDate != null) _infoRow('ينتهي في', endDate),
                    if (status != null) _infoRow('الحالة', status),
                  ],
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
    return doc.save();
  }

  pw.Widget _infoRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(_t(label), style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
          pw.Text(_t(value), style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
        ],
      ),
    );
  }

  /// تقرير قياسات InBody والتطور البدني كملف ومستند PDF
  Future<Uint8List> buildInBodyReportPdf({
    required String memberName,
    required String date,
    required double weight,
    double? height,
    double? bmi,
    String? bmiCategory,
    double? bodyFatPercentage,
    double? muscleMass,
    double? waterPercentage,
    double? bmr,
    double? chest,
    double? waist,
    double? arms,
    double? thighs,
    String? notes,
  }) async {
    final theme = await _theme();
    final doc = pw.Document(theme: theme, title: 'تقرير InBody', author: gymName);
    doc.addPage(
      pw.Page(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(30),
          textDirection: pw.TextDirection.rtl,
        ),
        build: (context) => pw.Theme(
          data: theme,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _pageHeader('تقرير قياسات InBody والتحول البدني', 'فحص تاريخ $date', null),
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: _lightRow,
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('${_t("المتدرب:")} ${_t(memberName)}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13)),
                    pw.Text('${_t("تاريخ الفحص:")} $date', style: const pw.TextStyle(fontSize: 11)),
                  ],
                ),
              ),
              pw.SizedBox(height: 16),
              pw.Text(_t('المؤشرات الحيوية والبدنية:'), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: _primary)),
              pw.SizedBox(height: 8),
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey300),
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: _primary),
                    children: [
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(_t('القياس'), style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold))),
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(_t('القيمة'), style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold))),
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(_t('ملاحظات'), style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold))),
                    ],
                  ),
                  _tableRow('الوزن الحالي', '$weight كجم', ''),
                  if (height != null && height > 0) _tableRow('الطول', '${height.toStringAsFixed(0)} سم', ''),
                  if (bmi != null) _tableRow('مؤشر كتلة الجسم (BMI)', bmi.toStringAsFixed(1), bmiCategory ?? ''),
                  if (bodyFatPercentage != null) _tableRow('نسبة الدهون', '${bodyFatPercentage.toStringAsFixed(1)}%', ''),
                  if (muscleMass != null) _tableRow('الكتلة العضلية', '${muscleMass.toStringAsFixed(1)} كجم', ''),
                  if (waterPercentage != null) _tableRow('نسبة السوائل والماء', '${waterPercentage.toStringAsFixed(1)}%', ''),
                  if (bmr != null) _tableRow('معدل الحرق الأساسي (BMR)', '${bmr.toStringAsFixed(0)} سعرة/يوم', ''),
                  if (chest != null) _tableRow('محيط الصدر', '$chest سم', ''),
                  if (waist != null) _tableRow('محيط الخصر', '$waist سم', ''),
                  if (arms != null) _tableRow('محيط الذراع', '$arms سم', ''),
                  if (thighs != null) _tableRow('محيط الفخذ', '$thighs سم', ''),
                ],
              ),
              if (notes != null && notes.isNotEmpty) ...[
                pw.SizedBox(height: 14),
                pw.Text(_t('توصيات الكابتن والمدرب:'), style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: _primary)),
                pw.SizedBox(height: 4),
                pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.amber50,
                    border: pw.Border.all(color: PdfColors.amber200),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Text(_t(notes), style: const pw.TextStyle(fontSize: 10)),
                ),
              ],
              pw.Spacer(),
              pw.Divider(color: _primary),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(_t('صحتك ولياقتك أولويتنا دائماً 💪'), style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                  pw.Text(_t(gymPhone), style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return doc.save();
  }

  pw.TableRow _tableRow(String label, String value, String note) {
    return pw.TableRow(
      children: [
        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(_t(label))),
        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(_t(value), style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(_t(note), style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700))),
      ],
    );
  }

  /// إيصال سداد مالي رسمي PDF
  Future<Uint8List> buildReceiptPdf({
    required String receiptNumber,
    required String date,
    required String memberName,
    String? memberPhone,
    required String description,
    required double amount,
    required String paymentMethod,
    required String type,
  }) async {
    final theme = await _theme();
    final doc = pw.Document(theme: theme, title: 'إيصال دفع', author: gymName);
    doc.addPage(
      pw.Page(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a5,
          margin: const pw.EdgeInsets.all(20),
          textDirection: pw.TextDirection.rtl,
        ),
        build: (context) => pw.Theme(
          data: theme,
          child: pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _primary, width: 1.5),
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(_t(gymName), style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: _primary)),
                        pw.Text(_t(slogan), style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                      ],
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(_t('إيصال دفع رسمي'), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: _accent)),
                        pw.Text(receiptNumber, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                        pw.Text(date, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                      ],
                    ),
                  ],
                ),
                pw.Divider(height: 16),
                _infoRow('المستلم / العضو', memberName),
                if (memberPhone != null && memberPhone.isNotEmpty) _infoRow('رقم الهاتف', memberPhone),
                _infoRow('البيان / الوصف', description),
                _infoRow('طريقة السداد', paymentMethod),
                _infoRow('نوع المعاملة', type),
                pw.Divider(height: 16),
                pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: _lightRow,
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(_t('المبلغ الإجمالي المدفوع:'), style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                      pw.Text('${amount.toStringAsFixed(2)} ${_t(currency)}', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: _accent)),
                    ],
                  ),
                ),
                pw.Spacer(),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(_t('توقيع الإدارة / الختم'), style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                    pw.Text(_t(gymPhone), style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return doc.save();
  }

  /// إيصال مبيعات البوفيه (POS) رسمي PDF
  Future<Uint8List> buildPosReceiptPdf({
    required String orderNumber,
    required String date,
    required String time,
    required String customerName,
    required String paymentMethod,
    required List<Map<String, dynamic>> items,
    required double totalAmount,
    required double discount,
    required double paidAmount,
    double? receivedAmount,
    double changeAmount = 0,
    double remainingAmount = 0,
    String? notes,
  }) async {
    final theme = await _theme();
    final doc = pw.Document(theme: theme, title: 'إيصال مبيعات البوفيه', author: gymName);
    doc.addPage(
      pw.Page(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a5,
          margin: const pw.EdgeInsets.all(20),
          textDirection: pw.TextDirection.rtl,
        ),
        build: (context) => pw.Theme(
          data: theme,
          child: pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _primary, width: 1.5),
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(_t(gymName), style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: _primary)),
                        if (slogan.isNotEmpty)
                          pw.Text(_t(slogan), style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                      ],
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(_t('فاتورة مبيعات البوفيه'), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: _accent)),
                        pw.Text(orderNumber, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                        pw.Text('$date $time', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                      ],
                    ),
                  ],
                ),
                pw.Divider(height: 14),
                _infoRow('العميل', customerName),
                _infoRow('طريقة السداد', paymentMethod),
                pw.SizedBox(height: 10),
                pw.Table(
                  border: pw.TableBorder.all(color: PdfColors.grey300),
                  children: [
                    pw.TableRow(
                      decoration: const pw.BoxDecoration(color: _primary),
                      children: [
                        pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(_t('الصنف'), style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 9))),
                        pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(_t('الكمية'), style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 9))),
                        pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(_t('السعر'), style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 9))),
                        pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(_t('الإجمالي'), style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 9))),
                      ],
                    ),
                    ...items.map((item) => pw.TableRow(
                      children: [
                        pw.Padding(padding: const pw.EdgeInsets.all(4), child: pw.Text(_t(item['name']?.toString() ?? ''), style: const pw.TextStyle(fontSize: 8))),
                        pw.Padding(padding: const pw.EdgeInsets.all(4), child: pw.Text(item['quantity']?.toString() ?? '', style: const pw.TextStyle(fontSize: 8))),
                        pw.Padding(padding: const pw.EdgeInsets.all(4), child: pw.Text(item['price']?.toString() ?? '', style: const pw.TextStyle(fontSize: 8))),
                        pw.Padding(padding: const pw.EdgeInsets.all(4), child: pw.Text('${item['subtotal']} ${_t(currency)}', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold))),
                      ],
                    )),
                  ],
                ),
                pw.SizedBox(height: 10),
                _infoRow('المجموع', '${totalAmount.toStringAsFixed(2)} ${_t(currency)}'),
                if (discount > 0)
                  _infoRow('الخصم', '- ${discount.toStringAsFixed(2)} ${_t(currency)}'),
                _infoRow('الصافي المطلوب',
                    '${(totalAmount - discount).toStringAsFixed(2)} ${_t(currency)}'),
                pw.Container(
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    color: _lightRow,
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(_t('المدفوع:'), style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                      pw.Text('${paidAmount.toStringAsFixed(2)} ${_t(currency)}', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _accent)),
                    ],
                  ),
                ),
                pw.SizedBox(height: 6),
                _infoRow('المستلم',
                    '${(receivedAmount ?? paidAmount).toStringAsFixed(2)} ${_t(currency)}'),
                if (changeAmount > 0.001) ...[
                  pw.SizedBox(height: 6),
                  _infoRow('الباقي للعميل',
                      '${changeAmount.toStringAsFixed(2)} ${_t(currency)}'),
                ],
                if (remainingAmount > 0.001) ...[
                  pw.SizedBox(height: 6),
                  _infoRow('باقي على العميل', '${remainingAmount.toStringAsFixed(2)} ${_t(currency)}'),
                ],
                if (notes != null && notes.isNotEmpty) ...[
                  pw.SizedBox(height: 6),
                  pw.Text('${_t("ملاحظات:")} ${_t(notes)}', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                ],
                pw.Spacer(),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(_t('نتمنى لكم تمريناً ممتعاً 💪'), style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                    if (gymPhone.isNotEmpty) pw.Text(_t(gymPhone), style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return doc.save();
  }

  /// يحفظ الملف في مسار محدد.
  Future<File> savePdfToFile(Uint8List bytes, String filePath) async {
    final file = File(filePath);
    await file.writeAsBytes(bytes);
    return file;
  }

  /// يفتح نافذة الطباعة (أو الحفظ كـ PDF عبر طابعة النظام).
  Future<bool> printPdf(Uint8List bytes, String jobName) async {
    try {
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: jobName,
      );
      return true;
    } catch (e) {
      debugPrint('[PdfExportService] print failed: $e');
      return false;
    }
  }

  /// يشارك الملف (فتح بمشارك النظام).
  Future<bool> sharePdf(Uint8List bytes, String fileName) async {
    try {
      await Printing.sharePdf(bytes: bytes, filename: fileName);
      return true;
    } catch (e) {
      debugPrint('[PdfExportService] share failed: $e');
      return false;
    }
  }
}
