class CrmSettings {
  final int id;
  final bool isEnabled;
  final bool whatsappConnected;
  final String connectedPhoneNumber;
  final bool autoWelcomeEnabled;
  final String welcomeMessageTemplate;
  final bool autoRenewalReminderEnabled;
  /// تفعيل رسالة «انتهى اشتراكك» الحقيقية بعد الانتهاء.
  final bool autoExpiredEnabled;
  final int renewalDaysBefore;
  final String renewalMessageTemplate;
  /// رسالة تُرسل عند انتهاء الاشتراك فعلياً.
  final String expiredMessageTemplate;
  final bool autoReceiptEnabled;
  final String receiptMessageTemplate;
  final bool autoInBodyEnabled;
  final String inBodyMessageTemplate;
  final bool autoWinBackEnabled;
  final int winBackDays;
  final String winBackMessageTemplate;
  final bool ownerDailyReportEnabled;
  final String ownerPhoneNumber;
  final int antiBanDelaySeconds;
  final bool isTrialActive;
  final String? trialStartedAt;
  final String crmLicenseKey;

  // ---- واتساب كلاود API (إرسال حقيقي عبر Meta) ----
  /// 'wa_me' (فتح محادثة — بدون إعداد) أو 'meta_cloud' (Meta Cloud API).
  final String waProvider;
  final String waMetaPhoneNumberId;
  final String waMetaAccessToken;
  final String waMetaApiVersion;
  /// تفعيل الإرسال التلقائي للتذكيرات (اختياري — يتطلب موافقة العميل).
  final bool waAutoSendEnabled;
  /// الحد اليومي للرسائل التلقائية (حماية من الحظر).
  final int waAutoSendDailyLimit;

  CrmSettings({
    this.id = 1,
    this.isEnabled = true,
    this.whatsappConnected = false,
    this.connectedPhoneNumber = '',
    this.autoWelcomeEnabled = true,
    required this.welcomeMessageTemplate,
    this.autoRenewalReminderEnabled = true,
    this.autoExpiredEnabled = true,
    this.renewalDaysBefore = 3,
    required this.renewalMessageTemplate,
    this.expiredMessageTemplate = 'مرحباً كابتن {اسم_العضو} 🌹\nنود تنبيهك بأن اشتراكك في {اسم_الجيم} انتهى بتاريخ {تاريخ_الانتهاء}.\nمنتظرينك لتجديد الاشتراك ومواصلة رحلتك معنا! 💪\nللتواصل: {هاتف_الجيم}',
    this.autoReceiptEnabled = true,
    required this.receiptMessageTemplate,
    this.autoInBodyEnabled = true,
    required this.inBodyMessageTemplate,
    this.autoWinBackEnabled = true,
    this.winBackDays = 7,
    required this.winBackMessageTemplate,
    this.ownerDailyReportEnabled = true,
    this.ownerPhoneNumber = '',
    this.antiBanDelaySeconds = 4,
    this.isTrialActive = true,
    this.trialStartedAt,
    this.crmLicenseKey = '',
    this.waProvider = 'wa_me',
    this.waMetaPhoneNumberId = '',
    this.waMetaAccessToken = '',
    this.waMetaApiVersion = 'v21.0',
    this.waAutoSendEnabled = false,
    this.waAutoSendDailyLimit = 100,
  });

  /// CRM مش عنده مفتاح مستقل — التفعيل بـ PRO فقط عبر LicensingService.
  bool get isCrmUnlocked => false;

  Map<String, dynamic> toMap() {
    return {
      'waProvider': waProvider,
      'waMetaPhoneNumberId': waMetaPhoneNumberId,
      'waMetaAccessToken': waMetaAccessToken,
      'waMetaApiVersion': waMetaApiVersion,
      'waAutoSendEnabled': waAutoSendEnabled ? 1 : 0,
      'waAutoSendDailyLimit': waAutoSendDailyLimit,
      'id': id,
      'isEnabled': isEnabled ? 1 : 0,
      'whatsappConnected': whatsappConnected ? 1 : 0,
      'connectedPhoneNumber': connectedPhoneNumber,
      'autoWelcomeEnabled': autoWelcomeEnabled ? 1 : 0,
      'welcomeMessageTemplate': welcomeMessageTemplate,
      'autoRenewalReminderEnabled': autoRenewalReminderEnabled ? 1 : 0,
      'autoExpiredEnabled': autoExpiredEnabled ? 1 : 0,
      'renewalDaysBefore': renewalDaysBefore,
      'renewalMessageTemplate': renewalMessageTemplate,
      'expiredMessageTemplate': expiredMessageTemplate,
      'autoReceiptEnabled': autoReceiptEnabled ? 1 : 0,
      'receiptMessageTemplate': receiptMessageTemplate,
      'autoInBodyEnabled': autoInBodyEnabled ? 1 : 0,
      'inBodyMessageTemplate': inBodyMessageTemplate,
      'autoWinBackEnabled': autoWinBackEnabled ? 1 : 0,
      'winBackDays': winBackDays,
      'winBackMessageTemplate': winBackMessageTemplate,
      'ownerDailyReportEnabled': ownerDailyReportEnabled ? 1 : 0,
      'ownerPhoneNumber': ownerPhoneNumber,
      'antiBanDelaySeconds': antiBanDelaySeconds,
      'isTrialActive': isTrialActive ? 1 : 0,
      'trialStartedAt': trialStartedAt,
      'crmLicenseKey': crmLicenseKey,
    };
  }

  factory CrmSettings.fromMap(Map<String, dynamic> map) {
    return CrmSettings(
      id: map['id'] as int? ?? 1,
      isEnabled: (map['isEnabled'] as int? ?? 1) == 1,
      whatsappConnected: (map['whatsappConnected'] as int? ?? 0) == 1,
      connectedPhoneNumber: map['connectedPhoneNumber'] as String? ?? '',
      autoWelcomeEnabled: (map['autoWelcomeEnabled'] as int? ?? 1) == 1,
      welcomeMessageTemplate: map['welcomeMessageTemplate'] as String? ?? '',
      autoRenewalReminderEnabled: (map['autoRenewalReminderEnabled'] as int? ?? 1) == 1,
      autoExpiredEnabled: (map['autoExpiredEnabled'] as int? ?? 1) == 1,
      renewalDaysBefore: map['renewalDaysBefore'] as int? ?? 3,
      renewalMessageTemplate: map['renewalMessageTemplate'] as String? ?? '',
      expiredMessageTemplate: map['expiredMessageTemplate'] as String? ?? 'مرحباً كابتن {اسم_العضو} 🌹\nنود تنبيهك بأن اشتراكك في {اسم_الجيم} انتهى بتاريخ {تاريخ_الانتهاء}.\nمنتظرينك لتجديد الاشتراك ومواصلة رحلتك معنا! 💪\nللتواصل: {هاتف_الجيم}',
      autoReceiptEnabled: (map['autoReceiptEnabled'] as int? ?? 1) == 1,
      receiptMessageTemplate: map['receiptMessageTemplate'] as String? ?? '',
      autoInBodyEnabled: (map['autoInBodyEnabled'] as int? ?? 1) == 1,
      inBodyMessageTemplate: map['inBodyMessageTemplate'] as String? ?? '',
      autoWinBackEnabled: (map['autoWinBackEnabled'] as int? ?? 1) == 1,
      winBackDays: map['winBackDays'] as int? ?? 7,
      winBackMessageTemplate: map['winBackMessageTemplate'] as String? ?? '',
      ownerDailyReportEnabled: (map['ownerDailyReportEnabled'] as int? ?? 1) == 1,
      ownerPhoneNumber: map['ownerPhoneNumber'] as String? ?? '',
      antiBanDelaySeconds: map['antiBanDelaySeconds'] as int? ?? 4,
      isTrialActive: (map['isTrialActive'] as int? ?? 1) == 1,
      trialStartedAt: map['trialStartedAt'] as String?,
      crmLicenseKey: map['crmLicenseKey'] as String? ?? '',
      waProvider: map['waProvider'] as String? ?? 'wa_me',
      waMetaPhoneNumberId: map['waMetaPhoneNumberId'] as String? ?? '',
      waMetaAccessToken: map['waMetaAccessToken'] as String? ?? '',
      waMetaApiVersion: map['waMetaApiVersion'] as String? ?? 'v21.0',
      waAutoSendEnabled: (map['waAutoSendEnabled'] as int? ?? 0) == 1,
      waAutoSendDailyLimit: map['waAutoSendDailyLimit'] as int? ?? 100,
    );
  }

  CrmSettings copyWith({
    bool? isEnabled,
    bool? whatsappConnected,
    String? connectedPhoneNumber,
    bool? autoWelcomeEnabled,
    String? welcomeMessageTemplate,
    bool? autoRenewalReminderEnabled,
    bool? autoExpiredEnabled,
    int? renewalDaysBefore,
    String? renewalMessageTemplate,
    String? expiredMessageTemplate,
    bool? autoReceiptEnabled,
    String? receiptMessageTemplate,
    bool? autoInBodyEnabled,
    String? inBodyMessageTemplate,
    bool? autoWinBackEnabled,
    int? winBackDays,
    String? winBackMessageTemplate,
    bool? ownerDailyReportEnabled,
    String? ownerPhoneNumber,
    int? antiBanDelaySeconds,
    bool? isTrialActive,
    String? trialStartedAt,
    String? crmLicenseKey,
    String? waProvider,
    String? waMetaPhoneNumberId,
    String? waMetaAccessToken,
    String? waMetaApiVersion,
    bool? waAutoSendEnabled,
    int? waAutoSendDailyLimit,
  }) {
    return CrmSettings(
      id: id,
      isEnabled: isEnabled ?? this.isEnabled,
      whatsappConnected: whatsappConnected ?? this.whatsappConnected,
      connectedPhoneNumber: connectedPhoneNumber ?? this.connectedPhoneNumber,
      autoWelcomeEnabled: autoWelcomeEnabled ?? this.autoWelcomeEnabled,
      welcomeMessageTemplate: welcomeMessageTemplate ?? this.welcomeMessageTemplate,
      autoRenewalReminderEnabled: autoRenewalReminderEnabled ?? this.autoRenewalReminderEnabled,
      autoExpiredEnabled: autoExpiredEnabled ?? this.autoExpiredEnabled,
      renewalDaysBefore: renewalDaysBefore ?? this.renewalDaysBefore,
      renewalMessageTemplate: renewalMessageTemplate ?? this.renewalMessageTemplate,
      expiredMessageTemplate: expiredMessageTemplate ?? this.expiredMessageTemplate,
      autoReceiptEnabled: autoReceiptEnabled ?? this.autoReceiptEnabled,
      receiptMessageTemplate: receiptMessageTemplate ?? this.receiptMessageTemplate,
      autoInBodyEnabled: autoInBodyEnabled ?? this.autoInBodyEnabled,
      inBodyMessageTemplate: inBodyMessageTemplate ?? this.inBodyMessageTemplate,
      autoWinBackEnabled: autoWinBackEnabled ?? this.autoWinBackEnabled,
      winBackDays: winBackDays ?? this.winBackDays,
      winBackMessageTemplate: winBackMessageTemplate ?? this.winBackMessageTemplate,
      ownerDailyReportEnabled: ownerDailyReportEnabled ?? this.ownerDailyReportEnabled,
      ownerPhoneNumber: ownerPhoneNumber ?? this.ownerPhoneNumber,
      antiBanDelaySeconds: antiBanDelaySeconds ?? this.antiBanDelaySeconds,
      isTrialActive: isTrialActive ?? this.isTrialActive,
      trialStartedAt: trialStartedAt ?? this.trialStartedAt,
      crmLicenseKey: crmLicenseKey ?? this.crmLicenseKey,
      waProvider: waProvider ?? this.waProvider,
      waMetaPhoneNumberId: waMetaPhoneNumberId ?? this.waMetaPhoneNumberId,
      waMetaAccessToken: waMetaAccessToken ?? this.waMetaAccessToken,
      waMetaApiVersion: waMetaApiVersion ?? this.waMetaApiVersion,
      waAutoSendEnabled: waAutoSendEnabled ?? this.waAutoSendEnabled,
      waAutoSendDailyLimit: waAutoSendDailyLimit ?? this.waAutoSendDailyLimit,
    );
  }
}
