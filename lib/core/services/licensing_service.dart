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

enum LicenseTier { standard, premium }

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

  /// هل يسمح البرنامج بالعمل الآن (ترخيص ساري أو تجربة نشطة فقط)؟
  bool get isUsable => isValid || isTrialMode;

  bool get isPremium => (isValid && tier == LicenseTier.premium) || isTrialMode;
  bool get isStandard =>
      isValid && tier == LicenseTier.standard && !isTrialMode;

  bool get isUnlicensed => status == LicenseStatus.unlicensed;

  /// عرض سعر الاشتراك الشهري
  String get monthlyPrice {
    if (isTrialMode) return 'مجاني (15 يوماً trial)';
    return tier == LicenseTier.premium ? '300 ج.م/شهر 💎' : '200 ج.م/شهر 📊';
  }

  String get tierArabic {
    if (isTrialMode) return 'النسخة التجريبية (15 يوماً) ⏳';
    return tier == LicenseTier.premium
        ? 'الباقة الاحترافية (PRO 👑)'
        : 'الباقة الأساسية (Standard 🛡️)';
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

  /// مدة النسخة التجريبية المجانية بالأيام (نصف شهر = 15 يوماً).
  static const int trialDays = 15;

  /// أسعار الاشتراكات الشهرية (بالجنيه المصري)
  static const int standardMonthlyPrice = 200;
  static const int premiumMonthlyPrice = 300;
  static const String trialSettingKey = 'license_trial_started_at';
  static const String trialConsumedKey = 'license_trial_consumed';
  static const String trialSignatureKey = 'license_trial_sig';
  static const String registryTrialKey = r'HKCU\Software\RaqeemGym';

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
  }) : _crypto = crypto ?? SecureCryptoService(),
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
      debugPrint(
        '[LicensingService] DB read installation_machine_id error: $e',
      );
    }

    // 2. On Windows: Try reading the hardware MachineGuid from Registry
    if (Platform.isWindows) {
      try {
        final result = await Process.run('cmd', [
          '/c',
          'reg query HKEY_LOCAL_MACHINE\\SOFTWARE\\Microsoft\\Cryptography /v MachineGuid',
        ]);

        if (result.exitCode == 0) {
          final output = result.stdout.toString();
          final match = RegExp(
            r'MachineGuid\s+REG_SZ\s+([A-Fa-f0-9\-]+)',
          ).firstMatch(output);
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
    final p1 = rand
        .nextInt(0xFFFFFF)
        .toRadixString(16)
        .padLeft(6, '0')
        .toUpperCase();
    final p2 = rand
        .nextInt(0xFFFFFF)
        .toRadixString(16)
        .padLeft(6, '0')
        .toUpperCase();
    final fallback = 'GYM-AND-$p1-$p2';

    _cachedMachineId = fallback;
    await _persistMachineId(fallback);
    return fallback;
  }

  Future<void> _persistMachineId(String id) async {
    try {
      await database.insert('app_settings', {
        'key': 'installation_machine_id',
        'value': id,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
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
      final info = verifyToken(token, machineId);
      licenseNotifier.value = info;
      return info;
    } catch (e) {
      final info = LicenseInfo(
        status: LicenseStatus.invalidSignature,
        machineId: machineId,
        errorMessage: 'تعذّرت قراءة كود الترخيص — تأكد من الكود وحاول مرة أخرى',
      );
      licenseNotifier.value = info;
      return info;
    }
  }

  /// مسار ملف القفل العتادي الدائم للنسخة التجريبية على مستوى نظام التشغيل
  Future<File> _getHardwareTrialFile() async {
    late String dirPath;
    if (Platform.isWindows) {
      // احتفظ بمسار الويندوز الحالي عشان ملفات التجربة القديمة تفضل مقروءة.
      final localAppData =
          Platform.environment['LOCALAPPDATA'] ??
          Platform.environment['APPDATA'] ??
          r'C:\ProgramData';
      dirPath = '$localAppData\\RaqeemGym';
    } else {
      // macOS/Linux: احتفظ بالمسار القديم ~/.raqeem_gym عشان ملفات التجربة
      // القديمة تفضل مقروءة. أندرويد/iOS: HOME غالبًا مش متاح أو للقراءة فقط،
      // فنرجع لمجلد التطبيق المضمون.
      final home = Platform.environment['HOME'];
      final legacy = home != null && home.isNotEmpty
          ? Directory('$home/.raqeem_gym')
          : null;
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
    final mac = Hmac(
      sha256,
      utf8.encode(key),
    ).convert(utf8.encode('$iso|$machineId')).toString();
    return legacy ? mac : 'v2:$mac';
  }

  bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  /// قراءة سجل التجربة العتادي من جميع المصادر (قاعدة البيانات + Registry + ملف النظام المخفي)
  Future<_MachineTrialState?> _readMachineTrialRecord(String machineId) async {
    DateTime? earliestStartedAt;
    bool isConsumed = false;
    String? storedSig;

    // 1. فحص قاعدة البيانات SQLite
    try {
      final rows = await database.query(
        'app_settings',
        where: 'key IN (?, ?, ?)',
        whereArgs: [trialSettingKey, trialConsumedKey, trialSignatureKey],
      );
      for (final r in rows) {
        final k = r['key'] as String?;
        final v = (r['value'] as String? ?? '').trim();
        if (k == trialSettingKey && v.isNotEmpty) {
          final d = DateTime.tryParse(v);
          if (d != null) {
            earliestStartedAt =
                (earliestStartedAt == null || d.isBefore(earliestStartedAt))
                ? d
                : earliestStartedAt;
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

    // 2. فحص Windows Registry
    if (Platform.isWindows) {
      try {
        final res = await Process.run('reg', ['query', registryTrialKey]);
        if (res.exitCode == 0) {
          final out = res.stdout.toString();
          final mStarted = RegExp(
            r'TrialStartedAt\s+REG_SZ\s+([^\r\n]+)',
          ).firstMatch(out);
          if (mStarted != null && mStarted.group(1) != null) {
            final d = DateTime.tryParse(mStarted.group(1)!.trim());
            if (d != null) {
              earliestStartedAt =
                  (earliestStartedAt == null || d.isBefore(earliestStartedAt))
                  ? d
                  : earliestStartedAt;
            }
          }
          final mConsumed = RegExp(
            r'TrialConsumed\s+REG_SZ\s+([^\r\n]+)',
          ).firstMatch(out);
          if (mConsumed != null && mConsumed.group(1)?.trim() == '1') {
            isConsumed = true;
          }
          final mSig = RegExp(
            r'TrialSig\s+REG_SZ\s+([^\r\n]+)',
          ).firstMatch(out);
          if (mSig != null && mSig.group(1)!.trim().isNotEmpty) {
            storedSig = mSig.group(1)!.trim();
          }
        }
      } catch (e) {
        debugPrint('[LicensingService] Registry read trial error: $e');
      }
    }

    // 3. فحص ملف القفل العتادي المخفي
    try {
      final file = await _getHardwareTrialFile();
      if (file.existsSync()) {
        final content = file.readAsStringSync().trim();
        final parts = content.split('|');
        if (parts.isNotEmpty) {
          final d = DateTime.tryParse(parts[0].trim());
          if (d != null) {
            earliestStartedAt =
                (earliestStartedAt == null || d.isBefore(earliestStartedAt))
                ? d
                : earliestStartedAt;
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

    // أي تعديل على تاريخ البداية يكسر التوقيع → نعتبر التجربة مستهلكة.
    if (storedSig != null && storedSig.isNotEmpty) {
      final expected = storedSig.startsWith('v2:')
          ? await _trialSignature(
              earliestStartedAt.toIso8601String(),
              machineId,
            )
          : await _trialSignature(
              earliestStartedAt.toIso8601String(),
              machineId,
              legacy: true,
            );
      if (!_constantTimeEquals(expected, storedSig)) {
        isConsumed = true;
      }
    }

    // فحص التلاعب بساعة وتاريخ النظام إلى الخلف (Anti Clock-Rollback)
    final now = DateTime.now();
    if (now.isBefore(earliestStartedAt)) {
      isConsumed = true;
    }

    // إذا مر 15 يوماً تعتبر مستهلكة نهائياً وقطعية
    if (now.difference(earliestStartedAt).inDays >= trialDays) {
      isConsumed = true;
    }

    final state = _MachineTrialState(
      startedAt: earliestStartedAt,
      isConsumed: isConsumed,
      machineId: machineId,
    );

    // مزامنة فورية للقفل العتادي عبر جميع الطبقات لضمان عدم إمكانية الالتفاف عليه
    await _syncTrialRecordAcrossStores(state);

    return state;
  }

  /// مزامنة وتأمين حفظ سجل التجربة على جميع المستويات
  Future<void> _syncTrialRecordAcrossStores(_MachineTrialState state) async {
    final iso = state.startedAt.toIso8601String();
    final signature = await _trialSignature(iso, state.machineId);

    // 1. حفظ في قاعدة بيانات SQLite
    try {
      await database.insert('app_settings', {
        'key': trialSettingKey,
        'value': iso,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await database.insert('app_settings', {
        'key': trialSignatureKey,
        'value': signature,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      if (state.isConsumed) {
        await database.insert('app_settings', {
          'key': trialConsumedKey,
          'value': '1',
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    } catch (_) {}

    // 2. تثبيت في Windows Registry (مستقل عن ملفات التطبيق وقاعدة البيانات)
    if (Platform.isWindows) {
      try {
        await Process.run('reg', [
          'add',
          registryTrialKey,
          '/v',
          'TrialStartedAt',
          '/d',
          iso,
          '/f',
        ]);
        await Process.run('reg', [
          'add',
          registryTrialKey,
          '/v',
          'TrialMachineId',
          '/d',
          state.machineId,
          '/f',
        ]);
        await Process.run('reg', [
          'add',
          registryTrialKey,
          '/v',
          'TrialDays',
          '/d',
          '$trialDays',
          '/f',
        ]);
        await Process.run('reg', [
          'add',
          registryTrialKey,
          '/v',
          'TrialSig',
          '/d',
          signature,
          '/f',
        ]);
        if (state.isConsumed) {
          await Process.run('reg', [
            'add',
            registryTrialKey,
            '/v',
            'TrialConsumed',
            '/d',
            '1',
            '/f',
          ]);
        }
      } catch (_) {}
    }

    // 3. تثبيت في ملف القفل العتادي المخفي لنظام التشغيل
    try {
      final file = await _getHardwareTrialFile();
      final content =
          '$iso|${state.isConsumed ? 'CONSUMED' : 'ACTIVE'}|${state.machineId}|$signature';
      file.writeAsStringSync(content);
    } catch (_) {}
  }

  /// هل الفترة التجريبية متاحة حالياً للتشغيل على هذا الجهاز؟
  Future<bool> isTrialAvailable() async {
    final machineId = await getMachineId();
    final trial = await _readMachineTrialRecord(machineId);
    if (trial == null) return true;
    if (trial.isConsumed) return false;
    final elapsed = DateTime.now().difference(trial.startedAt);
    return elapsed.inDays < trialDays;
  }

  /// يفعّل النسخة التجريبية المجانية (15 يوماً) مرة واحدة فقط وقطعية لكل جهاز
  Future<LicenseInfo> startTrial() async {
    final machineId = await getMachineId();

    // منع تكرار أو إعادة بدء التجربة على نفس الجهاز
    final existing = await _readMachineTrialRecord(machineId);
    if (existing != null) {
      final elapsed = DateTime.now().difference(existing.startedAt);
      if (existing.isConsumed || elapsed.inDays >= trialDays) {
        const errorMsg =
            'لقد تم استهلاك الفترة التجريبية المجانية (15 يوماً) بالكامل على هذا الجهاز سابقاً. لا يمكن بدء فترة تجريبية جديدة، يلزم تفعيل كود الاشتراك الرسمي للاستمرار.';
        final unlicensed = LicenseInfo(
          status: LicenseStatus.unlicensed,
          machineId: machineId,
          errorMessage: errorMsg,
          isTrialMode: false,
        );
        licenseNotifier.value = unlicensed;
        throw Exception(errorMsg);
      }

      // إذا كانت التجربة ما زالت سارية ضمن مدة الـ 15 يوماً
      final currentTrial = await _getTrialInfo(machineId);
      if (currentTrial != null && currentTrial.isTrialMode) {
        licenseNotifier.value = currentTrial;
        return currentTrial;
      }
    }

    // تشغيل التجربة لأول مرة قطعية على هذا الجهاز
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
      errorMessage:
          'أنت الآن في النسخة التجريبية المجانية لمدة $trialDays يوماً.',
    );
    licenseNotifier.value = info;
    return info;
  }

  /// معلومات النسخة التجريبية إن كانت ما زالت سارية، وإلا null.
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
          errorMessage: 'بنية كود الترخيص غير صالحة',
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
          errorMessage: 'هذا الكود مخصص لتطبيق آخر',
        );
      }

      final tokenMachineId = (payload['machine_id'] as String? ?? '')
          .trim()
          .toUpperCase();
      final clientName = (payload['client'] as String? ?? '').trim();
      final expTimestamp = payload['exp'] as int? ?? 0;

      // 1. Hardware Binding Check
      if (tokenMachineId != currentMachineId.toUpperCase()) {
        return LicenseInfo(
          status: LicenseStatus.machineMismatch,
          machineId: currentMachineId,
          clientName: clientName,
          errorMessage:
              'كود الترخيص هذا مخصص لجهاز كمبيوتر آخر.\n(كود هذا الجهاز: $currentMachineId)',
        );
      }

      // 2. Expiration Check
      final expiryDate = DateTime.fromMillisecondsSinceEpoch(
        expTimestamp * 1000,
      );
      final now = DateTime.now();

      if (now.isAfter(expiryDate)) {
        return LicenseInfo(
          status: LicenseStatus.expired,
          machineId: currentMachineId,
          clientName: clientName,
          expiryDate: expiryDate,
          daysRemaining: 0,
          errorMessage:
              'انتهت صلاحية هذا الترخيص بتاريخ ${expiryDate.toLocal().toString().split(" ").first}. يرجى التجديد.',
        );
      }

      final daysRemaining = expiryDate.difference(now).inDays;
      final tierStr =
          (payload['tier'] as String? ??
                  payload['plan'] as String? ??
                  'premium')
              .trim()
              .toLowerCase();
      if (tierStr != 'standard' && tierStr != 'premium' && tierStr != 'pro') {
        return LicenseInfo(
          status: LicenseStatus.invalidSignature,
          machineId: currentMachineId,
          errorMessage: 'باقة غير معروفة داخل كود الترخيص ($tierStr)',
        );
      }
      final tier = (tierStr == 'standard')
          ? LicenseTier.standard
          : LicenseTier.premium;

      return LicenseInfo(
        status: LicenseStatus.active,
        tier: tier,
        machineId: currentMachineId,
        clientName: clientName,
        expiryDate: expiryDate,
        daysRemaining: daysRemaining,
      );
    } on JWTException catch (e) {
      // التفاصيل التقنية للسجل فقط، والمشغّل يرى رسالة عربية بسيطة.
      debugPrint('[LicensingService] JWT verify failed: ${e.message}');
      return LicenseInfo(
        status: LicenseStatus.invalidSignature,
        machineId: currentMachineId,
        errorMessage:
            'كود الترخيص غير صحيح — تأكد أنك نسخت الكود كاملًا وحاول مرة أخرى',
      );
    } catch (e) {
      debugPrint('[LicensingService] Token verify failed: $e');
      return LicenseInfo(
        status: LicenseStatus.invalidSignature,
        machineId: currentMachineId,
        errorMessage:
            'كود الترخيص غير صحيح — تأكد أنك نسخت الكود كاملًا وحاول مرة أخرى',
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
      if (payload['app'] != 'gym' || payload['purpose'] != 'password_reset') {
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
      final nowSeconds = (now ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000;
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
      await database.insert('app_license', {
        'id': 1,
        'licenseToken': cleanToken,
        'activatedAt': DateTime.now().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      licenseNotifier.value = result;
      debugPrint(
        '[LicensingService] Software successfully activated for $machineId until ${result.expiryDate}',
      );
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
