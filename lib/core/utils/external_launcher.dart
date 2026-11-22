import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// فتح الروابط والملفات الخارجية على كل المنصات.
///
/// على سطح المكتب (Windows/macOS/Linux) كان الكود القديم يستخدم `Process.run`
/// مع `cmd start` أو `open` أو `xdg-open`. هذه الأوامر غير موجودة على أندرويد
/// وiOS، وكانت ستُسبب استثناءات وقت التشغيل. هنا نستخدم `url_launcher` أولاً
/// (يعمل على كل المنصات) ثم نرجع لطريقة سطح المكتب كخطة بديلة.
class ExternalLauncher {
  ExternalLauncher._();

  /// يفتح رابطاً خارجياً: http/https/whatsapp/mailto/tel...
  static Future<bool> openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;

    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return true;
      }
    } catch (e) {
      debugPrint('[ExternalLauncher] url_launcher failed: $e');
    }

    // خطة بديلة لسطح المكتب (لو فشل url_launcher لأي سبب)
    if (!kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
      try {
        if (Platform.isWindows) {
          await Process.run('rundll32', ['url.dll,FileProtocolHandler', url]);
        } else if (Platform.isMacOS) {
          await Process.run('open', [url]);
        } else {
          await Process.run('xdg-open', [url]);
        }
        return true;
      } catch (e) {
        debugPrint('[ExternalLauncher] desktop fallback failed: $e');
      }
    }

    return false;
  }

  /// يفتح ملفاً محلياً (PDF/صورة) على سطح المكتب.
  /// على الموبايل يعيد false — استخدم `Printing.sharePdf` للمشاركة بدلاً منه.
  static Future<bool> openFile(String path) async {
    if (!kIsWeb && Platform.isWindows) {
      try {
        await Process.run('cmd', ['/c', 'start', '', path]);
        return true;
      } catch (e) {
        debugPrint('[ExternalLauncher] openFile failed: $e');
      }
      return false;
    }
    if (!kIsWeb && Platform.isMacOS) {
      try {
        await Process.run('open', [path]);
        return true;
      } catch (_) {}
      return false;
    }
    if (!kIsWeb && Platform.isLinux) {
      try {
        await Process.run('xdg-open', [path]);
        return true;
      } catch (_) {}
      return false;
    }
    return false;
  }
}
