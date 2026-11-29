import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/services/crm_service.dart';
import 'package:gym/core/services/whatsapp_cloud_api_service.dart';
import 'package:gym/core/services/gym_profile_service.dart';
import 'package:gym/core/services/licensing_service.dart';
import 'package:gym/injection_container.dart';

/// اختبارات منطق واتساب/الأتمتة في CRM (بدون أي اتصال شبكي).
///
/// ملاحظة: `WhatsAppCloudApiService` غير مسجّل في GetIt هنا عمداً؛
/// أي محاولة إرسال حقيقي من مسار غير متوقع ستظهر فوراً كخطأ في الاختبار.
void main() {
  late Directory tempDir;
  late Database db;
  late CrmService service;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = Directory.systemTemp.createTempSync('gym_crm_test_');
    DatabaseHelper.pathOverride = '${tempDir.path}${Platform.pathSeparator}gym_database.db';
  });

  setUp(() async {
    db = await DatabaseHelper.instance.database;
    // تنظيف السجل وإعادة ضبط الإعدادات للوضع الافتراضي (wa_me، الإرسال التلقائي مطفأ)
    await db.delete('crm_message_logs');
    await db.update('crm_settings', {
      'isEnabled': 1,
      'whatsappConnected': 0,
      'waProvider': 'wa_me',
      'waMetaPhoneNumberId': '',
      'waMetaAccessToken': '',
      'waMetaApiVersion': 'v21.0',
      'waAutoSendEnabled': 0,
      'waAutoSendDailyLimit': 100,
    }, where: 'id = 1');
    if (!sl.isRegistered<GymProfileService>()) {
      sl.registerLazySingleton<GymProfileService>(() => GymProfileService(database: db));
    }
    if (!sl.isRegistered<LicensingService>()) {
      final licensing = LicensingService(database: db);
      licensing.licenseNotifier.value = const LicenseInfo(
        status: LicenseStatus.active,
        tier: LicenseTier.premium,
        machineId: 'TEST-PRO',
      );
      sl.registerSingleton<LicensingService>(licensing);
    }
    service = CrmService(database: db);
    await service.init();
  });

  tearDown(() {
    service.stopAutoSendTimer();
  });

  group('واتساب كلاود API — normalizePhone', () {
    test('يحوّل الصيغ المصرية إلى الصيغة الدولية', () {
      expect(WhatsAppCloudApiService.normalizePhone('01012345678'), '201012345678');
      expect(WhatsAppCloudApiService.normalizePhone('+20 101 234 5678'), '201012345678');
      expect(WhatsAppCloudApiService.normalizePhone('00201012345678'), '201012345678');
      expect(WhatsAppCloudApiService.normalizePhone('1012345678'), '201012345678');
      expect(WhatsAppCloudApiService.normalizePhone(''), '');
    });
  });

  group('الإرسال التلقائي (opt-in فقط)', () {
    test('مغلق افتراضياً حتى بعد تفعيل waAutoSendEnabled في وضع wa_me', () async {
      await db.update('crm_settings', {'waAutoSendEnabled': 1}, where: 'id = 1');
      await service.loadSettings();
      expect(service.isBatchSendReady, isFalse);
      expect(service.isAutoSendReady, isFalse);
      expect(await service.runAutoSendScan(), 0);
    });

    test('مغلق حتى بعد ربط meta_cloud بدون تفعيل waAutoSendEnabled', () async {
      await service.updateSettings(service.settings!.copyWith(
        waProvider: 'meta_cloud',
        waMetaPhoneNumberId: '123456789',
        waMetaAccessToken: 'token',
        waAutoSendEnabled: false,
      ));
      expect(service.isBatchSendReady, isTrue);
      expect(service.isAutoSendReady, isFalse);
    });

    test('جاهز بالكامل عند meta_cloud + waAutoSendEnabled', () async {
      await service.updateSettings(service.settings!.copyWith(
        waProvider: 'meta_cloud',
        waMetaPhoneNumberId: '123456789',
        waMetaAccessToken: 'token',
        waAutoSendEnabled: true,
      ));
      expect(service.isBatchSendReady, isTrue);
      expect(service.isAutoSendReady, isTrue);
    });

    test('الحد اليومي يوقف المسح دون أي إرسال فعلي', () async {
      await service.updateSettings(service.settings!.copyWith(
        waProvider: 'meta_cloud',
        waMetaPhoneNumberId: '123456789',
        waMetaAccessToken: 'token',
        waAutoSendEnabled: true,
        waAutoSendDailyLimit: 2,
      ));
      final nowIso = DateTime.now().toIso8601String();
      for (int i = 0; i < 2; i++) {
        await db.insert('crm_message_logs', {
          'recipientName': 'عضو $i',
          'recipientPhone': '2010000000$i',
          'messageType': 'renewal',
          'messageText': 'تذكير',
          'status': 'sent',
          'sentAt': nowIso,
        });
      }
      await service.loadSettings();
      // وصل للحد اليومي → يرجع 0 قبل أي اتصال بالشبكة
      expect(await service.runAutoSendScan(), 0);
    });

    test('المسح المجمّع ممنوع في وضع wa_me حتى مع whatsappConnected', () async {
      await db.update('crm_settings', {'whatsappConnected': 1}, where: 'id = 1');
      await service.loadSettings();
      expect(await service.runDailyAutomationScan(), 0);
    });

    test('المؤقّت يبدأ ويتوقف بدون أخطاء', () {
      service.startAutoSendTimer(interval: const Duration(hours: 1));
      service.stopAutoSendTimer();
    });
  });

  group('previewPendingReminders (معالج wa.me المجاني)', () {
    String dstr(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    setUp(() async {
      await db.delete('members');
    });

    test('يعيد التذكيرات المؤهلة دون أي كتابة في قاعدة البيانات', () async {
      final now = DateTime.now();
      final today = dstr(now);
      await db.insert('members', {
        'name': 'قرب الانتهاء',
        'subscriptionType': 'شهر',
        'startDate': dstr(now.subtract(const Duration(days: 25))),
        'endDate': today,
        'status': 'نشط',
        'phone': '01011111111',
      });
      await db.insert('members', {
        'name': 'عضوا انتهى',
        'subscriptionType': 'شهر',
        'startDate': dstr(now.subtract(const Duration(days: 40))),
        'endDate': dstr(now.subtract(const Duration(days: 3))),
        'status': 'منتهي',
        'phone': '01022222222',
      });

      await service.loadSettings();
      final items = await service.previewPendingReminders();

      expect(items.any((i) => i.recipientPhone == '01011111111' && i.messageType == 'renewal'), isTrue);
      expect(items.any((i) => i.recipientPhone == '01022222222' && i.messageType == 'expired'), isTrue);
      final r = items.firstWhere((i) => i.messageType == 'renewal');
      expect(r.messageText.contains('قرب الانتهاء'), isTrue);

      // المعاينة لا تكتب أي سجل إرسال
      expect(await db.query('crm_message_logs'), isEmpty);
    });

    test('بعد تجهيز رسالة اليوم يختفي العضو من قائمتها (wa.me dedupe)', () async {
      final now = DateTime.now();
      final today = dstr(now);
      await db.insert('members', {
        'name': 'عضو تم تجهيزه',
        'subscriptionType': 'شهر',
        'startDate': dstr(now.subtract(const Duration(days: 25))),
        'endDate': today,
        'status': 'نشط',
        'phone': '01033333333',
      });
      final nowIso = now.toIso8601String();
      await db.insert('crm_message_logs', {
        'recipientName': 'عضو تم تجهيزه',
        'recipientPhone': '01033333333',
        'messageType': 'renewal',
        'messageText': 'تذكير',
        'status': 'sent',
        'sentAt': nowIso,
      });

      await service.loadSettings();
      final items = await service.previewPendingReminders();
      expect(items.any((i) => i.recipientPhone == '01033333333' && i.messageType == 'renewal'), isFalse);
    });
  });
}
