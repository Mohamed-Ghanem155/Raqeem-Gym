import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';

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

  const LicenseInfo({
    required this.status,
    this.tier = LicenseTier.standard,
    required this.machineId,
    this.clientName = '',
    this.expiryDate,
    this.daysRemaining = 0,
    this.errorMessage,
    this.isTrialMode = false,
  });

  bool get isValid => status == LicenseStatus.active;
  bool get isPremium => (isValid && tier == LicenseTier.premium) || isTrialMode;
  bool get isStandard => isValid && tier == LicenseTier.standard && !isTrialMode;
  bool get isUnlicensed => status == LicenseStatus.unlicensed;

  /// عرض سعر الاشتراك الشهري
  String get monthlyPrice {
    if (isTrialMode) return 'مجاني (7 أيام trial)';
    return tier == LicenseTier.premium ? '300 ج.م/شهر 💎' : '200 ج.م/شهر 📊';
  }

  String get tierArabic {
    if (isTrialMode) return 'النسخة التجريبية (7 أيام) ⏳';
    return tier == LicenseTier.premium ? 'الباقة الاحترافية (PRO 👑)' : 'الباقة الأساسية (Standard 🛡️)';
  }

  String get trialInfo {
    if (isTrialMode) {
      final days = daysRemaining > 0 ? daysRemaining : 0;
      return 'Days remaining in trial: $days';
    }
    return 'لا يوجد trial نشط';
  }

  String get statusArabic {
    if (isTrialMode) {
      final days = daysRemaining > 0 ? daysRemaining : 0;
      return 'نسخة تجريبية مجانية متبقي منها $days يوم ⏳';
    }
    switch (status) {
      case LicenseStatus.active:
        return 'رخصة سارية ومفعلة ✅';
      case LicenseStatus.expired:
        return 'انتهت صلاحية رخصة البرنامج السنوية ❌';
      case LicenseStatus.machineMismatch:
        return 'كود الترخيص مخصص لجهاز كمبيوتر آخر ⚠️';
      case LicenseStatus.invalidSignature:
        return 'كود الترخيص غير صالح أو تالف ❌';
      case LicenseStatus.unlicensed:
        return 'البرنامج غير مفعل حالياً 🔒';
    }
  }
}

class LicensingService {
  final Database database;
  String? _cachedMachineId;

  late final ValueNotifier<LicenseInfo> licenseNotifier;

  /// مدة النسخة التجريبية المجانية بالأdays.
  static const int trialDays = 7;
  
  /// أسعار الاشتراكات الشهرية (بالجنيه المصري)
  static const int standardMonthlyPrice = 200;
  static const int premiumMonthlyPrice = 300;
  static const String trialSettingKey = 'license_trial_started_at';

  static const String publicKeyPem = '''-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAwyQwvPobCFP9202tP2yH
EdmEpUJ7cPlFijby0m+ESSu23YWG+JEfFDHbasv1CavGIwf+KDJ1SEKA0Zb4BNGh
o7FRDWPOZO5e1mOxl3eQ4t5R3fwM7tm+NjyPjXSLKI7vW/HqJRfrA4V9W8jMcOgw
0Gu1sc/8DM1GlQqHjlK81dakjXdoPDMj8jk0HLf6gZekbxpMrvM22qj0/WPgDPxV
wAdMRl/i9ujgg0DW8YsDWfCCD9XKVJ0EGlG3FfEgHtoot83Sw6H0ZgRuSbpV36TB
3tIwhp4jgnOKG4QgRN7OCmjuych2YERYaK+vqgWrI6sVQalut1uq13oBcbAVAVph
mwIDAQAB
-----END PUBLIC KEY-----''';

  LicensingService({required this.database}) {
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
        final info = LicenseInfo(
          status: LicenseStatus.unlicensed,
          machineId: machineId,
          errorMessage: 'لم يتم تفعيل البرنامج بعد. يرجى إدخال كود الترخيص.',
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
      final info = _verifyToken(token, machineId);
      licenseNotifier.value = info;
      return info;
    } catch (e) {
      final info = LicenseInfo(
        status: LicenseStatus.invalidSignature,
        machineId: machineId,
        errorMessage: 'خطأ أثناء قراءة الترخيص: $e',
      );
      licenseNotifier.value = info;
      return info;
    }
  }

  /// يفعّل النسخة التجريبية المجانية (7 أيام) مرة واحدة لكل جهاز
  Future<LicenseInfo> startTrial() async {
    final machineId = await getMachineId();
    
    // منع تكرار trial على نفس الجهاز
    final alreadyUsed = await _isTrialUsed(machineId);
    if (alreadyUsed) {
      // لو التجريب استخدم من قبل، ارفع erreur خليه يسجل دخول باش شغال trial قديم لو لسه ساري
      final trialInfo = await _getTrialInfo(machineId);
      if (trialInfo != null && trialInfo.isTrialMode) {
        licenseNotifier.value = trialInfo;
        return trialInfo;
      }
    }
    
    final now = DateTime.now();
    await database.insert(
      'app_settings',
      {'key': trialSettingKey, 'value': now.toIso8601String()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    final info = LicenseInfo(
      status: LicenseStatus.unlicensed,
      tier: LicenseTier.premium,
      machineId: machineId,
      expiryDate: now.add(const Duration(days: trialDays)),
      daysRemaining: trialDays,
      isTrialMode: true,
      errorMessage: 'أنت الآن في النسخة التجريبية المجانية لمدة $trialDays أيام.',
    );
    licenseNotifier.value = info;
    return info;
  }

  /// التحقق مما إذا جرت تجربة الاشتراك سابقاً على هذا الجهاز
  Future<bool> _isTrialUsed(String machineId) async {
    final rows = await database.query('app_settings',
        where: 'key = ?', whereArgs: [trialSettingKey]);
    if (rows.isEmpty) return false;
    final startedAt = DateTime.tryParse(rows.first['value'] as String? ?? '');
    if (startedAt == null) return false;
    // Allow trial only once per machine (not per install)
    final elapsed = DateTime.now().difference(startedAt);
    return elapsed.inDays >= 1; // trial already used if more than a day ago
  }

  /// معلومات النسخة التجريبية إن كانت ما زالت سارية، وإلا null.
  Future<LicenseInfo?> _getTrialInfo(String machineId) async {
    try {
      final rows = await database.query(
        'app_settings',
        where: 'key = ?',
        whereArgs: [trialSettingKey],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      final startedAt = DateTime.tryParse(rows.first['value'] as String? ?? '');
      if (startedAt == null) return null;

      final elapsed = DateTime.now().difference(startedAt);
      if (elapsed.inMinutes < 1) {
        // تفادي تكرار البدء في نفس اللحظة
        return LicenseInfo(
          status: LicenseStatus.unlicensed,
          tier: LicenseTier.premium,
          machineId: machineId,
          expiryDate: startedAt.add(const Duration(days: trialDays)),
          daysRemaining: trialDays,
          isTrialMode: true,
        );
      }
      if (elapsed.inDays >= trialDays) return null;

      final remaining = trialDays - elapsed.inDays;
      return LicenseInfo(
        status: LicenseStatus.unlicensed,
        tier: LicenseTier.premium,
        machineId: machineId,
        expiryDate: startedAt.add(const Duration(days: trialDays)),
        daysRemaining: remaining,
        isTrialMode: true,
      );
    } catch (e) {
      debugPrint('[LicensingService] Error reading trial state: $e');
      return null;
    }
  }

  /// Internal token verification
  LicenseInfo _verifyToken(String token, String currentMachineId) {
    if (token.isEmpty) {
      return LicenseInfo(
        status: LicenseStatus.unlicensed,
        machineId: currentMachineId,
      );
    }

    try {
      final jwt = JWT.verify(
        token,
        RSAPublicKey(publicKeyPem),
        checkExpiresIn: false, // We check exp manually for precise messaging
      );

      final payload = jwt.payload;
      if (payload is! Map<String, dynamic>) {
        return LicenseInfo(
          status: LicenseStatus.invalidSignature,
          machineId: currentMachineId,
          errorMessage: 'بنية كود الترخيص غير صالحة',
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
          errorMessage: 'كود الترخيص هذا مخصص لجهاز كمبيوتر آخر.\n(كود هذا الجهاز: $currentMachineId)',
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
          errorMessage: 'انتهت صلاحية هذا الترخيص بتاريخ ${expiryDate.toLocal().toString().split(" ").first}. يرجى التجديد.',
        );
      }

      final daysRemaining = expiryDate.difference(now).inDays;
      final tierStr = (payload['tier'] as String? ?? 'premium').trim().toLowerCase();
      final tier = (tierStr == 'standard') ? LicenseTier.standard : LicenseTier.premium;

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
        errorMessage: 'توقيع كود الترخيص غير صالح: ${e.message}',
      );
    } catch (e) {
      return LicenseInfo(
        status: LicenseStatus.invalidSignature,
        machineId: currentMachineId,
        errorMessage: 'كود ترخيص غير صالح: $e',
      );
    }
  }

  /// Activates the software with a newly entered license token
  Future<LicenseInfo> activateLicense(String rawToken) async {
    final cleanToken = rawToken.trim();
    final machineId = await getMachineId();
    final result = _verifyToken(cleanToken, machineId);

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
