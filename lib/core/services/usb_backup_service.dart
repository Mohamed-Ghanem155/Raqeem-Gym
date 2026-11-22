import 'dart:io';

import 'package:flutter/foundation.dart';

import 'backup_service.dart';

/// نتيجة نسخ احتياطي إلى فلاشة USB.
class UsbBackupResult {
  final bool ok;
  final String? path;
  final String? message;
  final String? drive;

  const UsbBackupResult({required this.ok, this.path, this.message, this.drive});
}

/// خدمة النسخ الاحتياطي بنقرة واحدة إلى فلاشات USB المتصلة بالجهاز.
///
/// تعتمد على `Get-Volume` عبر PowerShell (نمط النظام المستخدم في التطبيق
/// لأي عمليات على مستوى ويندوز) لاكتشاف الأقراص القابلة للإزالة
/// (DriveType = Removable). لا تحتاج أي حزمة إضافية.
class UsbBackupService {
  UsbBackupService();

  /// الأقراص القابلة للإزالة المتصلة حالياً (أحرف مثل ['E:', 'F:']).
  Future<List<String>> listRemovableDrives() async {
    if (!Platform.isWindows) return [];
    try {
      final result = await Process.run('powershell', [
        '-NoProfile',
        '-Command',
        "Get-Volume | Where-Object { \$_.DriveType -eq 'Removable' -and \$_.DriveLetter } | ForEach-Object { \$_.DriveLetter }",
      ], runInShell: true);
      if (result.exitCode != 0) {
        debugPrint('[UsbBackup] Get-Volume failed: ${result.stderr}');
        return [];
      }
      final letters = (result.stdout as String)
          .split('\n')
          .map((l) => l.trim())
          .where((l) => RegExp(r'^[A-Za-z]$').hasMatch(l))
          .map((l) => '${l.toUpperCase()}:')
          .toList();
      debugPrint('[UsbBackup] removable drives: $letters');
      return letters;
    } catch (e) {
      debugPrint('[UsbBackup] drive detection error: $e');
      return [];
    }
  }

  /// نسخ قاعدة البيانات (لقطة متسقة VACUUM INTO) إلى مجلد على الفلاشة.
  /// يحفظ في `E:\gym_backups\gym_backup_<timestamp>.db`
  Future<UsbBackupResult> backupToDrive({
    required String drive,
    required BackupService backupService,
  }) async {
    try {
      final targetDir = Directory('$drive\\gym_backups');
      if (!targetDir.existsSync()) {
        targetDir.createSync(recursive: true);
      }
      final backupPath = await backupService.createManualBackup(targetDirectory: targetDir.path);
      return UsbBackupResult(ok: true, drive: drive, path: backupPath);
    } catch (e) {
      return UsbBackupResult(ok: false, drive: drive, message: 'فشل النسخ إلى $drive: $e');
    }
  }
}
