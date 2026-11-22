class CrmMessageLog {
  final int? id;
  final String recipientName;
  final String recipientPhone;
  final String messageType; // 'welcome', 'renewal', 'receipt', 'inbody', 'winback', 'owner_report', 'broadcast'
  final String messageText;
  final String status; // 'sent', 'pending', 'failed'
  final String sentAt;
  final String? errorMessage;
  /// قناة الإرسال الفعلية: 'meta_cloud' (إرسال حقيقي عبر Meta) أو 'wa_me' (فتح محادثة).
  final String? sendMethod;
  /// المعرّف الذي أرجعته Meta لرسائل Cloud API (إن وُجد).
  final String? providerMessageId;

  CrmMessageLog({
    this.id,
    required this.recipientName,
    required this.recipientPhone,
    required this.messageType,
    required this.messageText,
    this.status = 'sent',
    required this.sentAt,
    this.errorMessage,
    this.sendMethod,
    this.providerMessageId,
  });

  bool get isSent => status == 'sent';
  bool get isFailed => status == 'failed';
  bool get isPending => status == 'pending';

  String get typeArabic {
    switch (messageType) {
      case 'welcome': return 'ترحيب بعضو جديد';
      case 'renewal': return 'تنبيه تجديد اشتراك';
      case 'receipt': return 'إيصال دفع رسمي';
      case 'inbody': return 'تقرير InBody';
      case 'winback': return 'استعادة غائب (Win-Back)';
      case 'owner_report': return 'تقرير المالك المسائي';
      case 'broadcast': return 'حملة تسويقية جماعية';
      case 'expired': return 'انتهاء الاشتراك';
      case 'manual': return 'إرسال يدوي';
      default: return 'رسالة مؤتمتة';
    }
  }

  /// تسمية عربية للقناة الفعلية المسجّلة مع كل رسالة.
  String get methodArabic {
    switch (sendMethod) {
      case 'meta_cloud': return 'إرسال حقيقي (Meta)';
      case 'wa_me': return 'فتح محادثة (wa.me)';
      default: return 'غير محدد';
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'recipientName': recipientName,
      'recipientPhone': recipientPhone,
      'messageType': messageType,
      'messageText': messageText,
      'status': status,
      'sentAt': sentAt,
      'errorMessage': errorMessage,
      if (sendMethod != null) 'sendMethod': sendMethod,
      if (providerMessageId != null) 'providerMessageId': providerMessageId,
    };
  }

  factory CrmMessageLog.fromMap(Map<String, dynamic> map) {
    return CrmMessageLog(
      id: map['id'] as int?,
      recipientName: map['recipientName'] as String? ?? 'مشترك',
      recipientPhone: map['recipientPhone'] as String? ?? '',
      messageType: map['messageType'] as String? ?? 'general',
      messageText: map['messageText'] as String? ?? '',
      status: map['status'] as String? ?? 'sent',
      sentAt: map['sentAt'] as String? ?? '',
      errorMessage: map['errorMessage'] as String?,
      sendMethod: map['sendMethod'] as String?,
      providerMessageId: map['providerMessageId'] as String?,
    );
  }
}
