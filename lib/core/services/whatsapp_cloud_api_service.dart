import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// نتيجة إرسال رسالة واتساب.
class WhatsAppSendResult {
  final bool ok;
  final String? messageId;
  final String? errorCode;
  final String? errorMessage;

  const WhatsAppSendResult({
    required this.ok,
    this.messageId,
    this.errorCode,
    this.errorMessage,
  });

  factory WhatsAppSendResult.success({String? messageId}) =>
      WhatsAppSendResult(ok: true, messageId: messageId);

  factory WhatsAppSendResult.failure({String? errorCode, String? errorMessage}) =>
      WhatsAppSendResult(ok: false, errorCode: errorCode, errorMessage: errorMessage);
}

/// خدمة الإرسال الحقيقي عبر **Meta WhatsApp Cloud API**.
///
/// المتطلبات (مرة واحدة فقط من Meta for Developers):
///   1. إنشاء تطبيق (App) من https://developers.facebook.com/
///   2. إضافة منتج WhatsApp وإنشاء رقم هاتف أعمال تجريبي/متحقق منه.
///   3. الحصول على: Phone Number ID + Permanent Access Token للتطبيق.
///
/// الملاحظات:
///   - الرسائل النصية تُرسل داخل نافذة 24 ساعة بعد تفاعل العميل معك،
///     أو داخل قوالب (templates) معتمدة خارجها. لهذا تستخدم التطبيقات
///     العملية قوالب معتمدة من Meta.
///   - كل عملية إرسال تُسجّل بتفاصيلها الحقيقية في crm_message_logs.
class WhatsAppCloudApiService {
  WhatsAppCloudApiService({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  /// تنظيف رقم الهاتف وتحويله لصيغة دولية (مصرية: 01xxxxxxxxx → 201xxxxxxxxx).
  static String normalizePhone(String raw) {
    var phone = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (phone.startsWith('00')) phone = phone.substring(2);
    if (phone.startsWith('01') && phone.length == 11) phone = '2$phone';
    if (phone.startsWith('1') && phone.length == 10) phone = '20$phone';
    return phone;
  }

  /// إرسال رسالة نصية حقيقية إلى رقم واتساب.
  Future<WhatsAppSendResult> sendTextMessage({
    required String phoneNumberId,
    required String accessToken,
    required String to,
    required String body,
    String apiVersion = 'v21.0',
  }) async {
    final cleanTo = normalizePhone(to);
    if (cleanTo.isEmpty) {
      return WhatsAppSendResult.failure(errorMessage: 'رقم الهاتف غير صالح');
    }
    if (phoneNumberId.trim().isEmpty || accessToken.trim().isEmpty) {
      return WhatsAppSendResult.failure(errorMessage: 'بيانات الربط (Phone Number ID / Access Token) غير مكتملة');
    }

    final url = 'https://graph.facebook.com/$apiVersion/${phoneNumberId.trim()}/messages';
    try {
      final response = await _dio.post(
        url,
        data: {
          'messaging_product': 'whatsapp',
          'recipient_type': 'individual',
          'to': cleanTo,
          'type': 'text',
          'text': {'preview_url': false, 'body': body},
        },
        options: Options(
          headers: {
            'Authorization': 'Bearer ${accessToken.trim()}',
            'Content-Type': 'application/json',
          },
          // لا نريد من التطبيق يرمي عند أخطاء HTTP — نقرأ الحمولة ونعالجها يدوياً
          validateStatus: (status) => status != null && status < 600,
          sendTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 30),
        ),
      );

      final data = response.data;
      if (response.statusCode == 200) {
        final messages = (data is Map<String, dynamic>) ? data['messages'] : null;
        String? id;
        if (messages is List && messages.isNotEmpty) {
          id = messages.first['id']?.toString();
        }
        return WhatsAppSendResult.success(messageId: id);
      }

      // معالجة أخطاء Meta الرسمية
      String? code;
      String? message;
      if (data is Map<String, dynamic> && data['error'] is Map<String, dynamic>) {
        final err = data['error'] as Map<String, dynamic>;
        code = '${err['code'] ?? ''}';
        message = (err['message'] ?? err['error_user_msg'] ?? data['error'].toString()).toString();
      } else {
        message = (data is Map<String, dynamic> ? data['error']?.toString() : data?.toString()) ?? 'HTTP ${response.statusCode}';
      }
      debugPrint('[WhatsAppCloudApi] Meta error $code: $message');
      return WhatsAppSendResult.failure(errorCode: code, errorMessage: message);
    } on DioException catch (e) {
      debugPrint('[WhatsAppCloudApi] network error: $e');
      return WhatsAppSendResult.failure(errorMessage: 'تعذر الاتصال بـ Meta (تحقق من الإنترنت والرمز): ${e.type.name}');
    } catch (e) {
      debugPrint('[WhatsAppCloudApi] unexpected error: $e');
      return WhatsAppSendResult.failure(errorMessage: 'خطأ غير متوقع: $e');
    }
  }

  /// فحص بسيط لصحة بيانات الربط (بدون إرسال رسالة).
  Future<WhatsAppSendResult> healthCheck({
    required String phoneNumberId,
    required String accessToken,
    String apiVersion = 'v21.0',
  }) async {
    final url = 'https://graph.facebook.com/$apiVersion/${phoneNumberId.trim()}';
    try {
      final response = await _dio.get(
        url,
        options: Options(
          headers: {'Authorization': 'Bearer ${accessToken.trim()}'},
          validateStatus: (status) => status != null && status < 600,
          sendTimeout: const Duration(seconds: 20),
          receiveTimeout: const Duration(seconds: 20),
        ),
      );
      if (response.statusCode == 200) {
        return WhatsAppSendResult.success();
      }
      final data = response.data;
      String? message;
      if (data is Map<String, dynamic> && data['error'] is Map<String, dynamic>) {
        message = (data['error']['message'] ?? data['error']['error_user_msg']).toString();
      }
      return WhatsAppSendResult.failure(errorMessage: message ?? 'HTTP ${response.statusCode}');
    } on DioException catch (e) {
      return WhatsAppSendResult.failure(errorMessage: 'تعذر الاتصال بـ Meta: ${e.type.name}');
    } catch (e) {
      return WhatsAppSendResult.failure(errorMessage: '$e');
    }
  }
}
