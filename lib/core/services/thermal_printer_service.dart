import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:printing/printing.dart';
import 'package:sqflite/sqflite.dart';
import 'package:win32/win32.dart';

import '../utils/input_validators.dart';
import 'receipt_pdf_service.dart';

/// يُرمى عندما لا توجد أي طابعة فعلية (طابعات OneNote/PDF مستبعدة).
class NoPrinterConnectedException implements Exception {
  const NoPrinterConnectedException();

  @override
  String toString() => 'لا توجد طابعة متصلة';
}

/// ربط الطابعة الحرارية (Xprinter XP-80/USB) دون نافذة اختيار طابعة.
///
/// 1) يكتشف طابعة الإيصالات تلقائياً من قائمة طابعات ويندوز (الاسم قد يختلف:
///    "XP-80"، "XP-80 (300DPI)"، "Xprinter"، "POS-80"...) ويحفظ الاختيار في
///    `app_settings` ليُستخدم بعد إقلاع التطبيق.
/// 2) يطبع الإيصال كـ PDF عربي مشكّل مباشرة على الطابعة المكتشفة.
/// 3) يرسل أوامر ESC/POS خام عبر Spooler ويندوز (win32) لقص الورق وفتح درج
///    الكاشير الموصول بالطابعة (Kick port). لا يوجد أي كود هاردوير مستقل للدرج.
class ThermalPrinterService {
  ThermalPrinterService({required Database database}) : _db = database;

  final Database _db;

  static const _nameKey = 'thermal_printer_name';
  static const _drawerPortKey = 'thermal_drawer_port';
  static const _autoCutKey = 'thermal_auto_cut';
  static const _paperKey = 'thermal_paper_mm';
  static const _networkKey = 'thermal_network_printer';

  /// أسماء طابعات الإيصالات الشائعة — المطابقة غير حساسة للحالة.
  static final RegExp thermalNamePattern = RegExp(
    r'xprinter|xp[\s_\-]?(58|76|80|110)|epson\s?tm|star\s?tsp|bixolon|'
    r'pos[\s_\-]?80|80\s?mm|58\s?mm|thermal',
    caseSensitive: false,
  );

  /// طابعات وهمية لا تصلح للإيصالات حتى لو كانت هي الطابعة الافتراضية.
  static final RegExp virtualPrinterPattern = RegExp(
    r'microsoft print to pdf|print to file|microsoft xps|onenote|fax|pdf|cloud|virtual',
    caseSensitive: false,
  );

  static bool isVirtualPrinterName(String name) => virtualPrinterPattern.hasMatch(name);

  static bool isThermalPrinterName(String name) =>
      thermalNamePattern.hasMatch(name) && !isVirtualPrinterName(name);

  Future<String?> _read(String key) async {
    final rows = await _db.query(
      'app_settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> _write(String key, String value) async {
    await _db.insert(
      'app_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// قائمة الطابعات المتاحة فعلياً على الجهاز.
  Future<List<Printer>> availablePrinters() async {
    try {
      final all = await Printing.listPrinters();
      // استبعاد OneNote / Print-to-PDF / XPS / Fax حتى لو كانت هي "الطابعة الوحيدة"
      // في ويندوز — إرسال الإيصال لها بيفتح نوافذ غريبة بدل ما يطبع.
      return all
          .where((p) => p.isAvailable && !isVirtualPrinterName(p.name))
          .toList();
    } catch (e) {
      debugPrint('[ThermalPrinter] listPrinters failed: $e');
      return <Printer>[];
    }
  }

  /// الكشف التلقائي: اسم محفوظ → مطابقة اسم طابعة حرارية → أول طابعة فعلية.
  /// [refresh] يتجاهل الاسم المحفوظ ويعيد الكشف من الصفر.
  Future<Printer?> detectPrinter({bool refresh = false}) async {
    final printers = await availablePrinters();
    if (printers.isEmpty) return null;

    if (!refresh) {
      final cached = await _read(_nameKey);
      if (cached != null && cached.isNotEmpty) {
        for (final printer in printers) {
          if (printer.name == cached || printer.url == cached) return printer;
        }
      }
    }

    Printer? chosen;
    for (final printer in printers) {
      if (isThermalPrinterName('${printer.name} ${printer.model ?? ''}')) {
        chosen = printer;
        break;
      }
    }
    // لا نرجّع لطابعة وهمية كحل أخير: لو مفيش طابعة فعلية، نُبلغ بعدم وجودها
    // بدل ما نبعت الإيصال لـ OneNote ونفتح نافذته كل مرة.
    chosen ??= printers.first;
    await _write(_nameKey, chosen.name);
    return chosen;
  }

  Future<String?> savedPrinterName() => _read(_nameKey);

  Future<void> setPrinterName(String name) => _write(_nameKey, name.trim());

  Future<int> drawerPort() async => (await _read(_drawerPortKey)) == '2' ? 2 : 1;

  Future<void> setDrawerPort(int port) => _write(_drawerPortKey, port == 2 ? '2' : '1');

  Future<bool> autoCutEnabled() async => (await _read(_autoCutKey)) != '0';

  Future<void> setAutoCut(bool enabled) => _write(_autoCutKey, enabled ? '1' : '0');

  Future<int> paperWidth() async => (await _read(_paperKey)) == '58' ? 58 : 80;

  Future<void> setPaperWidth(int mm) => _write(_paperKey, mm == 58 ? '58' : '80');

  /// عنوان طابعة الشبكة بصيغة `host:port` (عادةً 9100). فارغ = طابعة محلية.
  Future<String> networkPrinter() async => (await _read(_networkKey))?.trim() ?? '';

  Future<void> setNetworkPrinter(String target) async {
    final error = InputValidators.networkPrinterError(target);
    if (error != null) throw ArgumentError(error);
    await _write(
        _networkKey, InputValidators.normalizeNetworkPrinter(target));
  }

  static List<int> escPosFromLines(
    List<String> lines, {
    required bool cutPaper,
    required bool kickDrawer,
    int drawerPort = 1,
  }) {
    final bytes = <int>[0x1B, 0x40]; // ESC @
    for (final line in lines) {
      bytes.addAll(utf8.encode(line));
      bytes.addAll([0x0D, 0x0A]); // CR LF
    }
    bytes.addAll(
      trailingCommands(
        cutPaper: cutPaper,
        kickDrawer: kickDrawer,
        drawerPort: drawerPort,
      ),
    );
    return bytes;
  }

  Future<bool> _writeTcpRaw(String target, List<int> bytes) async {
    final parts = target.split(':');
    if (parts.length != 2) return false;
    final port = int.tryParse(parts[1]);
    if (port == null || port <= 0 || port > 65535) return false;
    try {
      final socket = await Socket.connect(
        parts[0],
        port,
        timeout: const Duration(seconds: 5),
      );
      socket.add(bytes);
      await socket.flush();
      await socket.close();
      return true;
    } catch (e) {
      debugPrint('[ThermalPrinter] TCP raw write failed: $e');
      return false;
    }
  }

  /// أوامر خام تُرسل بعد الطباعة: تغذية + قص (اختياري) + فتح الدرج (اختياري).
  static List<int> trailingCommands({
    required bool kickDrawer,
    required bool cutPaper,
    int drawerPort = 1,
  }) {
    final bytes = <int>[0x1B, 0x40]; // ESC @ — تهيئة الطابعة
    if (cutPaper) {
      bytes.addAll([0x1B, 0x64, 0x03]); // ESC d 3 — تغذية 3 أسطر
      bytes.addAll([0x1D, 0x56, 0x01]); // GS V 1 — قص جزئي (XP-80 بالقاطع)
    }
    if (kickDrawer) {
      // ESC p m t1 t2 — فتح الدرج الموصول بالطابعة، 25ms تشغيل / 250ms إيقاف
      bytes.addAll([0x1B, 0x70, drawerPort == 2 ? 0x01 : 0x00, 0x19, 0xFA]);
    }
    return bytes;
  }

  /// نتيجة مفصلة للطباعة: هل طُبع فعلًا؟ وهل وصل أمر فتح الدرج؟
  /// لا نجاح وهمي: نجاح الطباعة وحده لا يعني أن الدرج فُتح (C-D8).
  Future<({bool printed, bool drawerSent, String? printerName})>
      _printDetailed({
    required String jobName,
    required List<String> lines,
    bool kickDrawer = true,
    double fontSize = 9,
    bool enqueueOnFailure = true,
  }) async {
    final network = await networkPrinter();
    final width = await paperWidth();
    final shouldCut = await autoCutEnabled() && width >= 80;
    final drawer = await drawerPort();
    if (network.isNotEmpty) {
      final ok = await _writeTcpRaw(
        network,
        escPosFromLines(
          lines,
          cutPaper: shouldCut,
          kickDrawer: kickDrawer,
          drawerPort: drawer,
        ),
      );
      if (!ok && enqueueOnFailure) {
        await enqueueJob(jobName, lines, kickDrawer: kickDrawer);
      }
      return (printed: ok, drawerSent: ok && kickDrawer, printerName: network);
    }

    final printer = await detectPrinter();
    if (printer == null || isVirtualPrinterName(printer.name)) {
      throw const NoPrinterConnectedException();
    }

    final bytes = await ReceiptPdfService.instance.buildLinesPdf(
      lines: lines,
      fontSize: fontSize,
      paperWidthMm: width,
    );

    bool printed;
    try {
      printed = await Printing.directPrintPdf(
        printer: printer,
        onLayout: (_) async => bytes,
        name: jobName,
        format: ReceiptPdfService.receiptFormat(paperWidthMm: width),
      );
    } catch (e) {
      debugPrint('[ThermalPrinter] directPrintPdf failed, using print dialog: $e');
      printed = await ReceiptPdfService.instance.printLines(
        jobName: jobName,
        lines: lines,
        fontSize: fontSize,
        paperWidthMm: width,
      );
    }

    var drawerSent = false;
    if (printed) {
      drawerSent = await _writeRaw(
        printer.name,
        trailingCommands(
          kickDrawer: kickDrawer,
          cutPaper: shouldCut,
          drawerPort: drawer,
        ),
      );
    } else if (enqueueOnFailure) {
      await enqueueJob(jobName, lines, kickDrawer: kickDrawer);
    }
    return (printed: printed, drawerSent: drawerSent, printerName: printer.name);
  }

  /// طباعة إيصال مباشرة على الطابعة المكتشفة، ثم قص الورق وفتح الدرج.
  Future<bool> printReceipt({
    required String jobName,
    required List<String> lines,
    bool kickDrawer = true,
    double fontSize = 9,
    bool enqueueOnFailure = true,
  }) async {
    final result = await _printDetailed(
      jobName: jobName,
      lines: lines,
      kickDrawer: kickDrawer,
      fontSize: fontSize,
      enqueueOnFailure: enqueueOnFailure,
    );
    return result.printed;
  }

  /// اختبار طباعة ودرج برسالة صادقة حسب نتيجة الجهاز الفعلية.
  /// `ok` لا تكون صحيحة إلا إذا طُبع ووصل أمر فتح الدرج فعلًا.
  Future<({bool ok, String message})> testPrintAndDrawer() async {
    try {
      final result = await _printDetailed(
        jobName: 'اختبار طابعة الإيصالات',
        lines: const [
          '================================',
          'MG-Raqeem — اختبار الطابعة',
          '================================',
          'طابعة الإيصالات تعمل',
          'سيتم فتح درج الكاشير الآن',
          '================================',
        ],
        kickDrawer: true,
        enqueueOnFailure: false,
      );
      if (!result.printed) {
        return (
          ok: false,
          message:
              'لم تصل الطباعة إلى الطابعة (${result.printerName ?? 'غير معروفة'}) — راجع توصيل الطابعة ودرايفرها ثم أعد الكشف',
        );
      }
      if (!result.drawerSent) {
        return (
          ok: false,
          message:
              'وصلت الطباعة إلى الطابعة (${result.printerName}) لكن أمر فتح الدرج لم يصل — الدرج غير متاح أو غير موصول بالطابعة على هذا الجهاز',
        );
      }
      return (
        ok: true,
        message:
            'تمت الطباعة على (${result.printerName}) وأُرسل أمر فتح الدرج — تأكد أن الدرج فتح فعلًا',
      );
    } on NoPrinterConnectedException {
      return (
        ok: false,
        message:
            'لا توجد طابعة حقيقية متصلة — وصّل طابعة الإيصالات وثبّت درايفرها ثم اضغط إعادة كشف',
      );
    } catch (e) {
      return (
        ok: false,
        message: InputValidators.friendlyError(e,
            fallback: 'تعذّر اختبار الطابعة — راجع توصيلها ثم حاول مرة أخرى'),
      );
    }
  }

  /// فتح درج الكاشير عبر الطابعة (بدون طباعة).
  Future<bool> openDrawer() async {
    final network = await networkPrinter();
    if (network.isNotEmpty) {
      return _writeTcpRaw(
        network,
        trailingCommands(
          kickDrawer: true,
          cutPaper: false,
          drawerPort: await drawerPort(),
        ),
      );
    }
    final printer = await detectPrinter();
    if (printer == null || isVirtualPrinterName(printer.name)) {
      throw const NoPrinterConnectedException();
    }
    return _writeRaw(
      printer.name,
      trailingCommands(
        kickDrawer: true,
        cutPaper: false,
        drawerPort: await drawerPort(),
      ),
    );
  }

  /// طباعة ستيكر الباركود على نفس الطابعة المكتشفة (بدون فتح درج).
  Future<bool> printBarcodeSticker({
    required String memberName,
    required String memberCode,
    String? gymName,
    required String jobName,
  }) async {
    final printer = await detectPrinter();
    if (printer == null || isVirtualPrinterName(printer.name)) {
      throw const NoPrinterConnectedException();
    }
    final bytes = await ReceiptPdfService.instance.buildBarcodeStickerPdf(
      memberName: memberName,
      memberCode: memberCode,
      gymName: gymName,
    );
    try {
      return await Printing.directPrintPdf(
        printer: printer,
        onLayout: (_) async => bytes,
        name: jobName,
        format: ReceiptPdfService.stickerFormat,
      );
    } catch (e) {
      debugPrint('[ThermalPrinter] sticker direct print failed: $e');
      return ReceiptPdfService.instance.printBarcodeSticker(
        memberName: memberName,
        memberCode: memberCode,
        gymName: gymName,
        jobName: jobName,
      );
    }
  }

  /// حفظ مهمة طباعة فاشلة لإعادة محاولتها لاحقًا.
  Future<void> enqueueJob(
    String jobName,
    List<String> lines, {
    bool kickDrawer = false,
  }) async {
    await _db.insert('print_queue', {
      'jobName': jobName,
      'linesJson': jsonEncode(lines),
      'kickDrawer': kickDrawer ? 1 : 0,
      'attempts': 0,
      'createdAt': DateTime.now().toIso8601String(),
    });
  }

  Future<int> pendingPrintCount() async {
    final row = await _db.rawQuery(
      'SELECT COUNT(*) as c FROM print_queue',
    );
    return (row.first['c'] as num?)?.toInt() ?? 0;
  }

  /// إعادة محاولة كل المهمات المعلّقة؛ يُحذف ما نجح فقط.
  Future<int> retryPendingJobs() async {
    final rows = await _db.query('print_queue', orderBy: 'id ASC');
    var done = 0;
    for (final row in rows) {
      try {
        final lines = (jsonDecode(row['linesJson'] as String) as List)
            .map((e) => e.toString())
            .toList();
        final ok = await printReceipt(
          jobName: row['jobName'] as String,
          lines: lines,
          kickDrawer: (row['kickDrawer'] as int?) == 1,
          enqueueOnFailure: false,
        );
        if (ok) {
          await _db.delete(
            'print_queue',
            where: 'id = ?',
            whereArgs: [row['id']],
          );
          done++;
        } else {
          await _db.update(
            'print_queue',
            {
              'attempts': ((row['attempts'] as int?) ?? 0) + 1,
            },
            where: 'id = ?',
            whereArgs: [row['id']],
          );
        }
      } catch (_) {}
    }
    return done;
  }

  /// إرسال بايتات ESC/POS خام إلى Spooler ويندوز عبر win32 FFI.
  Future<bool> _writeRaw(String printerName, List<int> bytes) async {
    if (!Platform.isWindows || bytes.isEmpty) return false;

    final name = printerName.toNativeUtf16();
    final handle = calloc<IntPtr>();
    final doc = calloc<DOC_INFO_1>();
    final docName = 'MG-Raqeem Receipt'.toNativeUtf16();
    final dataType = 'raw'.toNativeUtf16();
    final written = calloc<Uint32>();
    final buffer = calloc<Uint8>(bytes.length);

    try {
      for (var i = 0; i < bytes.length; i++) {
        buffer[i] = bytes[i];
      }
      doc.ref.pDocName = docName;
      doc.ref.pOutputFile = nullptr;
      doc.ref.pDatatype = dataType;

      if (OpenPrinter(name, handle, nullptr) == 0) return false;
      if (StartDocPrinter(handle.value, 1, doc) == 0) return false;

      StartPagePrinter(handle.value);
      final ok = WritePrinter(handle.value, buffer, bytes.length, written) != 0;
      EndPagePrinter(handle.value);
      EndDocPrinter(handle.value);
      return ok;
    } catch (e) {
      debugPrint('[ThermalPrinter] raw ESC/POS write failed: $e');
      return false;
    } finally {
      if (handle.value != 0) ClosePrinter(handle.value);
      free(name);
      free(handle);
      free(doc);
      free(docName);
      free(dataType);
      free(written);
      free(buffer);
    }
  }
}
