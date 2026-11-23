import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import '../utils/external_launcher.dart';

class MediaShareService {
  MediaShareService._();
  static final MediaShareService instance = MediaShareService._();

  /// تحويل مستند PDF إلى صورة PNG عالية الجودة.
  Future<Uint8List?> rasterPdfToPng(Uint8List pdfBytes, {double dpi = 250}) async {
    try {
      final rasterStream = Printing.raster(pdfBytes, pages: const [0], dpi: dpi);
      await for (final page in rasterStream) {
        return await page.toPng();
      }
    } catch (e) {
      debugPrint('[MediaShareService] rasterPdfToPng error: $e');
    }
    return null;
  }

  /// التقاط أي Widget مرئي كصورة PNG عالية الدقة عبر GlobalKey.
  Future<Uint8List?> captureWidgetToPng(GlobalKey key, {double pixelRatio = 3.0}) async {
    try {
      final boundary = key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return null;
      final image = await boundary.toImage(pixelRatio: pixelRatio);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } catch (e) {
      debugPrint('[MediaShareService] captureWidgetToPng error: $e');
      return null;
    }
  }

  /// الحصول على مجلد الحفظ الافتراضي للصور والملفات.
  Future<Directory> getDefaultExportDirectory({String subFolder = 'Raqeem_Gym'}) async {
    try {
      if (Platform.isWindows) {
        final userProfile = Platform.environment['USERPROFILE'];
        if (userProfile != null) {
          final picturesDir = Directory('$userProfile\\Pictures\\$subFolder');
          if (!await picturesDir.exists()) {
            await picturesDir.create(recursive: true);
          }
          return picturesDir;
        }
      }
      final base = await getApplicationDocumentsDirectory();
      final target = Directory('${base.path}/$subFolder');
      if (!await target.exists()) {
        await target.create(recursive: true);
      }
      return target;
    } catch (_) {
      return await getTemporaryDirectory();
    }
  }

  /// حفظ بايتات الملف (صورة أو PDF) على القرص.
  Future<File> saveBytesToFile({
    required Uint8List bytes,
    required String fileName,
    Directory? directory,
  }) async {
    final dir = directory ?? await getDefaultExportDirectory();
    final file = File('${dir.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(bytes);
    return file;
  }

  /// فتح الملف في مستعرض النظام الافتراضي (صور أو PDF).
  Future<void> openFile(File file) async {
    try {
      if (Platform.isWindows) {
        await Process.run('explorer.exe', [file.path]);
      } else {
        await ExternalLauncher.openUrl('file://${file.path.replaceAll('\\', '/')}');
      }
    } catch (e) {
      debugPrint('[MediaShareService] openFile error: $e');
    }
  }

  /// فتح المجلد وتحديد الملف في مستكشف ويندوز.
  Future<void> openFolder(File file) async {
    try {
      if (Platform.isWindows) {
        await Process.run('explorer.exe', ['/select,', file.path]);
      }
    } catch (e) {
      debugPrint('[MediaShareService] openFolder error: $e');
    }
  }

  /// نسخ مسار الصورة للحافظة في ويندوز وفتح محادثة واتساب للمستلم.
  Future<bool> copyImageToClipboardAndOpenWhatsApp({
    required File imageFile,
    String? rawPhone,
    String? caption,
  }) async {
    try {
      // 1. نسخ الصورة للحافظة عبر PowerShell في ويندوز
      if (Platform.isWindows) {
        await Process.run('powershell', [
          '-NoProfile',
          '-Command',
          'Set-Clipboard -Path "${imageFile.path}"',
        ]);
      }

      // 2. إعداد رقم الهاتف وفتح محادثة واتساب
      if (rawPhone != null && rawPhone.trim().isNotEmpty) {
        var clean = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
        if (clean.startsWith('0')) {
          clean = '2$clean';
        } else if (!clean.startsWith('2')) {
          clean = '2$clean';
        }

        final queryParams = caption != null && caption.isNotEmpty
            ? '?text=${Uri.encodeComponent(caption)}'
            : '';
        final urlStr = 'https://wa.me/$clean$queryParams';
        await ExternalLauncher.openUrl(urlStr);
      } else {
        await ExternalLauncher.openUrl('https://web.whatsapp.com');
      }

      return true;
    } catch (e) {
      debugPrint('[MediaShareService] copyImageToClipboardAndOpenWhatsApp error: $e');
      return false;
    }
  }

  /// مشاركة ملف PDF عبر مشارك النظام (Printing.sharePdf).
  Future<bool> sharePdf({
    required Uint8List pdfBytes,
    required String fileName,
  }) async {
    try {
      await Printing.sharePdf(bytes: pdfBytes, filename: fileName);
      return true;
    } catch (e) {
      debugPrint('[MediaShareService] sharePdf error: $e');
      return false;
    }
  }
}
