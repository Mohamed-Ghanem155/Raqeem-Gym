import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import '../../features/crm/domain/entities/crm_settings.dart';
import '../../features/crm/domain/entities/crm_message_log.dart';
import '../../features/members/domain/entities/member.dart';
import 'crm_license_key_validator.dart';
import 'whatsapp_cloud_api_service.dart';
import '../../injection_container.dart';
import 'gym_profile_service.dart';
import 'licensing_service.dart';
import 'secure_settings_service.dart';
import 'package:gym/core/utils/external_launcher.dart';

/// عنصر تذكير جاهز للتجهيز اليدوي — وضع wa.me المجاني.
/// لا يحمل أي حالة إرسال؛ يعرض الرسالة فقط وينتظر ضغطة الموظف.
class ManualReminderItem {
  final String recipientName;
  final String recipientPhone;
  /// 'renewal' | 'winback' | 'expired'
  final String messageType;
  final String messageText;
  final String? detail;

  const ManualReminderItem({
    required this.recipientName,
    required this.recipientPhone,
    required this.messageType,
    required this.messageText,
    this.detail,
  });

  String get typeArabic {
    switch (messageType) {
      case 'renewal': return 'قرب انتهاء الاشتراك';
      case 'expired': return 'انتهى الاشتراك';
      case 'winback': return 'استعادة غائب';
      default: return messageType;
    }
  }
}

class CrmService {
  final Database _db;
  final SecureSettingsService _secure;

  final ValueNotifier<CrmSettings?> settingsNotifier = ValueNotifier<CrmSettings?>(null);
  final ValueNotifier<String> gatewayStatusNotifier = ValueNotifier<String>('disconnected'); // 'disconnected', 'pairing_ready', 'connected'
  final ValueNotifier<String?> pairingQrDataNotifier = ValueNotifier<String?>(null);

  Timer? _autoSendTimer;
  Timer? _autoSendInitialTimer;

  CrmSettings? get settings => settingsNotifier.value;

  /// هل موديول الـ CRM متاح ومفعل؟
  /// يُفعَّل تلقائياً إذا كانت باقة التطبيق PRO (أو التجربة المجانية للباقة نشطة)،
  /// دون الحاجة لأي مفتاح ترخيص منفصل لـ CRM.
  bool get isCrmUnlocked {
    try {
      if (sl.isRegistered<LicensingService>()) {
        final licensing = sl<LicensingService>();
        if (licensing.current.isPremium) return true;
      }
    } catch (_) {}
    return settings?.isCrmUnlocked ?? false;
  }

  CrmService({required Database database, SecureSettingsService? secureSettings})
      : _db = database,
        _secure = secureSettings ?? SecureSettingsService();

  Future<void> init() async {
    await loadSettings();
  }

  Future<CrmSettings> loadSettings() async {
    try {
      final rows = await _db.query('crm_settings', where: 'id = 1');
      if (rows.isNotEmpty) {
        var s = CrmSettings.fromMap(rows.first);

        // التوكن الحساس يُقرأ من مخزن الأسرار، مع ترحيل أي قيمة قديمة من DB.
        final legacyToken = s.waMetaAccessToken;
        final secureToken = await _secure.readWaToken();
        if (secureToken != null && secureToken.isNotEmpty) {
          s = s.copyWith(waMetaAccessToken: secureToken);
        } else if (legacyToken.isNotEmpty) {
          await _secure.writeWaToken(legacyToken);
          await _db.update(
            'crm_settings',
            {'waMetaAccessToken': ''},
            where: 'id = 1',
          );
        }

        // Check if trial has expired (15 days)
        if (s.isTrialActive && s.trialStartedAt != null && s.crmLicenseKey.isEmpty) {
          final start = DateTime.tryParse(s.trialStartedAt!) ?? DateTime.now();
          final diff = DateTime.now().difference(start).inDays;
          if (diff >= LicensingService.trialDays) {
            s = s.copyWith(isTrialActive: false);
            await _db.update('crm_settings', {'isTrialActive': 0}, where: 'id = 1');
          }
        }

        settingsNotifier.value = s;
        if (s.whatsappConnected) {
          gatewayStatusNotifier.value = 'connected';
        }
        return s;
      }
    } catch (e) {
      debugPrint('Error loading CRM settings: $e');
    }

    final defaultSettings = CrmSettings(
      welcomeMessageTemplate: 'أهلاً بك كابتن {اسم_العضو} في عائلة {اسم_الجيم}! 🏋️\nسعداء بانضمامك معنا. كود اشتراكك هو: {كود_العضو}.\nلأي استفسار يمكنك التواصل معنا دائماً عبر هذا الرقم.',
      renewalMessageTemplate: 'مرحباً كابتن {اسم_العضو} 🌹\nنود تذكيرك بأن اشتراكك في {اسم_الجيم} سينتهي خلال {الأيام_المتبقية} أيام (بتاريخ {تاريخ_الانتهاء}).\nبادر بالتجديد للحفاظ على استمرارية لياقتك وعروض التجديد الحصرية! 💪',
      receiptMessageTemplate: 'إيصال دفع رسمي من {اسم_الجيم} 🧾\nعزيزي كابتن {اسم_العضو}، تم استلام مبلغ {المبلغ} {العملة} بنجاح مقابل: {نوع_المعاملة}.\nشكراً لثقتكم بنا! 🏋️',
      inBodyMessageTemplate: 'تقرير InBody والتحول البدني من {اسم_الجيم} 📊\nكابتن {اسم_العضو}، تم تسجيل قياساتك الجديدة بنجاح:\n• الوزن: {الوزن} كجم\n• مؤشر كتلة الجسم BMI: {مؤشر_BMI}\n• معدل الحرق الأساسي BMR: {معدل_الحرق} سعرة\nعاش يا كابتن واستمر في التقدم نحو هدفك! 🎯',
      winBackMessageTemplate: 'وحشتنا في الجيم يا كابتن {اسم_العضو}! 🏋️\nلاحظنا غيابك من {أيام_الغياب} أيام، وعضلاتك بتناديك! ننتظرك اليوم في {اسم_الجيم} لتمرين حماسي وكسر الروتين 💪',
    );
    settingsNotifier.value = defaultSettings;
    return defaultSettings;
  }

  Future<void> updateSettings(CrmSettings newSettings) async {
    final token = newSettings.waMetaAccessToken.trim();
    if (token.isNotEmpty) {
      await _secure.writeWaToken(token);
    } else {
      await _secure.clearWaToken();
    }

    // لا نكتب التوكن في قاعدة البيانات أبدًا.
    final stored = newSettings.copyWith(waMetaAccessToken: '');
    await _db.update('crm_settings', stored.toMap(), where: 'id = 1');
    settingsNotifier.value = newSettings;
  }

  Future<bool> activateCrmLicense(String key) async {
    final cleanKey = key.trim().toUpperCase();
    if (cleanKey.isEmpty) return false;

    // التحقق من صيغة المفتاح + رقم تحقق (checksum) لتجاوز مفتاح عشوائي.
    final pattern = RegExp(r'^(CRM|VIP)-[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$');
    if (!pattern.hasMatch(cleanKey)) {
      debugPrint('[CRM] Invalid license key format: $cleanKey');
      return false;
    }

    if (!CrmLicenseKeyValidator.isValid(cleanKey)) {
      debugPrint('[CRM] Invalid license key checksum: $cleanKey');
      return false;
    }

    final updated = settingsNotifier.value?.copyWith(
      crmLicenseKey: cleanKey,
      isTrialActive: false,
    );
    if (updated != null) {
      await updateSettings(updated);
      return true;
    }
    return false;
  }

  // Direct WhatsApp Connection & Gateway
  void startQrPairing() {
    gatewayStatusNotifier.value = 'pairing_ready';
  }

  Future<void> connectWhatsAppNumber(String phoneNumber) async {
    gatewayStatusNotifier.value = 'connected';
    pairingQrDataNotifier.value = null;

    final gymPhone = sl<GymProfileService>().profile.phone;
    final targetPhone = phoneNumber.trim().isNotEmpty
        ? phoneNumber.trim()
        : (gymPhone.isNotEmpty ? gymPhone : '01000000000');

    final updated = settingsNotifier.value?.copyWith(
      whatsappConnected: true,
      connectedPhoneNumber: targetPhone,
    );
    if (updated != null) {
      await updateSettings(updated);
    }
  }

  Future<void> confirmPairingSuccess({required String phoneNumber}) async {
    await connectWhatsAppNumber(phoneNumber);
  }

  /// هل إعداد WhatsApp Cloud API مكتمل وجاهز للإرسال الحقيقي؟
  bool get isMetaCloudConfigured {
    final s = settingsNotifier.value;
    if (s == null) return false;
    return s.waProvider == 'meta_cloud' &&
        s.waMetaPhoneNumberId.trim().isNotEmpty &&
        s.waMetaAccessToken.trim().isNotEmpty;
  }

  /// إرسال رسالة واتساب — يوجه للإرسال الحقيقي (Meta Cloud API) إذا كان مُعدّاً،
  /// أو يفتح محادثة واتساب (Click-to-chat) كحل احتياطي.
  Future<WhatsAppSendResult> sendWhatsAppMessage({
    required String phone,
    required String message,
  }) async {
    final s = settingsNotifier.value;
    if (s != null && s.waProvider == 'meta_cloud' && isMetaCloudConfigured) {
      final service = sl<WhatsAppCloudApiService>();
      return await service.sendTextMessage(
        phoneNumberId: s.waMetaPhoneNumberId.trim(),
        accessToken: s.waMetaAccessToken.trim(),
        to: phone,
        body: message,
        apiVersion: s.waMetaApiVersion.trim().isEmpty ? 'v21.0' : s.waMetaApiVersion.trim(),
      );
    }

    // الحل الاحتياطي: فتح محادثة واتساب بالرسالة جاهزة (يضغط الموظف «إرسال»)
    final opened = await sendDirectWhatsApp(phone: phone, message: message);
    return WhatsAppSendResult(
      ok: opened,
      errorMessage: opened ? null : 'تعذر فتح محادثة واتساب على هذا الجهاز',
    );
  }

  /// إرسال رسالة اختبار للتأكد من صحة الربط (للاستخدام في الإعدادات).
  Future<WhatsAppSendResult> sendTestMessage({required String toPhone}) async {
    final s = settingsNotifier.value;
    if (s == null) {
      return WhatsAppSendResult.failure(errorMessage: 'بيانات CRM غير محمّلة بعد');
    }
    if (s.waProvider == 'meta_cloud' && isMetaCloudConfigured) {
      final service = sl<WhatsAppCloudApiService>();
      return await service.sendTextMessage(
        phoneNumberId: s.waMetaPhoneNumberId.trim(),
        accessToken: s.waMetaAccessToken.trim(),
        to: toPhone,
        body: 'اختبار ربط واتساب Cloud API من نظام MG-Raqeem Gym ✅\nالربط يعمل بنجاح.',
        apiVersion: s.waMetaApiVersion.trim().isEmpty ? 'v21.0' : s.waMetaApiVersion.trim(),
      );
    }
    return WhatsAppSendResult.failure(
      errorMessage: 'اخترت «إرسال حقيقي (Meta Cloud API)» لكن البيانات ناقصة — أدخل Phone Number ID وAccess Token أولاً.',
    );
  }

  /// يفتح محادثة واتساب برسالة جاهزة (نمط Click-to-chat).
  ///
  /// ملاحظة مهمة: هذا النظام **ليس بوتاً صامتاً على السيرفر**؛ فهو يفتح نافذة
  /// واتساب (المتصفح أو تطبيق سطح المكتب) بالرسالة مملوءة مسبقاً، وعلى الموظف
  /// الضغط على «إرسال» لإتمام العملية.
  Future<bool> sendDirectWhatsApp({
    required String phone,
    required String message,
  }) async {
    try {
      final cleanPhone = phone.replaceAll(RegExp(r'[^0-9]'), '');
      if (cleanPhone.isEmpty) return false;
      final fullPhone = cleanPhone.startsWith('0') ? '2$cleanPhone' : cleanPhone;
      final encodedMsg = Uri.encodeComponent(message);
      final urlStr = 'https://wa.me/$fullPhone?text=$encodedMsg';

      // يفتح واتساب على كل المنصات (أندرويد / Windows / …)
      final opened = await ExternalLauncher.openUrl(urlStr);
      if (!opened) {
        debugPrint('[CRM Direct WhatsApp] launch failed for $urlStr');
      }
      return opened;
    } catch (e) {
      debugPrint('[CRM Direct WhatsApp Error] $e');
      return false;
    }
  }

  Future<void> disconnectGateway() async {
    gatewayStatusNotifier.value = 'disconnected';
    pairingQrDataNotifier.value = null;

    final updated = settingsNotifier.value?.copyWith(
      whatsappConnected: false,
      connectedPhoneNumber: '',
    );
    if (updated != null) {
      await updateSettings(updated);
    }
  }

  Future<String?> _lookupMemberPhone({int? memberId, String? memberName}) async {
    try {
      if (memberId != null) {
        final res = await _db.query('members', columns: ['phone'], where: 'id = ?', whereArgs: [memberId]);
        if (res.isNotEmpty && res.first['phone'] != null) {
          return res.first['phone'] as String;
        }
      }
      if (memberName != null && memberName.isNotEmpty) {
        final res = await _db.query('members', columns: ['phone'], where: 'name = ?', whereArgs: [memberName]);
        if (res.isNotEmpty && res.first['phone'] != null) {
          return res.first['phone'] as String;
        }
      }
    } catch (_) {}
    return null;
  }

  String formatTemplate(String template, Map<String, String> values) {
    var result = template.replaceAll(r'\n', '\n');
    final profile = sl<GymProfileService>().profile;

    // Default system values
    final allValues = {
      'اسم_الجيم': profile.gymName,
      'العملة': profile.currency,
      'هاتف_الجيم': profile.phone,
      ...values,
    };

    allValues.forEach((key, val) {
      result = result.replaceAll('{$key}', val);
    });

    return result;
  }

  Future<bool> enqueueAndSendMessage({
    required String recipientName,
    required String recipientPhone,
    required String messageType,
    required String messageText,
  }) async {
    final s = settingsNotifier.value;
    if (s == null || !s.isEnabled) return false;

    // احترام حالة الترخيص: لا إرسال فعلي إذا كانت الميزة مقفلة
    if (!isCrmUnlocked) {
      debugPrint('[CRM] Message skipped - CRM feature is locked.');
      return false;
    }

    final cleanPhone = recipientPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanPhone.isEmpty) return false;

    final nowIso = DateTime.now().toIso8601String();

    // 1. محاولة الإرسال عبر القناة المُعدّة (Meta Cloud API أو فتح محادثة)
    String sendMethod = 'wa_me';
    WhatsAppSendResult result;
    try {
      if (s.waProvider == 'meta_cloud' && isMetaCloudConfigured) {
        sendMethod = 'meta_cloud';
        result = await sl<WhatsAppCloudApiService>().sendTextMessage(
          phoneNumberId: s.waMetaPhoneNumberId.trim(),
          accessToken: s.waMetaAccessToken.trim(),
          to: cleanPhone,
          body: messageText,
          apiVersion: s.waMetaApiVersion.trim().isEmpty ? 'v21.0' : s.waMetaApiVersion.trim(),
        );
      } else {
        final opened = await sendDirectWhatsApp(phone: cleanPhone, message: messageText);
        result = WhatsAppSendResult(
          ok: opened,
          errorMessage: opened ? null : 'تعذر فتح محادثة واتساب على هذا الجهاز',
        );
      }
    } catch (e) {
      result = WhatsAppSendResult.failure(errorMessage: e.toString());
    }

    final sent = result.ok;
    final errorMessage = result.errorMessage;

    // 2. تسجيل النتيجة الحقيقية في سجل الرسائل
    await _db.insert('crm_message_logs', {
      'recipientName': recipientName,
      'recipientPhone': recipientPhone,
      'messageType': messageType,
      'messageText': messageText,
      'status': sent ? 'sent' : 'failed',
      'sentAt': nowIso,
      if (!sent && errorMessage != null) 'errorMessage': errorMessage,
      // اسم القناة: meta_cloud (إرسال حقيقي) / wa_me (فتح محادثة)
      'sendMethod': sendMethod,
      if (result.messageId != null) 'providerMessageId': result.messageId,
    });

    return sent;
  }

  // --- Smart Bot Triggers ---

  Future<void> triggerWelcome(Member member) async {
    final s = settingsNotifier.value;
    if (s == null || !s.autoWelcomeEnabled || member.phone == null) return;

    final text = formatTemplate(s.welcomeMessageTemplate, {
      'اسم_العضو': member.name,
      'كود_العضو': member.code ?? member.id?.toString() ?? '---',
    });

    await enqueueAndSendMessage(
      recipientName: member.name,
      recipientPhone: member.phone!,
      messageType: 'welcome',
      messageText: text,
    );
  }

  Future<void> triggerRenewal(Member member, String endDate, int daysRemaining) async {
    final s = settingsNotifier.value;
    if (s == null || !s.autoRenewalReminderEnabled || member.phone == null) return;

    final text = formatTemplate(s.renewalMessageTemplate, {
      'اسم_العضو': member.name,
      'تاريخ_الانتهاء': endDate,
      'الأيام_المتبقية': daysRemaining.toString(),
    });

    await enqueueAndSendMessage(
      recipientName: member.name,
      recipientPhone: member.phone!,
      messageType: 'renewal',
      messageText: text,
    );
  }

  Future<void> triggerReceipt({
    required String memberName,
    String? memberPhone,
    int? memberId,
    required double amount,
    required String transactionType,
  }) async {
    final s = settingsNotifier.value;
    if (s == null || !s.autoReceiptEnabled) return;

    var targetPhone = memberPhone ?? '';
    if (targetPhone.isEmpty) {
      targetPhone = await _lookupMemberPhone(memberId: memberId, memberName: memberName) ?? '';
    }
    if (targetPhone.isEmpty) return;

    final text = formatTemplate(s.receiptMessageTemplate, {
      'اسم_العضو': memberName,
      'المبلغ': amount.toStringAsFixed(1),
      'نوع_المعاملة': transactionType,
    });

    await enqueueAndSendMessage(
      recipientName: memberName,
      recipientPhone: targetPhone,
      messageType: 'receipt',
      messageText: text,
    );
  }

  Future<void> triggerInBody({
    required String memberName,
    required String memberPhone,
    required double weight,
    required double bmi,
    required double bmr,
  }) async {
    final s = settingsNotifier.value;
    if (s == null || !s.autoInBodyEnabled) return;

    final text = formatTemplate(s.inBodyMessageTemplate, {
      'اسم_العضو': memberName,
      'الوزن': weight.toStringAsFixed(1),
      'مؤشر_BMI': bmi.toStringAsFixed(1),
      'معدل_الحرق': bmr.toStringAsFixed(0),
    });

    await enqueueAndSendMessage(
      recipientName: memberName,
      recipientPhone: memberPhone,
      messageType: 'inbody',
      messageText: text,
    );
  }

  Future<void> triggerWinBack(Member member, int daysAbsent) async {
    final s = settingsNotifier.value;
    if (s == null || !s.autoWinBackEnabled || member.phone == null) return;

    final text = formatTemplate(s.winBackMessageTemplate, {
      'اسم_العضو': member.name,
      'أيام_الغياب': daysAbsent.toString(),
    });

    await enqueueAndSendMessage(
      recipientName: member.name,
      recipientPhone: member.phone!,
      messageType: 'winback',
      messageText: text,
    );
  }

  Future<void> triggerOwnerDailyReport({
    required double totalRevenue,
    required double totalExpenses,
    required double netBalance,
    required int newMembersToday,
    required int totalAttendanceToday,
  }) async {
    final s = settingsNotifier.value;
    if (s == null || !s.ownerDailyReportEnabled || s.ownerPhoneNumber.isEmpty) return;

    final profile = sl<GymProfileService>().profile;
    final text = '''
💼 *تقرير الإدارة اليومي وخلاصة الخزينة*
الجيم: ${profile.gymName}
التاريخ: ${DateTime.now().toLocal().toString().split(' ').first}
----------------------------------------
• إجمالي الإيرادات اليومية: +${totalRevenue.toStringAsFixed(1)} ${profile.currency}
• إجمالي المصروفات: -${totalExpenses.toStringAsFixed(1)} ${profile.currency}
• صافي حركة الخزينة: ${netBalance.toStringAsFixed(1)} ${profile.currency}
----------------------------------------
• المشتركين الجدد اليوم: $newMembersToday عضو
• إجمالي الحضور المسجل: $totalAttendanceToday لاعب
----------------------------------------
تم الإصدار تلقائياً عبر نظام MG-Raqeem CRM 🤖
''';

    await enqueueAndSendMessage(
      recipientName: 'إدارة الجيم',
      recipientPhone: s.ownerPhoneNumber,
      messageType: 'owner_report',
      messageText: text,
    );
  }

  /// هل الإرسال المجمّع ممكن الآن (يدوياً عبر زر «أرسل الآن»)؟
  ///
  /// يتطلب: CRM مفعل + مرخّص + ربط **Meta Cloud API** مكتمل.
  /// في وضع 'wa_me' لا يمكن فتح N نافذة واتساب تلقائياً — المستخدم
  /// يضغط «إرسال» بجانب كل عضو يدوياً.
  bool get isBatchSendReady {
    final s = settingsNotifier.value;
    if (s == null) return false;
    if (!s.isEnabled || !isCrmUnlocked) return false;
    return s.waProvider == 'meta_cloud' && isMetaCloudConfigured;
  }

  /// هل الإرسال التلقائي (مؤقت دوري) جاهز للعمل دون تدخل المشغل؟
  ///
  /// - يتطلب تفعيل waAutoSendEnabled صراحةً (لا إرسال تلقائي بدون موافقة المستخدم).
  /// - 'wa_me' (فتح المحادثة) **لا** يفتح N نافذة تلقائياً — الإرسال التلقائي
  ///   يعمل فقط عبر 'meta_cloud' (Meta Cloud API) بمجرد اكتمال الإعداد.
  bool get isAutoSendReady => isBatchSendReady && (settingsNotifier.value?.waAutoSendEnabled ?? false);

  /// تشغيل الإرسال التلقائي للتذكيرات الدورية (يُستدعى كل 15 دقيقة).
  /// يعيد عدد الرسائل المُرسَلة فعلياً، مع احترام الحد اليومي.
  Future<int> runAutoSendScan() async {
    if (!isAutoSendReady) {
      return 0;
    }

    final s = settingsNotifier.value!;
    final todayStr = DateTime.now().toIso8601String().substring(0, 10);

    // عدد ما أُرسل تلقائياً اليوم (من كل الأنواع)
    int sentToday = 0;
    try {
      final rows = await _db.rawQuery(
        "SELECT COUNT(*) as cnt FROM crm_message_logs WHERE sentAt LIKE ? AND status = 'sent'",
        ['$todayStr%'],
      );
      sentToday = Sqflite.firstIntValue(rows) ?? 0;
    } catch (_) {
      sentToday = 0;
    }

    final remaining = s.waAutoSendDailyLimit - sentToday;
    if (remaining <= 0) {
      debugPrint('[CRM AutoSend] Daily limit reached ($sentToday/${s.waAutoSendDailyLimit}).');
      return 0;
    }

    return await runDailyAutomationScan(maxSend: remaining);
  }

  /// تشغيل المؤقّت الدوري للإرسال التلقائي (يُستدعى من حقن الاعتماديات عند الإقلاع).
  ///
  /// - الفحص الأول بعد 45 ثانية من الإقلاع (يعطي التطبيق وقتاً ليفتح قاعدة البيانات).
  /// - ثم كل [interval] (الافتراضي 15 دقيقة).
  /// - كل استدعاء يعيد قراءة الإعدادات الحية، وإن كان الإرسال التلقائي
  ///   غير مُعد/مفعّل يرجع 0 بصمت — آمن للاستدعاء دائماً.
  void startAutoSendTimer({Duration interval = const Duration(minutes: 15)}) {
    _autoSendInitialTimer?.cancel();
    _autoSendTimer?.cancel();
    _autoSendInitialTimer =
        Timer(const Duration(seconds: 45), () => unawaited(_runAutoSendSafely()));
    _autoSendTimer = Timer.periodic(
      interval,
      (_) => unawaited(_runAutoSendSafely()),
    );
  }

  /// إيقاف المؤقّت (يُستخدم في الاختبارات وعند إغلاق التطبيق).
  void stopAutoSendTimer() {
    _autoSendInitialTimer?.cancel();
    _autoSendTimer?.cancel();
    _autoSendInitialTimer = null;
    _autoSendTimer = null;
  }

  Future<void> _runAutoSendSafely() async {
    try {
      final sent = await runAutoSendScan();
      if (sent > 0) {
        debugPrint('[CRM AutoSend] تم إرسال $sent رسالة تذكير تلقائياً.');
      }
    } catch (e) {
      debugPrint('[CRM AutoSend] فشلت حلقة الإرسال: $e');
    }
  }

  /// فحص ودفع التذكيرات المعلّقة:
  Future<int> runDailyAutomationScan({int? maxSend}) async {
    final s = settingsNotifier.value;
    if (s == null || !s.isEnabled) return 0;

    // الإرسال المجمّع يتطلب ربط Meta Cloud API مكتملاً —
    // في وضع 'wa_me' كل رسالة تُفتح يدوياً من زر «إرسال» بجانب العضو (لا نوافذ دفعة واحدة)
    if (!isBatchSendReady) {
      debugPrint('[CRM Scan] Skipped - batch send requires Meta Cloud API to be configured.');
      return 0;
    }

    int sentCount = 0;
    final now = DateTime.now();
    final todayStr = now.toIso8601String().substring(0, 10);
    final limit = maxSend ?? s.waAutoSendDailyLimit;

    // 1. Scan Expiring Members (Renewal Bot)
    if (s.autoRenewalReminderEnabled) {
      final days = s.renewalDaysBefore;
      final limitDateStr = now.add(Duration(days: days)).toIso8601String().substring(0, 10);

      final expiringMembers = await _db.rawQuery('''
        SELECT id, name, phone, code, endDate, subscriptionType
        FROM members
        WHERE status = 'نشط' AND endDate >= ? AND endDate <= ? AND phone IS NOT NULL AND phone != ''
      ''', [todayStr, limitDateStr]);

      for (final m in expiringMembers) {
        if (sentCount >= limit) break;
        final name = m['name'] as String;
        final phone = m['phone'] as String;
        final endDate = m['endDate'] as String;
        final endDt = DateTime.tryParse(endDate) ?? now;
        final daysLeft = endDt.difference(now).inDays;

        // Check if reminder was already sent today
        final alreadySent = await _db.rawQuery('''
          SELECT COUNT(*) as count FROM crm_message_logs
          WHERE recipientPhone = ? AND messageType = 'renewal' AND sentAt LIKE ?
        ''', [phone, '$todayStr%']);
        final c = Sqflite.firstIntValue(alreadySent) ?? 0;

        if (c == 0) {
          final text = formatTemplate(s.renewalMessageTemplate, {
            'اسم_العضو': name,
            'تاريخ_الانتهاء': endDate,
            'الأيام_المتبقية': daysLeft.toString(),
          });
          final ok = await enqueueAndSendMessage(
            recipientName: name,
            recipientPhone: phone,
            messageType: 'renewal',
            messageText: text,
          );
          if (ok) sentCount++;
          await Future.delayed(Duration(seconds: s.antiBanDelaySeconds));
        }
      }
    }

    // 2. Scan Absent Members (Win-Back Bot)
    if (s.autoWinBackEnabled) {
      final absentDays = s.winBackDays;
      final cutoffDate = now.subtract(Duration(days: absentDays)).toIso8601String().substring(0, 10);

      final inactiveMembers = await _db.rawQuery('''
        SELECT m.id, m.name, m.phone, MAX(a.date) as lastDate
        FROM members m
        LEFT JOIN attendance a ON m.id = a.memberId
        WHERE m.status = 'نشط' AND m.phone IS NOT NULL AND m.phone != ''
        GROUP BY m.id
        HAVING lastDate IS NULL OR lastDate <= ?
        LIMIT 20
      ''', [cutoffDate]);

      for (final m in inactiveMembers) {
        if (sentCount >= limit) break;
        final name = m['name'] as String;
        final phone = m['phone'] as String;

        // Check if winback was sent in last 7 days
        final alreadySent = await _db.rawQuery('''
          SELECT COUNT(*) as count FROM crm_message_logs
          WHERE recipientPhone = ? AND messageType = 'winback' AND sentAt >= ?
        ''', [phone, cutoffDate]);
        final c = Sqflite.firstIntValue(alreadySent) ?? 0;

        if (c == 0) {
          final text = formatTemplate(s.winBackMessageTemplate, {
            'اسم_العضو': name,
            'أيام_الغياب': absentDays.toString(),
          });
          final ok = await enqueueAndSendMessage(
            recipientName: name,
            recipientPhone: phone,
            messageType: 'winback',
            messageText: text,
          );
          if (ok) sentCount++;
          await Future.delayed(Duration(seconds: s.antiBanDelaySeconds));
        }
      }
    }

    // 3. Scan Expired Members (المنتهي) — إرسال رسالة «انتهى اشتراكك»
    // نستهدف من انتهى خلال آخر 30 يومًا + من بلا تاريخ (تجنباً لإزعاج حسابات قديمة)،
    // ولا نكرر الرسالة لأي عضو وصلته رسالة 'expired' بعد تاريخ انتهائه.
    if (s.autoExpiredEnabled) {
      final since30Str = now.subtract(const Duration(days: 30)).toIso8601String().substring(0, 10);

      final expiredMembers = await _db.rawQuery('''
        SELECT id, name, phone, code, endDate, subscriptionType
        FROM members
        WHERE status = 'منتهي' AND phone IS NOT NULL AND phone != ''
          AND (endDate IS NULL OR (endDate >= ? AND endDate <= ?))
      ''', [since30Str, todayStr]);

      for (final m in expiredMembers) {
        if (sentCount >= limit) break;
        final name = m['name'] as String;
        final phone = m['phone'] as String;
        final endDate = m['endDate'] as String? ?? since30Str;

        // لا نكرر: أي رسالة 'expired' أُرسلت بعد تاريخ انتهاء هذا الاشتراك تُلغي إعادة الإرسال
        final alreadySent = await _db.rawQuery('''
          SELECT COUNT(*) as count FROM crm_message_logs
          WHERE recipientPhone = ? AND messageType = 'expired' AND sentAt >= ?
        ''', [phone, endDate]);
        final c = Sqflite.firstIntValue(alreadySent) ?? 0;

        if (c == 0) {
          final expiredTemplate = (s.expiredMessageTemplate.isNotEmpty)
              ? s.expiredMessageTemplate
              : s.renewalMessageTemplate;
          final text = formatTemplate(expiredTemplate, {
            'اسم_العضو': name,
            'تاريخ_الانتهاء': endDate,
            'الأيام_المتبقية': '0',
          });

          final ok = await enqueueAndSendMessage(
            recipientName: name,
            recipientPhone: phone,
            messageType: 'expired',
            messageText: text,
          );
          if (ok) sentCount++;
          await Future.delayed(Duration(seconds: s.antiBanDelaySeconds));
        }
      }
    }

    return sentCount;
  }

  /// يعيد قائمة التذكيرات المؤهلة الآن **دون أي إرسال أو كتابة في القاعدة** —
  /// للتجهيز اليدوي في وضع wa.me المجاني (يفتح الموظف المحادثة ويضغط «إرسال»).
  Future<List<ManualReminderItem>> previewPendingReminders() async {
    final s = settingsNotifier.value;
    if (s == null || !s.isEnabled) return [];

    final items = <ManualReminderItem>[];
    final now = DateTime.now();
    final todayStr = now.toIso8601String().substring(0, 10);

    // 1. قرب انتهاء الاشتراك
    if (s.autoRenewalReminderEnabled) {
      final limitDateStr = now.add(Duration(days: s.renewalDaysBefore)).toIso8601String().substring(0, 10);
      final expiringMembers = await _db.rawQuery('''
        SELECT id, name, phone, code, endDate, subscriptionType
        FROM members
        WHERE status = 'نشط' AND endDate >= ? AND endDate <= ? AND phone IS NOT NULL AND phone != ''
      ''', [todayStr, limitDateStr]);

      for (final m in expiringMembers) {
        final name = m['name'] as String;
        final phone = m['phone'] as String;
        final endDate = m['endDate'] as String;
        final endDt = DateTime.tryParse(endDate) ?? now;
        final daysLeft = endDt.difference(now).inDays;

        final alreadySent = await _db.rawQuery('''
          SELECT COUNT(*) as count FROM crm_message_logs
          WHERE recipientPhone = ? AND messageType = 'renewal' AND sentAt LIKE ?
        ''', [phone, '$todayStr%']);
        if ((Sqflite.firstIntValue(alreadySent) ?? 0) > 0) continue;

        items.add(ManualReminderItem(
          recipientName: name,
          recipientPhone: phone,
          messageType: 'renewal',
          messageText: formatTemplate(s.renewalMessageTemplate, {
            'اسم_العضو': name,
            'تاريخ_الانتهاء': endDate,
            'الأيام_المتبقية': daysLeft.toString(),
          }),
          detail: 'ينتهي $endDate (باقي $daysLeft يوم)',
        ));
      }
    }

    // 2. الغائبون (Win-Back)
    if (s.autoWinBackEnabled) {
      final absentDays = s.winBackDays;
      final cutoffDate = now.subtract(Duration(days: absentDays)).toIso8601String().substring(0, 10);
      final inactiveMembers = await _db.rawQuery('''
        SELECT m.id, m.name, m.phone, MAX(a.date) as lastDate
        FROM members m
        LEFT JOIN attendance a ON m.id = a.memberId
        WHERE m.status = 'نشط' AND m.phone IS NOT NULL AND m.phone != ''
        GROUP BY m.id
        HAVING lastDate IS NULL OR lastDate <= ?
        LIMIT 20
      ''', [cutoffDate]);

      for (final m in inactiveMembers) {
        final name = m['name'] as String;
        final phone = m['phone'] as String;

        final alreadySent = await _db.rawQuery('''
          SELECT COUNT(*) as count FROM crm_message_logs
          WHERE recipientPhone = ? AND messageType = 'winback' AND sentAt >= ?
        ''', [phone, cutoffDate]);
        if ((Sqflite.firstIntValue(alreadySent) ?? 0) > 0) continue;

        items.add(ManualReminderItem(
          recipientName: name,
          recipientPhone: phone,
          messageType: 'winback',
          messageText: formatTemplate(s.winBackMessageTemplate, {
            'اسم_العضو': name,
            'أيام_الغياب': absentDays.toString(),
          }),
          detail: 'غياب $absentDays+ أيام',
        ));
      }
    }

    // 3. انتهى الاشتراك
    if (s.autoExpiredEnabled) {
      final since30Str = now.subtract(const Duration(days: 30)).toIso8601String().substring(0, 10);
      final expiredMembers = await _db.rawQuery('''
        SELECT id, name, phone, code, endDate, subscriptionType
        FROM members
        WHERE status = 'منتهي' AND phone IS NOT NULL AND phone != ''
          AND (endDate IS NULL OR (endDate >= ? AND endDate <= ?))
      ''', [since30Str, todayStr]);

      for (final m in expiredMembers) {
        final name = m['name'] as String;
        final phone = m['phone'] as String;
        final endDate = m['endDate'] as String? ?? since30Str;

        final alreadySent = await _db.rawQuery('''
          SELECT COUNT(*) as count FROM crm_message_logs
          WHERE recipientPhone = ? AND messageType = 'expired' AND sentAt >= ?
        ''', [phone, endDate]);
        if ((Sqflite.firstIntValue(alreadySent) ?? 0) > 0) continue;

        final expiredTemplate = s.expiredMessageTemplate.isNotEmpty ? s.expiredMessageTemplate : s.renewalMessageTemplate;
        items.add(ManualReminderItem(
          recipientName: name,
          recipientPhone: phone,
          messageType: 'expired',
          messageText: formatTemplate(expiredTemplate, {
            'اسم_العضو': name,
            'تاريخ_الانتهاء': endDate,
            'الأيام_المتبقية': '0',
          }),
          detail: 'انتهى $endDate',
        ));
      }
    }

    return items;
  }

  /// الاستعلام المشترك بين عدّ المستهدفين وتنفيذ الحملة (نفس الشروط تماماً).
  ({String query, List<dynamic> args}) _campaignAudienceQuery(String audience) {
    final now = DateTime.now();
    final todayStr = now.toIso8601String().substring(0, 10);

    switch (audience) {
      case 'النشطين':
        return (query: "SELECT name, phone FROM members WHERE status = 'نشط' AND phone IS NOT NULL AND phone != ''", args: <dynamic>[]);
      case 'المنتهين':
        return (query: "SELECT name, phone FROM members WHERE (status = 'منتهي' OR endDate < ?) AND phone IS NOT NULL AND phone != ''", args: <dynamic>[todayStr]);
      case 'الغائبين أكثر من أسبوع':
        final cutoff = now.subtract(const Duration(days: 7)).toIso8601String().substring(0, 10);
        return (
          query: '''
        SELECT m.name, m.phone, MAX(a.date) as lastDate
        FROM members m
        LEFT JOIN attendance a ON m.id = a.memberId
        WHERE m.status = 'نشط' AND m.phone IS NOT NULL AND m.phone != ''
        GROUP BY m.id
        HAVING lastDate IS NULL OR lastDate <= ?
      ''',
          args: <dynamic>[cutoff],
        );
      default: // الكل
        return (query: "SELECT name, phone FROM members WHERE phone IS NOT NULL AND phone != ''", args: <dynamic>[]);
    }
  }

  /// عدد المستهدفين بالحملة (لعرضه في حوار التأكيد قبل الإطلاق).
  Future<int> countCampaignAudience(String audience) async {
    final q = _campaignAudienceQuery(audience);
    final res = await _db.rawQuery('SELECT COUNT(*) as c FROM (${q.query}) t', q.args);
    return Sqflite.firstIntValue(res) ?? 0;
  }

  Future<int> sendBroadcastCampaign({
    required String audience,
    required String template,
  }) async {
    if (!isBatchSendReady) {
      debugPrint('[CRM Campaign] Blocked - broadcast requires Meta Cloud API to be configured.');
      return 0;
    }

    final q = _campaignAudienceQuery(audience);
    final members = await _db.rawQuery(q.query, q.args);
    int sent = 0;

    for (final m in members) {
      final name = m['name'] as String? ?? 'مشترك';
      final phone = m['phone'] as String? ?? '';
      if (phone.isEmpty) continue;

      final text = formatTemplate(template, {
        'اسم_العضو': name,
      });

      await enqueueAndSendMessage(
        recipientName: name,
        recipientPhone: phone,
        messageType: 'broadcast',
        messageText: text,
      );
      sent++;
      final delay = settingsNotifier.value?.antiBanDelaySeconds ?? 3;
      await Future.delayed(Duration(seconds: delay));
    }

    return sent;
  }

  Future<List<CrmMessageLog>> getMessageLogs({int limit = 100}) async {
    try {
      final rows = await _db.query(
        'crm_message_logs',
        orderBy: 'id DESC',
        limit: limit,
      );
      return rows.map((r) => CrmMessageLog.fromMap(r)).toList();
    } catch (e) {
      debugPrint('Error getting CRM logs: $e');
      return [];
    }
  }

  Future<void> clearLogs() async {
    await _db.delete('crm_message_logs');
  }

  Future<Map<String, dynamic>> getStats() async {
    try {
      final totalRes = await _db.rawQuery('SELECT COUNT(*) as count FROM crm_message_logs');
      final total = Sqflite.firstIntValue(totalRes) ?? 0;

      final todayStr = DateTime.now().toIso8601String().substring(0, 10);
      final todayRes = await _db.rawQuery(
        'SELECT COUNT(*) as count FROM crm_message_logs WHERE sentAt LIKE ?',
        ['$todayStr%'],
      );
      final today = Sqflite.firstIntValue(todayRes) ?? 0;

      return {
        'total': total,
        'today': today,
      };
    } catch (e) {
      return {'total': 0, 'today': 0};
    }
  }
}
