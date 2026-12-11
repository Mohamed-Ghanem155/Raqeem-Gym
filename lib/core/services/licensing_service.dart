import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'secure_crypto_service.dart';

enum LicenseStatus {
  active,
  expired,
  machineMismatch,
  invalidSignature,
  unlicensed,
}

enum LicenseTier {
  standard,
  premium,
}

class LicenseInfo {
  final LicenseStatus status;
  final LicenseTier tier;
  final String machineId;
  final String clientName;
  final DateTime? expiryDate;
  final int daysRemaining;
  final String? errorMessage;
  final bool isTrialMode;

  /// Ø£ÙŠØ§Ù… Ø§Ù„Ù…Ù‡Ù„Ø© Ø§Ù„Ø§Ù†ØªÙ‚Ø§Ù„ÙŠØ© Ø§Ù„Ù…ØªØ¨Ù‚ÙŠØ© Ù„Ù„Ø¹Ù…Ù„Ø§Ø¡ Ø§Ù„Ù‚Ø¯Ø§Ù…Ù‰ (0 = Ù„Ø§ ØªÙˆØ¬Ø¯ Ù…Ù‡Ù„Ø©).
  final int graceDaysRemaining;

  const LicenseInfo({
    required this.status,
    this.tier = LicenseTier.standard,
    required this.machineId,
    this.clientName = '',
    this.expiryDate,
    this.daysRemaining = 0,
    this.errorMessage,
    this.isTrialMode = false,
    this.graceDaysRemaining = 0,
  });

  bool get isValid => status == LicenseStatus.active;

  bool get isGraceMode =>
      graceDaysRemaining > 0 && !isValid && !isTrialMode;

  /// Ù‡Ù„ ÙŠØ³Ù…Ø­ Ø§Ù„Ø¨Ø±Ù†Ø§Ù…Ø¬ Ø¨Ø§Ù„Ø¹Ù…Ù„ Ø§Ù„Ø¢Ù† (ØªØ±Ø®ÙŠØµ Ø³Ø§Ø±ÙŠØŒ Ø£Ùˆ ØªØ¬Ø±Ø¨Ø©ØŒ Ø£Ùˆ Ù…Ù‡Ù„Ø© Ø§Ù†ØªÙ‚Ø§Ù„ÙŠØ©)ØŸ
  bool get isUsable => isValid || isTrialMode || isGraceMode;

  bool get isPremium =>
      (isValid && tier == LicenseTier.premium) || isTrialMode || isGraceMode;
  bool get isStandard => isValid && tier == LicenseTier.standard && !isTrialMode;

  bool get isUnlicensed => status == LicenseStatus.unlicensed;

  /// Ø¹Ø±Ø¶ Ø³Ø¹Ø± Ø§Ù„Ø§Ø´ØªØ±Ø§Ùƒ Ø§Ù„Ø´Ù‡Ø±ÙŠ
  String get monthlyPrice {
    if (isTrialMode) return 'Ù…Ø¬Ø§Ù†ÙŠ (15 ÙŠÙˆÙ…Ø§Ù‹ trial)';
    return tier == LicenseTier.premium ? '300 Ø¬.Ù…/Ø´Ù‡Ø± ðŸ’Ž' : '200 Ø¬.Ù…/Ø´Ù‡Ø± ðŸ“Š';
  }

  String get tierArabic {
    if (isTrialMode) return 'Ø§Ù„Ù†Ø³Ø®Ø© Ø§Ù„ØªØ¬Ø±ÙŠØ¨ÙŠØ© (15 ÙŠÙˆÙ…Ø§Ù‹) â³';
    return tier == LicenseTier.premium ? 'Ø§Ù„Ø¨Ø§Ù‚Ø© Ø§Ù„Ø§Ø­ØªØ±Ø§ÙÙŠØ© (PRO ðŸ‘‘)' : 'Ø§Ù„Ø¨Ø§Ù‚Ø© Ø§Ù„Ø£Ø³Ø§Ø³ÙŠØ© (Standard ðŸ›¡ï¸)';
  }

  String get trialInfo {
    if (isTrialMode) {
      final days = daysRemaining > 0 ? daysRemaining : 0;
      return 'Days remaining in trial: $days';
    }
    return 'Ù„Ø§ ÙŠÙˆØ¬Ø¯ trial Ù†Ø´Ø·';
  }

  String get statusArabic {
    if (isGraceMode) {
      return 'Ù…Ù‡Ù„Ø© Ø§Ù†ØªÙ‚Ø§Ù„ÙŠØ© Ù„Ù„Ø¹Ù…Ù„Ø§Ø¡ Ø§Ù„Ù‚Ø¯Ø§Ù…Ù‰: Ù…ØªØ¨Ù‚ÙŠ $graceDaysRemaining ÙŠÙˆÙ… â€” ÙØ¹Ù‘Ù„ ÙƒÙˆØ¯ Ø§Ù„ØªØ±Ø®ÙŠØµ Ø§Ù„Ø¬Ø¯ÙŠØ¯';
    }
    if (isTrialMode) {
      final days = daysRemaining > 0 ? daysRemaining : 0;
      return 'Ù†Ø³Ø®Ø© ØªØ¬Ø±ÙŠØ¨ÙŠØ© Ù…Ø¬Ø§Ù†ÙŠØ© Ù…ØªØ¨Ù‚ÙŠ Ù…Ù†Ù‡Ø§ $days ÙŠÙˆÙ… â³';
    }
    switch (status) {
      case LicenseStatus.active:
        return 'Ø±Ø®ØµØ© Ø³Ø§Ø±ÙŠØ© ÙˆÙ…ÙØ¹Ù„Ø© âœ…';
      case LicenseStatus.expired:
        return 'Ø§Ù†ØªÙ‡Øª ØµÙ„Ø§Ø­ÙŠØ© Ø±Ø®ØµØ© Ø§Ù„Ø¨Ø±Ù†Ø§Ù…Ø¬ Ø§Ù„Ø³Ù†ÙˆÙŠØ© âŒ';
      case LicenseStatus.machineMismatch:
        return 'ÙƒÙˆØ¯ Ø§Ù„ØªØ±Ø®ÙŠØµ Ù…Ø®ØµØµ Ù„Ø¬Ù‡Ø§Ø² ÙƒÙ…Ø¨ÙŠÙˆØªØ± Ø¢Ø®Ø± âš ï¸';
      case LicenseStatus.invalidSignature:
        return 'ÙƒÙˆØ¯ Ø§Ù„ØªØ±Ø®ÙŠØµ ØºÙŠØ± ØµØ§Ù„Ø­ Ø£Ùˆ ØªØ§Ù„Ù âŒ';
      case LicenseStatus.unlicensed:
        return 'Ø§Ù„Ø¨Ø±Ù†Ø§Ù…Ø¬ ØºÙŠØ± Ù…ÙØ¹Ù„ Ø­Ø§Ù„ÙŠØ§Ù‹ ðŸ”’';
    }
  }
}

class _MachineTrialState {
  final DateTime startedAt;
  final bool isConsumed;
  final String machineId;

  _MachineTrialState({
    required this.startedAt,
    required this.isConsumed,
    required this.machineId,
  });
}

class LicensingService {
  final Database database;
  final SecureCryptoService _crypto;
  final String _publicKeyPem;
  String? _cachedMachineId;

  late final ValueNotifier<LicenseInfo> licenseNotifier;

  /// Ù…Ø¯Ø© Ø§Ù„Ù†Ø³Ø®Ø© Ø§Ù„ØªØ¬Ø±ÙŠØ¨ÙŠØ© Ø§Ù„Ù…Ø¬Ø§Ù†ÙŠØ© Ø¨Ø§Ù„Ø£ÙŠØ§Ù… (Ù†ØµÙ Ø´Ù‡Ø± = 15 ÙŠÙˆÙ…Ø§Ù‹).
  static const int trialDays = 15;
  
  /// Ø£Ø³Ø¹Ø§Ø± Ø§Ù„Ø§Ø´ØªØ±Ø§ÙƒØ§Øª Ø§Ù„Ø´Ù‡Ø±ÙŠØ© (Ø¨Ø§Ù„Ø¬Ù†ÙŠÙ‡ Ø§Ù„Ù…ØµØ±ÙŠ)
  static const int standardMonthlyPrice = 200;
  static const int premiumMonthlyPrice = 300;
  static const String trialSettingKey = 'license_trial_started_at';
  static const String trialConsumedKey = 'license_trial_consumed';
  static const String trialSignatureKey = 'license_trial_sig';
  static const String registryTrialKey = r'HKCU\Software\RaqeemGym';

  /// Ù…Ù‡Ù„Ø© Ø§Ù†ØªÙ‚Ø§Ù„ÙŠØ© Ù„Ù…Ø±Ø© ÙˆØ§Ø­Ø¯Ø© Ù„Ù„Ø¹Ù…Ù„Ø§Ø¡ Ø§Ù„Ù‚Ø¯Ø§Ù…Ù‰ Ø¹Ù†Ø¯ Ø£ÙˆÙ„ ØªØ´ØºÙŠÙ„ Ù„Ù‡Ø°Ø§ Ø§Ù„Ø¥ØµØ¯Ø§Ø±.
  static const int graceDays = 30;
  static const String enforcementMarkerKey = 'license_enforcement_v1_at';
  static const String graceStartedKey = 'license_grace_started_at';
  static const String graceSignatureKey = 'license_grace_sig';

  static const String publicKeyPemDefault = '''-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAvGNahTeBEIiQnV7q7tyP
Onxu8hMjNYR1ZKHQ5XX/8O2xYI3MYz6BVuCCnzyF9Qf/t5cCILTXakDUl9qTGDb7
vl3JJLbUVndBVAiB7t6dZ90ySTmBT5NrLVH1zqLQO1AuQpMLdNx6+jK+4attmM5x
YU/2BmpkVjSJ32Ylgjkq0EbYhflXdHQBmSh9Rud1L8fCiSGXMzggvo7kzPjJdvdr
VKFGUgtnog/fhCPyH6vwtDQm7p5Qe/TYjx6ot6dfoZigzHQMs1hWjeXr8nc3mcIE
ztPu30P+yRKiR05IRNvKR35tssqCSrZVkfS7ZQMqBa29LlZ1PyfWUEpWW54LFNEV
XQIDAQAB
-----END PUBLIC KEY-----''';

  LicensingService({
    required this.database,
    SecureCryptoService? crypto,
    String? publicKeyPem,
  })  : _crypto = crypto ?? SecureCryptoService(),
        _publicKeyPem = publicKeyPem ?? publicKeyPemDefault {
    licenseNotifier = ValueNotifier<LicenseInfo>(
      const LicenseInfo(
        status: LicenseStatus.unlicensed,
        machineId: 'LOADING...',
      ),
    );
  }

  LicenseInfo get current => licenseNotifier.value;

  /// Retrieves stable, unique Machine ID.
  /// On Windows: tries Registry MachineGuid first, falling back to persistent DB ID.
  /// On Android/other: uses a permanent UUID saved in SQLite `app_settings`
  /// without ANY blocking native network calls (avoids Platform.localHostname hang).
  Future<String> getMachineId() async {
    if (_cachedMachineId != null && _cachedMachineId!.isNotEmpty) {
      return _cachedMachineId!;
    }

    // 1. Check if we already have a saved stable machine ID in SQLite
    try {
      final rows = await database.query(
        'app_settings',
        where: 'key = ?',
        whereArgs: ['installation_machine_id'],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        final saved = (rows.first['value'] as String? ?? '').trim();
        if (saved.isNotEmpty) {
          _cachedMachineId = saved.toUpperCase();
          return _cachedMachineId!;
        }
      }
    } catch (e) {
      debugPrint('[LicensingService] DB read installation_machine_id error: $e');
    }

    // 2. On Windows: Try reading the hardware MachineGuid from Registry
    if (Platform.isWindows) {
      try {
        final result = await Process.run(
          'cmd',
          ['/c', 'reg query HKEY_LOCAL_MACHINE\\SOFTWARE\\Microsoft\\Cryptography /v MachineGuid'],
        );

        if (result.exitCode == 0) {
          final output = result.stdout.toString();
          final match = RegExp(r'MachineGuid\s+REG_SZ\s+([A-Fa-f0-9\-]+)').firstMatch(output);
          if (match != null && match.group(1) != null) {
            final guid = match.group(1)!.trim().toUpperCase();
            _cachedMachineId = guid;
            await _persistMachineId(guid);
            return guid;
          }
        }
      } catch (e) {
        debugPrint('[LicensingService] Error reading MachineGuid: $e');
      }
    }

    // 3. Fallback for Android / non-Windows: Generate a stable, persistent unique ID
    // and persist it permanently in SQLite so it never changes for this device.
    final rand = Random();
    final p1 = rand.nextInt(0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();
    final p2 = rand.nextInt(0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();
    final fallback = 'GYM-AND-$p1-$p2';

    _cachedMachineId = fallback;
    await _persistMachineId(fallback);
    return fallback;
  }

  Future<void> _persistMachineId(String id) async {
    try {
      await database.insert(
        'app_settings',
        {'key': 'installation_machine_id', 'value': id},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('[LicensingService] Failed to persist machine ID: $e');
    }
  }

  /// Validates the license stored in database against current machine ID
  Future<LicenseInfo> validateLicense() async {
    final machineId = await getMachineId();

    try {
      final rows = await database.query('app_license', where: 'id = 1');
      if (rows.isEmpty) {
        final trial = await _getTrialInfo(machineId);
        if (trial != null) {
          licenseNotifier.value = trial;
          return trial;
        }
        final info = await _applyGrace(
          LicenseInfo(
            status: LicenseStatus.unlicensed,
            machineId: machineId,
            errorMessage: 'Ù„Ù… ÙŠØªÙ… ØªÙØ¹ÙŠÙ„ Ø§Ù„Ø¨Ø±Ù†Ø§Ù…Ø¬ Ø¨Ø¹Ø¯. ÙŠØ±Ø¬Ù‰ Ø¥Ø¯Ø®Ø§Ù„ ÙƒÙˆØ¯ Ø§Ù„ØªØ±Ø®ÙŠØµ.',
          ),
          machineId,
        );
        licenseNotifier.value = info;
        return info;
      }

      final token = (rows.first['licenseToken'] as String? ?? '').trim();
      if (token.isEmpty) {
        final trial = await _getTrialInfo(machineId);
        if (trial != null) {
          licenseNotifier.value = trial;
          return trial;
        }
      }
      final info = await _applyGrace(verifyToken(token, machineId), machineId);
      licenseNotifier.value = info;
      return info;
    } catch (e) {
      final info = LicenseInfo(
        status: LicenseStatus.invalidSignature,
        machineId: machineId,
        errorMessage: 'Ø®Ø·Ø£ Ø£Ø«Ù†Ø§Ø¡ Ù‚Ø±Ø§Ø¡Ø© Ø§Ù„ØªØ±Ø®ÙŠØµ: $e',
      );
      licenseNotifier.value = info;
      return info;
    }
  }

  /// Ù…Ø³Ø§Ø± Ù…Ù„Ù Ø§Ù„Ù‚ÙÙ„ Ø§Ù„Ø¹ØªØ§Ø¯ÙŠ Ø§Ù„Ø¯Ø§Ø¦Ù… Ù„Ù„Ù†Ø³Ø®Ø© Ø§Ù„ØªØ¬Ø±ÙŠØ¨ÙŠØ© Ø¹Ù„Ù‰ Ù…Ø³ØªÙˆÙ‰ Ù†Ø¸Ø§Ù… Ø§Ù„ØªØ´ØºÙŠÙ„
  Future<File> _getHardwareTrialFile() async {
    late String dirPath;
    if (Platform.isWindows) {
      // Ø§Ø­ØªÙØ¸ Ø¨Ù…Ø³Ø§Ø± Ø§Ù„ÙˆÙŠÙ†Ø¯ÙˆØ² Ø§Ù„Ø­Ø§Ù„ÙŠ Ø¹Ø´Ø§Ù† Ù…Ù„ÙØ§Øª Ø§Ù„ØªØ¬Ø±Ø¨Ø© Ø§Ù„Ù‚Ø¯ÙŠÙ…Ø© ØªÙØ¶Ù„ Ù…Ù‚Ø±ÙˆØ¡Ø©.
      final localAppData = Platform.environment['LOCALAPPDATA'] ??
          Platform.environment['APPDATA'] ??
          r'C:\ProgramData';
      dirPath = '$localAppData\\RaqeemGym';
    } else {
      // macOS/Linux: Ø§Ø­ØªÙØ¸ Ø¨Ø§Ù„Ù…Ø³Ø§Ø± Ø§Ù„Ù‚Ø¯ÙŠÙ… ~/.raqeem_gym Ø¹Ø´Ø§Ù† Ù…Ù„ÙØ§Øª Ø§Ù„ØªØ¬Ø±Ø¨Ø©
      // Ø§Ù„Ù‚Ø¯ÙŠÙ…Ø© ØªÙØ¶Ù„ Ù…Ù‚Ø±ÙˆØ¡Ø©. Ø£Ù†Ø¯Ø±ÙˆÙŠØ¯/iOS: HOME ØºØ§Ù„Ø¨Ù‹Ø§ Ù…Ø´ Ù…ØªØ§Ø­ Ø£Ùˆ Ù„Ù„Ù‚Ø±Ø§Ø¡Ø© ÙÙ‚Ø·ØŒ
      // ÙÙ†Ø±Ø¬Ø¹ Ù„Ù…Ø¬Ù„Ø¯ Ø§Ù„ØªØ·Ø¨ÙŠÙ‚ Ø§Ù„Ù…Ø¶Ù…ÙˆÙ†.
      final home = Platform.environment['HOME'];
      final legacy =
          home != null && home.isNotEmpty ? Directory('$home/.raqeem_gym') : null;
      var usableLegacy = false;
      if (legacy != null) {
        try {
          if (!legacy.existsSync()) await legacy.create(recursive: true);
          usableLegacy = true;
        } catch (_) {
          usableLegacy = false;
        }
      }
      dirPath = usableLegacy
          ? legacy!.path
          : (await getApplicationSupportDirectory()).path;
    }
    final dir = Directory(dirPath);
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}${Platform.pathSeparator}.hw_trial_lock');
  }

  Future<String> _trialSignature(
    String iso,
    String machineId, {
    bool legacy = false,
  }) async {
    final key = legacy
        ? await _crypto.exportKeyBase64()
        : await _crypto.derivedKeyBase64('trial-hmac-v1');
    final mac = Hmac(sha256, utf8.encode(key))
        .convert(utf8.encode('$iso|$machineId'))
        .toString();
    return legacy ? mac : 'v2:$mac';
  }

  /// Ù…Ù‡Ù„Ø© Ø§Ù†ØªÙ‚Ø§Ù„ÙŠØ© Ù„Ù…Ø±Ø© ÙˆØ§Ø­Ø¯Ø© (30 ÙŠÙˆÙ…Ø§Ù‹) Ù„Ù„ØªØ«Ø¨ÙŠØªØ§Øª Ø§Ù„Ù‚Ø¯ÙŠÙ…Ø© ÙÙ‚Ø·:
  /// ØªÙÙ…Ù†Ø­ Ø¹Ù†Ø¯ Ø£ÙˆÙ„ ØªØ´ØºÙŠÙ„ Ù„Ù‡Ø°Ø§ Ø§Ù„Ø¥ØµØ¯Ø§Ø± Ù„Ùˆ ÙƒØ§Ù† Ø§Ù„Ø¬Ù‡Ø§Ø² ÙÙŠÙ‡ Ù…Ø³ØªØ®Ø¯Ù…ÙˆÙ† Ø¨Ø§Ù„ÙØ¹Ù„
  /// ÙˆØªØ±Ø®ÙŠØµÙ‡ ØºÙŠØ± ØµØ§Ù„Ø­ (Ø¨Ø¹Ø¯ ØªØ¯ÙˆÙŠØ± Ø§Ù„Ù…ÙØªØ§Ø­). Ø§Ù„ØªØ«Ø¨ÙŠØªØ§Øª Ø§Ù„Ø¬Ø¯ÙŠØ¯Ø© Ù„Ø§ ØªØ­ØµÙ„ Ø¹Ù„ÙŠÙ‡Ø§.
  Future<LicenseInfo> _applyGrace(LicenseInfo info, String machineId) async {
    if (info.isUsable) return info;
    try {
      final marker = await _readSetting(enforcementMarkerKey);

      if (marker == null) {
        // Ø£ÙˆÙ„ ØªØ´ØºÙŠÙ„ Ù„Ù‡Ø°Ø§ Ø§Ù„Ø¥ØµØ¯Ø§Ø± Ø¹Ù„Ù‰ Ù‡Ø°Ø§ Ø§Ù„Ø¬Ù‡Ø§Ø².
        final now = DateTime.now();
        await _writeSetting(enforcementMarkerKey, now.toIso8601String());
        final count = await database.rawQuery('SELECT COUNT(*) AS c FROM users');
        final users = (count.first['c'] as num?)?.toInt() ?? 0;
        if (users == 0) return info;

        final iso = now.toIso8601String();
        final signature = await _graceSignature(iso, machineId);
        await _writeSetting(graceStartedKey, iso);
        await _writeSetting(graceSignatureKey, signature);
        if (Platform.isWindows) {
          try {
            await Process.run('reg', ['add', registryTrialKey, '/v', 'GraceStartedAt', '/d', iso, '/f']);
            await Process.run('reg', ['add', registryTrialKey, '/v', 'GraceSig', '/d', signature, '/f']);
          } catch (_) {}
        }
        return _graceInfo(machineId, now, info);
      }

      final startedIso = await _readSetting(graceStartedKey) ??
          await _readGraceFromRegistry();
      if (startedIso == null) return info;
      final started = DateTime.tryParse(startedIso);
      if (started == null) return info;

      final signature = await _readSetting(graceSignatureKey) ??
          await _readGraceSignatureFromRegistry();
      final expected = await _graceSignature(startedIso, machineId);
      if (signature == null || !_constantTimeEquals(expected, signature)) {
        return info;
      }
      return _graceInfo(machineId, started, info);
    } catch (e) {
      debugPrint('[LicensingService] Grace check error: $e');
      return info;
    }
  }

  Future<String> _graceSignature(String iso, String machineId) async {
    final key = await _crypto.derivedKeyBase64('grace-hmac-v1');
    return Hmac(sha256, utf8.encode(key))
        .convert(utf8.encode('grace|$iso|$machineId'))
        .toString();
  }

  LicenseInfo _graceInfo(String machineId, DateTime started, LicenseInfo fallback) {
    final elapsed = DateTime.now().difference(started).inDays;
    final remaining = graceDays - elapsed;
    if (remaining <= 0) return fallback;
    return LicenseInfo(
      status: LicenseStatus.unlicensed,
      tier: LicenseTier.premium,
      machineId: machineId,
      daysRemaining: remaining,
      graceDaysRemaining: remaining,
      errorMessage:
          'Ù…Ù‡Ù„Ø© Ø§Ù†ØªÙ‚Ø§Ù„ÙŠØ© Ù„Ù„Ø¹Ù…Ù„Ø§Ø¡ Ø§Ù„Ù‚Ø¯Ø§Ù…Ù‰ â€” Ù…ØªØ¨Ù‚ÙŠ $remaining ÙŠÙˆÙ…. ÙØ¹Ù‘Ù„ ÙƒÙˆØ¯ Ø§Ù„ØªØ±Ø®ÙŠØµ Ø§Ù„Ø¬Ø¯ÙŠØ¯ Ù‚Ø¨Ù„ Ø§Ù†ØªÙ‡Ø§Ø¦Ù‡Ø§.',
    );
  }

  Future<String?> _readSetting(String key) async {
    try {
      final rows = await database.query(
        'app_settings',
        columns: ['value'],
        where: 'key = ?',
        whereArgs: [key],
        limit: 1,
      );
      final value = rows.isEmpty ? null : (rows.first['value'] as String?)?.trim();
      return (value == null || value.isEmpty) ? null : value;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeSetting(String key, String value) async {
    try {
      await database.insert(
        'app_settings',
        {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {}
  }

  Future<String?> _readGraceFromRegistry() async {
    if (!Platform.isWindows) return null;
    try {
      final res = await Process.run('reg', ['query', registryTrialKey]);
      if (res.exitCode != 0) return null;
      final match = RegExp(r'GraceStartedAt\s+REG_SZ\s+([^\r\n]+)')
          .firstMatch(res.stdout.toString());
      return match?.group(1)?.trim();
    } catch (_) {
      return null;
    }
  }

  Future<String?> _readGraceSignatureFromRegistry() async {
    if (!Platform.isWindows) return null;
    try {
      final res = await Process.run('reg', ['query', registryTrialKey]);
      if (res.exitCode != 0) return null;
      final match =
          RegExp(r'GraceSig\s+REG_SZ\s+([^\r\n]+)').firstMatch(res.stdout.toString());
      return match?.group(1)?.trim();
    } catch (_) {
      return null;
    }
  }

  bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  /// Ù‚Ø±Ø§Ø¡Ø© Ø³Ø¬Ù„ Ø§Ù„ØªØ¬Ø±Ø¨Ø© Ø§Ù„Ø¹ØªØ§Ø¯ÙŠ Ù…Ù† Ø¬Ù…ÙŠØ¹ Ø§Ù„Ù…ØµØ§Ø¯Ø± (Ù‚Ø§Ø¹Ø¯Ø© Ø§Ù„Ø¨ÙŠØ§Ù†Ø§Øª + Registry + Ù…Ù„Ù Ø§Ù„Ù†Ø¸Ø§Ù… Ø§Ù„Ù…Ø®ÙÙŠ)
  Future<_MachineTrialState?> _readMachineTrialRecord(String machineId) async {
    DateTime? earliestStartedAt;
    bool isConsumed = false;
    String? storedSig;

    // 1. ÙØ­Øµ Ù‚Ø§Ø¹Ø¯Ø© Ø§Ù„Ø¨ÙŠØ§Ù†Ø§Øª SQLite
    try {
      final rows = await database.query('app_settings',
          where: 'key IN (?, ?, ?)',
          whereArgs: [trialSettingKey, trialConsumedKey, trialSignatureKey]);
      for (final r in rows) {
        final k = r['key'] as String?;
        final v = (r['value'] as String? ?? '').trim();
        if (k == trialSettingKey && v.isNotEmpty) {
          final d = DateTime.tryParse(v);
          if (d != null) {
            earliestStartedAt = (earliestStartedAt == null || d.isBefore(earliestStartedAt)) ? d : earliestStartedAt;
          }
        } else if (k == trialConsumedKey && v == '1') {
          isConsumed = true;
        } else if (k == trialSignatureKey && v.isNotEmpty) {
          storedSig = v;
        }
      }
    } catch (e) {
      debugPrint('[LicensingService] DB read trial error: $e');
    }

    // 2. ÙØ­Øµ Windows Registry
    if (Platform.isWindows) {
      try {
        final res = await Process.run('reg', ['query', registryTrialKey]);
        if (res.exitCode == 0) {
          final out = res.stdout.toString();
          final mStarted = RegExp(r'TrialStartedAt\s+REG_SZ\s+([^\r\n]+)').firstMatch(out);
          if (mStarted != null && mStarted.group(1) != null) {
            final d = DateTime.tryParse(mStarted.group(1)!.trim());
            if (d != null) {
              earliestStartedAt = (earliestStartedAt == null || d.isBefore(earliestStartedAt)) ? d : earliestStartedAt;
            }
          }
          final mConsumed = RegExp(r'TrialConsumed\s+REG_SZ\s+([^\r\n]+)').firstMatch(out);
          if (mConsumed != null && mConsumed.group(1)?.trim() == '1') {
            isConsumed = true;
          }
          final mSig = RegExp(r'TrialSig\s+REG_SZ\s+([^\r\n]+)').firstMatch(out);
          if (mSig != null && mSig.group(1)!.trim().isNotEmpty) {
            storedSig = mSig.group(1)!.trim();
          }
        }
      } catch (e) {
        debugPrint('[LicensingService] Registry read trial error: $e');
      }
    }

    // 3. ÙØ­Øµ Ù…Ù„Ù Ø§Ù„Ù‚ÙÙ„ Ø§Ù„Ø¹ØªØ§Ø¯ÙŠ Ø§Ù„Ù…Ø®ÙÙŠ
    try {
      final file = await _getHardwareTrialFile();
      if (file.existsSync()) {
        final content = file.readAsStringSync().trim();
        final parts = content.split('|');
        if (parts.isNotEmpty) {
          final d = DateTime.tryParse(parts[0].trim());
          if (d != null) {
            earliestStartedAt = (earliestStartedAt == null || d.isBefore(earliestStartedAt)) ? d : earliestStartedAt;
          }
        }
        if (parts.length > 1 && parts[1].trim() == 'CONSUMED') {
          isConsumed = true;
        }
        if (parts.length > 3 && parts[3].trim().isNotEmpty) {
          storedSig = parts[3].trim();
        }
      }
    } catch (e) {
      debugPrint('[LicensingService] File read trial error: $e');
    }

    if (earliestStartedAt == null) {
      return null;
    }

    // Ø£ÙŠ ØªØ¹Ø¯ÙŠÙ„ Ø¹Ù„Ù‰ ØªØ§Ø±ÙŠØ® Ø§Ù„Ø¨Ø¯Ø§ÙŠØ© ÙŠÙƒØ³Ø± Ø§Ù„ØªÙˆÙ‚ÙŠØ¹ â†’ Ù†Ø¹ØªØ¨Ø± Ø§Ù„ØªØ¬Ø±Ø¨Ø© Ù…Ø³ØªÙ‡Ù„ÙƒØ©.
    if (storedSig != null && storedSig.isNotEmpty) {
      final expected = storedSig.startsWith('v2:')
          ? await _trialSignature(earliestStartedAt.toIso8601String(), machineId)
          : await _trialSignature(
              earliestStartedAt.toIso8601String(),
              machineId,
              legacy: true,
            );
      if (!_constantTimeEquals(expected, storedSig)) {
        isConsumed = true;
      }
    }

    // ÙØ­Øµ Ø§Ù„ØªÙ„Ø§Ø¹Ø¨ Ø¨Ø³Ø§Ø¹Ø© ÙˆØªØ§Ø±ÙŠØ® Ø§Ù„Ù†Ø¸Ø§Ù… Ø¥Ù„Ù‰ Ø§Ù„Ø®Ù„Ù (Anti Clock-Rollback)
    final now = DateTime.now();
    if (now.isBefore(earliestStartedAt)) {
      isConsumed = true;
    }

    // Ø¥Ø°Ø§ Ù…Ø± 15 ÙŠÙˆÙ…Ø§Ù‹ ØªØ¹ØªØ¨Ø± Ù…Ø³ØªÙ‡Ù„ÙƒØ© Ù†Ù‡Ø§Ø¦ÙŠØ§Ù‹ ÙˆÙ‚Ø·Ø¹ÙŠØ©
    if (now.difference(earliestStartedAt).inDays >= trialDays) {
      isConsumed = true;
    }

    final state = _MachineTrialState(
      startedAt: earliestStartedAt,
      isConsumed: isConsumed,
      machineId: machineId,
    );

    // Ù…Ø²Ø§Ù…Ù†Ø© ÙÙˆØ±ÙŠØ© Ù„Ù„Ù‚ÙÙ„ Ø§Ù„Ø¹ØªØ§Ø¯ÙŠ Ø¹Ø¨Ø± Ø¬Ù…ÙŠØ¹ Ø§Ù„Ø·Ø¨Ù‚Ø§Øª Ù„Ø¶Ù…Ø§Ù† Ø¹Ø¯Ù… Ø¥Ù…ÙƒØ§Ù†ÙŠØ© Ø§Ù„Ø§Ù„ØªÙØ§Ù Ø¹Ù„ÙŠÙ‡
    await _syncTrialRecordAcrossStores(state);

    return state;
  }

  /// Ù…Ø²Ø§Ù…Ù†Ø© ÙˆØªØ£Ù…ÙŠÙ† Ø­ÙØ¸ Ø³Ø¬Ù„ Ø§Ù„ØªØ¬Ø±Ø¨Ø© Ø¹Ù„Ù‰ Ø¬Ù…ÙŠØ¹ Ø§Ù„Ù…Ø³ØªÙˆÙŠØ§Øª
  Future<void> _syncTrialRecordAcrossStores(_MachineTrialState state) async {
    final iso = state.startedAt.toIso8601String();
    final signature = await _trialSignature(iso, state.machineId);

    // 1. Ø­ÙØ¸ ÙÙŠ Ù‚Ø§Ø¹Ø¯Ø© Ø¨ÙŠØ§Ù†Ø§Øª SQLite
    try {
      await database.insert(
        'app_settings',
        {'key': trialSettingKey, 'value': iso},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await database.insert(
        'app_settings',
        {'key': trialSignatureKey, 'value': signature},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      if (state.isConsumed) {
        await database.insert(
          'app_settings',
          {'key': trialConsumedKey, 'value': '1'},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    } catch (_) {}

    // 2. ØªØ«Ø¨ÙŠØª ÙÙŠ Windows Registry (Ù…Ø³ØªÙ‚Ù„ Ø¹Ù† Ù…Ù„ÙØ§Øª Ø§Ù„ØªØ·Ø¨ÙŠÙ‚ ÙˆÙ‚Ø§Ø¹Ø¯Ø© Ø§Ù„Ø¨ÙŠØ§Ù†Ø§Øª)
    if (Platform.isWindows) {
      try {
        await Process.run('reg', ['add', registryTrialKey, '/v', 'TrialStartedAt', '/d', iso, '/f']);
        await Process.run('reg', ['add', registryTrialKey, '/v', 'TrialMachineId', '/d', state.machineId, '/f']);
        await Process.run('reg', ['add', registryTrialKey, '/v', 'TrialDays', '/d', '$trialDays', '/f']);
        await Process.run('reg', ['add', registryTrialKey, '/v', 'TrialSig', '/d', signature, '/f']);
        if (state.isConsumed) {
          await Process.run('reg', ['add', registryTrialKey, '/v', 'TrialConsumed', '/d', '1', '/f']);
        }
      } catch (_) {}
    }

    // 3. ØªØ«Ø¨ÙŠØª ÙÙŠ Ù…Ù„Ù Ø§Ù„Ù‚ÙÙ„ Ø§Ù„Ø¹ØªØ§Ø¯ÙŠ Ø§Ù„Ù…Ø®ÙÙŠ Ù„Ù†Ø¸Ø§Ù… Ø§Ù„ØªØ´ØºÙŠÙ„
    try {
      final file = await _getHardwareTrialFile();
      final content = '$iso|${state.isConsumed ? 'CONSUMED' : 'ACTIVE'}|${state.machineId}|$signature';
      file.writeAsStringSync(content);
    } catch (_) {}
  }

  /// Ù‡Ù„ Ø§Ù„ÙØªØ±Ø© Ø§Ù„ØªØ¬Ø±ÙŠØ¨ÙŠØ© Ù…ØªØ§Ø­Ø© Ø­Ø§Ù„ÙŠØ§Ù‹ Ù„Ù„ØªØ´ØºÙŠÙ„ Ø¹Ù„Ù‰ Ù‡Ø°Ø§ Ø§Ù„Ø¬Ù‡Ø§Ø²ØŸ
  Future<bool> isTrialAvailable() async {
    final machineId = await getMachineId();
    final trial = await _readMachineTrialRecord(machineId);
    if (trial == null) return true;
    if (trial.isConsumed) return false;
    final elapsed = DateTime.now().difference(trial.startedAt);
    return elapsed.inDays < trialDays;
  }

  /// ÙŠÙØ¹Ù‘Ù„ Ø§Ù„Ù†Ø³Ø®Ø© Ø§Ù„ØªØ¬Ø±ÙŠØ¨ÙŠØ© Ø§Ù„Ù…Ø¬Ø§Ù†ÙŠØ© (15 ÙŠÙˆÙ…Ø§Ù‹) Ù…Ø±Ø© ÙˆØ§Ø­Ø¯Ø© ÙÙ‚Ø· ÙˆÙ‚Ø·Ø¹ÙŠØ© Ù„ÙƒÙ„ Ø¬Ù‡Ø§Ø²
  Future<LicenseInfo> startTrial() async {
    final machineId = await getMachineId();
    
    // Ù…Ù†Ø¹ ØªÙƒØ±Ø§Ø± Ø£Ùˆ Ø¥Ø¹Ø§Ø¯Ø© Ø¨Ø¯Ø¡ Ø§Ù„ØªØ¬Ø±Ø¨Ø© Ø¹Ù„Ù‰ Ù†ÙØ³ Ø§Ù„Ø¬Ù‡Ø§Ø²
    final existing = await _readMachineTrialRecord(machineId);
    if (existing != null) {
      final elapsed = DateTime.now().difference(existing.startedAt);
      if (existing.isConsumed || elapsed.inDays >= trialDays) {
        const errorMsg = 'Ù„Ù‚Ø¯ ØªÙ… Ø§Ø³ØªÙ‡Ù„Ø§Ùƒ Ø§Ù„ÙØªØ±Ø© Ø§Ù„ØªØ¬Ø±ÙŠØ¨ÙŠØ© Ø§Ù„Ù…Ø¬Ø§Ù†ÙŠØ© (15 ÙŠÙˆÙ…Ø§Ù‹) Ø¨Ø§Ù„ÙƒØ§Ù…Ù„ Ø¹Ù„Ù‰ Ù‡Ø°Ø§ Ø§Ù„Ø¬Ù‡Ø§Ø² Ø³Ø§Ø¨Ù‚Ø§Ù‹. Ù„Ø§ ÙŠÙ…ÙƒÙ† Ø¨Ø¯Ø¡ ÙØªØ±Ø© ØªØ¬Ø±ÙŠØ¨ÙŠØ© Ø¬Ø¯ÙŠØ¯Ø©ØŒ ÙŠÙ„Ø²Ù… ØªÙØ¹ÙŠÙ„ ÙƒÙˆØ¯ Ø§Ù„Ø§Ø´ØªØ±Ø§Ùƒ Ø§Ù„Ø±Ø³Ù…ÙŠ Ù„Ù„Ø§Ø³ØªÙ…Ø±Ø§Ø±.';
        final unlicensed = LicenseInfo(
          status: LicenseStatus.unlicensed,
          machineId: machineId,
          errorMessage: errorMsg,
          isTrialMode: false,
        );
        licenseNotifier.value = unlicensed;
        throw Exception(errorMsg);
      }

      // Ø¥Ø°Ø§ ÙƒØ§Ù†Øª Ø§Ù„ØªØ¬Ø±Ø¨Ø© Ù…Ø§ Ø²Ø§Ù„Øª Ø³Ø§Ø±ÙŠØ© Ø¶Ù…Ù† Ù…Ø¯Ø© Ø§Ù„Ù€ 15 ÙŠÙˆÙ…Ø§Ù‹
      final currentTrial = await _getTrialInfo(machineId);
      if (currentTrial != null && currentTrial.isTrialMode) {
        licenseNotifier.value = currentTrial;
        return currentTrial;
      }
    }
    
    // ØªØ´ØºÙŠÙ„ Ø§Ù„ØªØ¬Ø±Ø¨Ø© Ù„Ø£ÙˆÙ„ Ù…Ø±Ø© Ù‚Ø·Ø¹ÙŠØ© Ø¹Ù„Ù‰ Ù‡Ø°Ø§ Ø§Ù„Ø¬Ù‡Ø§Ø²
    final now = DateTime.now();
    final newState = _MachineTrialState(
      startedAt: now,
      isConsumed: false,
      machineId: machineId,
    );
    await _syncTrialRecordAcrossStores(newState);

    final info = LicenseInfo(
      status: LicenseStatus.unlicensed,
      tier: LicenseTier.premium,
      machineId: machineId,
      expiryDate: now.add(const Duration(days: trialDays)),
      daysRemaining: trialDays,
      isTrialMode: true,
      errorMessage: 'Ø£Ù†Øª Ø§Ù„Ø¢Ù† ÙÙŠ Ø§Ù„Ù†Ø³Ø®Ø© Ø§Ù„ØªØ¬Ø±ÙŠØ¨ÙŠØ© Ø§Ù„Ù…Ø¬Ø§Ù†ÙŠØ© Ù„Ù…Ø¯Ø© $trialDays ÙŠÙˆÙ…Ø§Ù‹.',
    );
    licenseNotifier.value = info;
    return info;
  }

  /// Ù…Ø¹Ù„ÙˆÙ…Ø§Øª Ø§Ù„Ù†Ø³Ø®Ø© Ø§Ù„ØªØ¬Ø±ÙŠØ¨ÙŠØ© Ø¥Ù† ÙƒØ§Ù†Øª Ù…Ø§ Ø²Ø§Ù„Øª Ø³Ø§Ø±ÙŠØ©ØŒ ÙˆØ¥Ù„Ø§ null.
  Future<LicenseInfo?> _getTrialInfo(String machineId) async {
    try {
      final state = await _readMachineTrialRecord(machineId);
      if (state == null) return null;
      if (state.isConsumed) return null;

      final elapsed = DateTime.now().difference(state.startedAt);
      if (elapsed.inDays >= trialDays) {
        return null;
      }

      final remaining = (trialDays - elapsed.inDays).clamp(1, trialDays);
      return LicenseInfo(
        status: LicenseStatus.unlicensed,
        tier: LicenseTier.premium,
        machineId: machineId,
        expiryDate: state.startedAt.add(const Duration(days: trialDays)),
        daysRemaining: remaining,
        isTrialMode: true,
      );
    } catch (e) {
      debugPrint('[LicensingService] Error reading trial state: $e');
      return null;
    }
  }

  /// Internal token verification â€” public so tests can exercise the exact
  /// signature / app-binding / machine / tier path used in production.
  LicenseInfo verifyToken(String token, String currentMachineId) {
    if (token.isEmpty) {
      return LicenseInfo(
        status: LicenseStatus.unlicensed,
        machineId: currentMachineId,
      );
    }

    try {
      final jwt = JWT.verify(
        token,
        RSAPublicKey(_publicKeyPem),
        checkExpiresIn: false, // We check exp manually for precise messaging
      );

      final payload = jwt.payload;
      if (payload is! Map<String, dynamic>) {
        return LicenseInfo(
          status: LicenseStatus.invalidSignature,
          machineId: currentMachineId,
          errorMessage: 'Ø¨Ù†ÙŠØ© ÙƒÙˆØ¯ Ø§Ù„ØªØ±Ø®ÙŠØµ ØºÙŠØ± ØµØ§Ù„Ø­Ø©',
        );
      }

      // أكواد إعادة تعيين كلمة المرور ليست تراخيص أبداً، حتى لو كانت
      // موقعة بنفس المفتاح ومربوطة بنفس الجهاز.
      if (payload.containsKey('purpose')) {
        return LicenseInfo(
          status: LicenseStatus.invalidSignature,
          machineId: currentMachineId,
          errorMessage: 'هذا الكود ليس كود ترخيص',
        );
      }

      if (payload['app'] != 'gym') {
        return LicenseInfo(
          status: LicenseStatus.invalidSignature,
          machineId: currentMachineId,
          errorMessage: 'Ù‡Ø°Ø§ Ø§Ù„ÙƒÙˆØ¯ Ù…Ø®ØµØµ Ù„ØªØ·Ø¨ÙŠÙ‚ Ø¢Ø®Ø±',
        );
      }

      final tokenMachineId = (payload['machine_id'] as String? ?? '').trim().toUpperCase();
      final clientName = (payload['client'] as String? ?? '').trim();
      final expTimestamp = payload['exp'] as int? ?? 0;

      // 1. Hardware Binding Check
      if (tokenMachineId != currentMachineId.toUpperCase()) {
        return LicenseInfo(
          status: LicenseStatus.machineMismatch,
          machineId: currentMachineId,
          clientName: clientName,
          errorMessage: 'ÙƒÙˆØ¯ Ø§Ù„ØªØ±Ø®ÙŠØµ Ù‡Ø°Ø§ Ù…Ø®ØµØµ Ù„Ø¬Ù‡Ø§Ø² ÙƒÙ…Ø¨ÙŠÙˆØªØ± Ø¢Ø®Ø±.\n(ÙƒÙˆØ¯ Ù‡Ø°Ø§ Ø§Ù„Ø¬Ù‡Ø§Ø²: $currentMachineId)',
        );
      }

      // 2. Expiration Check
      final expiryDate = DateTime.fromMillisecondsSinceEpoch(expTimestamp * 1000);
      final now = DateTime.now();

      if (now.isAfter(expiryDate)) {
        return LicenseInfo(
          status: LicenseStatus.expired,
          machineId: currentMachineId,
          clientName: clientName,
          expiryDate: expiryDate,
          daysRemaining: 0,
          errorMessage: 'Ø§Ù†ØªÙ‡Øª ØµÙ„Ø§Ø­ÙŠØ© Ù‡Ø°Ø§ Ø§Ù„ØªØ±Ø®ÙŠØµ Ø¨ØªØ§Ø±ÙŠØ® ${expiryDate.toLocal().toString().split(" ").first}. ÙŠØ±Ø¬Ù‰ Ø§Ù„ØªØ¬Ø¯ÙŠØ¯.',
        );
      }

      final daysRemaining = expiryDate.difference(now).inDays;
      final tierStr = (payload['tier'] as String? ??
              payload['plan'] as String? ??
              'premium')
          .trim()
          .toLowerCase();
      if (tierStr != 'standard' && tierStr != 'premium' && tierStr != 'pro') {
        return LicenseInfo(
          status: LicenseStatus.invalidSignature,
          machineId: currentMachineId,
          errorMessage: 'Ø¨Ø§Ù‚Ø© ØºÙŠØ± Ù…Ø¹Ø±ÙˆÙØ© Ø¯Ø§Ø®Ù„ ÙƒÙˆØ¯ Ø§Ù„ØªØ±Ø®ÙŠØµ ($tierStr)',
        );
      }
      final tier =
          (tierStr == 'standard') ? LicenseTier.standard : LicenseTier.premium;

      return LicenseInfo(
        status: LicenseStatus.active,
        tier: tier,
        machineId: currentMachineId,
        clientName: clientName,
        expiryDate: expiryDate,
        daysRemaining: daysRemaining,
      );
    } on JWTException catch (e) {
      return LicenseInfo(
        status: LicenseStatus.invalidSignature,
        machineId: currentMachineId,
        errorMessage: 'ØªÙˆÙ‚ÙŠØ¹ ÙƒÙˆØ¯ Ø§Ù„ØªØ±Ø®ÙŠØµ ØºÙŠØ± ØµØ§Ù„Ø­: ${e.message}',
      );
    } catch (e) {
      return LicenseInfo(
        status: LicenseStatus.invalidSignature,
        machineId: currentMachineId,
        errorMessage: 'ÙƒÙˆØ¯ ØªØ±Ø®ÙŠØµ ØºÙŠØ± ØµØ§Ù„Ø­: $e',
      );
    }
  }

  /// التحقق من كود إعادة تعيين كلمة مرور المدير الصادر من المورّد.
  ///
  /// العقد المشترك بين كل التطبيقات ومُصدر التراخيص:
  /// `app`, `machine_id`, `mid`, `iat`, `exp`, `jti`, `purpose` فقط،
  /// مع `purpose=password_reset` وتوقيع RS256 بنفس مفتاح التراخيص.
  /// تُرجع `jti` عند النجاح حتى يتحقق المستدعي من عدم إعادة استخدامه،
  /// وتُرجع null لأي رفض دون كشف سبب تفصيلي في واجهة الاسترداد.
  String? verifyPasswordResetToken(
    String token,
    String currentMachineId, {
    DateTime? now,
  }) {
    if (token.trim().isEmpty) return null;
    try {
      final jwt = JWT.verify(
        token.trim(),
        RSAPublicKey(_publicKeyPem),
        checkExpiresIn: false, // نتحقق من exp/iat يدوياً بنفس أسلوب الترخيص.
      );
      final payload = jwt.payload;
      if (payload is! Map<String, dynamic>) return null;

      const expectedClaims = {
        'app',
        'machine_id',
        'mid',
        'iat',
        'exp',
        'jti',
        'purpose',
      };
      if (payload.length != expectedClaims.length ||
          !payload.keys.toSet().containsAll(expectedClaims)) {
        return null;
      }
      if (payload['app'] != 'gym' ||
          payload['purpose'] != 'password_reset') {
        return null;
      }

      final machineIdClaim = payload['machine_id'];
      final midClaim = payload['mid'];
      if (machineIdClaim is! String || midClaim is! String) return null;
      final normalizedMachineId = machineIdClaim.trim().toUpperCase();
      final normalizedMid = midClaim.trim().toUpperCase();
      final normalizedCurrent = currentMachineId.trim().toUpperCase();
      if (normalizedMachineId.isEmpty ||
          normalizedMachineId != normalizedMid ||
          normalizedMachineId != normalizedCurrent) {
        return null;
      }

      final iat = _epochSeconds(payload['iat']);
      final exp = _epochSeconds(payload['exp']);
      if (iat == null || exp == null) return null;
      final nowSeconds =
          (now ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000;
      const clockSkewSeconds = 5 * 60;
      const maxLifetimeSeconds = 7 * 24 * 60 * 60;
      if (exp <= nowSeconds ||
          iat > nowSeconds + clockSkewSeconds ||
          exp <= iat ||
          exp - iat > maxLifetimeSeconds + clockSkewSeconds) {
        return null;
      }

      final jti = payload['jti'];
      if (jti is! String) return null;
      final uuidV4 = RegExp(
        r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-4[0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
      );
      if (!uuidV4.hasMatch(jti.trim())) return null;
      return jti.trim();
    } catch (_) {
      return null;
    }
  }

  static int? _epochSeconds(Object? value) {
    if (value is int) return value;
    if (value is num && value == value.roundToDouble()) {
      return value.toInt();
    }
    return null;
  }

  /// Activates the software with a newly entered license token
  Future<LicenseInfo> activateLicense(String rawToken) async {
    final cleanToken = rawToken.trim();
    final machineId = await getMachineId();
    final result = verifyToken(cleanToken, machineId);

    if (result.status == LicenseStatus.active) {
      await database.insert(
        'app_license',
        {
          'id': 1,
          'licenseToken': cleanToken,
          'activatedAt': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      licenseNotifier.value = result;
      debugPrint('[LicensingService] Software successfully activated for $machineId until ${result.expiryDate}');
    }

    return result;
  }

  /// Clears current license from database (e.g. for testing or transfer)
  Future<void> clearLicense() async {
    await database.delete('app_license', where: 'id = 1');
    final machineId = await getMachineId();
    licenseNotifier.value = LicenseInfo(
      status: LicenseStatus.unlicensed,
      machineId: machineId,
    );
  }
}
