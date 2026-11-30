import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../database/database_helper.dart';
import 'audit_log_service.dart';
import 'licensing_service.dart';
import 'secure_crypto_service.dart';

class BackupService {
  static const String backupDirName = 'gym_backups';
  static const int defaultKeepCount = 14;

  final Database? database;
  final SecureCryptoService _crypto;

  BackupService({this.database, SecureCryptoService? crypto})
      : _crypto = crypto ?? SecureCryptoService();

  /// Numeric suffix used for encrypted backups.
  static const String encryptedSuffix = '.enc';

  /// Gets the dedicated folder where automatic and local backups are stored
  Future<Directory> getBackupsDirectory() async {
    String basePath;
    final override = DatabaseHelper.pathOverride;
    if (override != null) {
      basePath = p.dirname(override);
    } else {
      basePath = (await getApplicationDocumentsDirectory()).path;
    }
    final backupDir = Directory(p.join(basePath, backupDirName));
    if (!await backupDir.exists()) {
      await backupDir.create(recursive: true);
    }
    return backupDir;
  }

  /// Gets the main database file
  Future<File> getDatabaseFile() async {
    final override = DatabaseHelper.pathOverride;
    if (override != null) return File(override);
    final docsDir = await getApplicationDocumentsDirectory();
    return File(p.join(docsDir.path, DatabaseHelper.dbFileName));
  }

  Future<String> _ownerId() async {
    final db = database ?? await DatabaseHelper.instance.database;
    return LicensingService(database: db).getMachineId();
  }

  /// Creates a snapshot then replaces the plain file with AES-256-GCM ciphertext.
  Future<String> _encryptSnapshot(String plainPath) async {
    final plain = File(plainPath);
    final bytes = await plain.readAsBytes();
    final encrypted = await _crypto.encryptWithOwner(
      Uint8List.fromList(bytes),
      await _ownerId(),
    );
    final encryptedPath = '$plainPath$encryptedSuffix';
    await File(encryptedPath).writeAsBytes(encrypted, flush: true);
    await plain.delete();
    return encryptedPath;
  }

  /// Returns a temporary plain file for reading an encrypted backup.
  /// Caller must delete it when finished.
  Future<String> _materializeForRead(String path) async {
    if (!path.endsWith(encryptedSuffix)) return path;
    final bytes = await File(path).readAsBytes();
    final plain = await _crypto.decryptWithOwner(
      Uint8List.fromList(bytes),
      await _ownerId(),
    );
    final tempPath = '$path${DatabaseHelper.pendingRestoreSuffix}.plain';
    await File(tempPath).writeAsBytes(plain, flush: true);
    return tempPath;
  }

  /// Performs an automated daily backup on startup or schedule.
  /// Skips creating duplicate backups if one was already made in the last 6 hours,
  /// unless [force] is true.
  Future<String?> performAutoBackup({bool force = false}) async {
    try {
      final dbFile = await getDatabaseFile();
      if (!await dbFile.exists()) {
        debugPrint('[BackupService] Database file does not exist yet. Skipping backup.');
        return null;
      }

      final backupDir = await getBackupsDirectory();
      final existingBackups = await listLocalBackups();

      if (!force && existingBackups.isNotEmpty) {
        final lastBackup = existingBackups.first;
        final hoursSinceLast = DateTime.now().difference(creationTimeOf(lastBackup)).inHours;
        if (hoursSinceLast < 6) {
          debugPrint('[BackupService] Recent backup exists ($hoursSinceLast hours ago). Skipping auto-backup.');
          return lastBackup.path;
        }
      }

      final timestamp = DateFormat('yyyy_MM_dd_HHmmss').format(DateTime.now());
      final backupFileName = 'gym_auto_backup_$timestamp.db';
      final backupFilePath = p.join(backupDir.path, backupFileName);

      await _createConsistentSnapshot(backupFilePath);
      final encryptedPath = await _encryptSnapshot(backupFilePath);
      debugPrint('[BackupService] Auto-backup encrypted successfully: $encryptedPath');

      // Rotate backups to keep only the newest ones
      await cleanOldBackups(keepCount: defaultKeepCount);

      return encryptedPath;
    } catch (e, stack) {
      debugPrint('[BackupService] Error during auto-backup: $e\n$stack');
      return null;
    }
  }

  /// Creates a manual backup to a custom directory or the default backup directory
  Future<String> createManualBackup({String? targetDirectory}) async {
    final dbFile = await getDatabaseFile();
    if (!await dbFile.exists()) {
      throw Exception('ملف قاعدة البيانات غير موجود بعد.');
    }

    final String dirPath;
    if (targetDirectory != null && targetDirectory.isNotEmpty) {
      dirPath = targetDirectory;
    } else {
      final defaultDir = await getBackupsDirectory();
      dirPath = defaultDir.path;
    }

    final timestamp = DateFormat('yyyy_MM_dd_HHmmss').format(DateTime.now());
    final backupFileName = 'gym_backup_$timestamp.db';
    final backupFilePath = p.join(dirPath, backupFileName);

    await _createConsistentSnapshot(backupFilePath);
    final encryptedPath = await _encryptSnapshot(backupFilePath);
    debugPrint('[BackupService] Manual backup encrypted: $encryptedPath');

    // If saved to default backup directory, clean old
    if (targetDirectory == null) {
      await cleanOldBackups(keepCount: defaultKeepCount);
    }

    return encryptedPath;
  }

  /// Creates a consistent snapshot (VACUUM INTO) with a plain file copy fallback.
  Future<void> _createConsistentSnapshot(String targetPath) async {
    final target = File(targetPath);
    if (await target.exists()) {
      await target.delete();
    }

    var snapshotCreated = false;
    if (database != null && database!.isOpen) {
      try {
        final escaped = targetPath.replaceAll("'", "''");
        await database!.execute("VACUUM INTO '$escaped'");
        snapshotCreated = await target.exists();
      } catch (e) {
        debugPrint('[BackupService] VACUUM INTO failed, falling back to file copy: $e');
      }
    }

    if (!snapshotCreated) {
      final dbFile = await getDatabaseFile();
      await dbFile.copy(targetPath);
    }
  }

  /// Lists all local backup files in descending order of creation (newest first)
  Future<List<File>> listLocalBackups() async {
    try {
      final backupDir = await getBackupsDirectory();
      final entities = backupDir.listSync();
      final files = entities
          .whereType<File>()
          .where((f) => f.path.endsWith('.db$encryptedSuffix'))
          .toList();

      files.sort((a, b) => creationTimeOf(b).compareTo(creationTimeOf(a)));
      return files;
    } catch (e) {
      debugPrint('[BackupService] Error listing backups: $e');
      return [];
    }
  }

  /// Extracts the creation time of a backup from its file name (the name carries
  /// the timestamp). This is reliable, unlike the file modified time which
  /// Windows keeps from the source file when copying.
  static DateTime creationTimeOf(File file) {
    final name = p.basename(file.path);
    final match = RegExp(r'(\d{4})_(\d{2})_(\d{2})_(\d{2})(\d{2})(\d{2})').firstMatch(name);
    if (match != null) {
      try {
        return DateTime(
          int.parse(match.group(1)!),
          int.parse(match.group(2)!),
          int.parse(match.group(3)!),
          int.parse(match.group(4)!),
          int.parse(match.group(5)!),
          int.parse(match.group(6)!),
        );
      } catch (_) {
        // fall through to file timestamp
      }
    }
    try {
      return file.lastModifiedSync();
    } catch (_) {
      return DateTime.fromMillisecondsSinceEpoch(0);
    }
  }

  /// Cleans older backups beyond [keepCount]
  Future<int> cleanOldBackups({int keepCount = defaultKeepCount}) async {
    try {
      final backups = await listLocalBackups();
      if (backups.length <= keepCount) {
        return 0;
      }

      final toDelete = backups.sublist(keepCount);
      int deletedCount = 0;
      for (final file in toDelete) {
        try {
          await file.delete();
          deletedCount++;
        } catch (e) {
          debugPrint('[BackupService] Failed to delete old backup ${file.path}: $e');
        }
      }
      debugPrint('[BackupService] Cleaned $deletedCount old backups.');
      return deletedCount;
    } catch (e) {
      debugPrint('[BackupService] Error cleaning backups: $e');
      return 0;
    }
  }

  /// Validates that the given file is a healthy, compatible backup file.
  Future<void> validateBackupFile(String backupFilePath) async {
    final backupFile = File(backupFilePath);
    if (!await backupFile.exists()) {
      throw Exception('ملف النسخة الاحتياطية غير موجود.');
    }
    if (await backupFile.length() == 0) {
      throw Exception('ملف النسخة الاحتياطية فارغ.');
    }
    // النسخ القديمة غير المشفّرة بلا توقيع ولا ربط بالجهاز، فقبولها يسمح
    // باستعادة قاعدة بيانات مصنّعة تحمل حساب مدير. نقبل فقط النسخ المشفّرة.
    if (!backupFilePath.endsWith(encryptedSuffix)) {
      throw Exception(
        'النسخ غير المشفّرة (.db) لم تعد مقبولة. استخدم ملفًا بامتداد .db.enc '
        'أنشأه هذا البرنامج على هذا الجهاز.',
      );
    }

    final readPath = await _materializeForRead(backupFilePath);
    Database? checkDb;
    try {
      checkDb = await DatabaseHelper.instance.openReadOnlyEncrypted(readPath);

      final integrity = await checkDb.rawQuery('PRAGMA integrity_check');
      final result = integrity.isNotEmpty ? (integrity.first.values.first?.toString() ?? '') : '';
      if (result.toLowerCase() != 'ok') {
        throw Exception('ملف النسخة الاحتياطية تالف (فحص السلامة: $result).');
      }

      final tables = await checkDb.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name IN ('members','payments','subscriptions')",
      );
      if (tables.length < 3) {
        throw Exception('الملف المختار ليس نسخة احتياطية صالحة لهذا البرنامج.');
      }
    } on Exception {
      rethrow;
    } catch (e) {
      throw Exception('تعذّر قراءة ملف النسخة الاحتياطية: $e');
    } finally {
      try {
        await checkDb?.close();
      } catch (_) {}
      if (readPath != backupFilePath) {
        try {
          await File(readPath).delete();
        } catch (_) {}
      }
    }
  }

  /// Prepares a database restore: validates the file, takes a safety copy,
  /// then writes the pending-restore file that is applied on the next launch.
  Future<String> stageRestore(String backupFilePath) async {
    await validateBackupFile(backupFilePath);

    final dbFile = await getDatabaseFile();
    if (await dbFile.exists()) {
      final safetyName =
          'gym_pre_restore_${DateFormat('yyyy_MM_dd_HHmmss').format(DateTime.now())}.db';
      final safetyPath = p.join((await getBackupsDirectory()).path, safetyName);
      await dbFile.copy(safetyPath);
      debugPrint('[BackupService] Safety copy created: $safetyPath');
    }

    final pendingPath = '${dbFile.path}${DatabaseHelper.pendingRestoreSuffix}';
    final readPath = await _materializeForRead(backupFilePath);
    try {
      await File(readPath).copy(pendingPath);
    } finally {
      if (readPath != backupFilePath) {
        try {
          await File(readPath).delete();
        } catch (_) {}
      }
    }

    try {
      final db = database ?? await DatabaseHelper.instance.database;
      await AuditLogService(database: db).log(
        action: 'تجهيز استعادة نسخة احتياطية',
        entityType: 'database',
        details: backupFilePath,
      );
    } catch (_) {}

    return pendingPath;
  }

  /// Restores database from a selected backup file.
  /// The file is validated first, then the restore is applied on next launch.
  Future<void> restoreBackup(String backupFilePath) async {
    await stageRestore(backupFilePath);
    debugPrint('[BackupService] Restore staged for $backupFilePath (applies on next launch).');
  }

  /// Formats file size in readable KB / MB
  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}
