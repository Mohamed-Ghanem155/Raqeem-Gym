import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/services/crm_service.dart';
import 'package:gym/core/services/licensing_service.dart';
import 'package:gym/core/services/gym_profile_service.dart';
import 'package:gym/injection_container.dart';

void main() {
  late Directory tempDir;
  late Database db;
  late CrmService crmService;
  late LicensingService licensingService;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = Directory.systemTemp.createTempSync('gym_crm_pro_test_');
    DatabaseHelper.pathOverride = '${tempDir.path}${Platform.pathSeparator}gym_database.db';
  });

  setUp(() async {
    db = await DatabaseHelper.instance.database;

    // تعطيل تجربة CRM وتصفير مفتاح CRM في الإعدادات للتأكد أن الفتح يأتي فقط من Pro
    await db.update('crm_settings', {
      'isEnabled': 1,
      'isTrialActive': 0,
      'crmLicenseKey': '',
    }, where: 'id = 1');

    if (!sl.isRegistered<GymProfileService>()) {
      sl.registerLazySingleton<GymProfileService>(() => GymProfileService(database: db));
    }

    if (!sl.isRegistered<LicensingService>()) {
      sl.registerLazySingleton<LicensingService>(() => LicensingService(database: db));
    }
    licensingService = sl<LicensingService>();

    crmService = CrmService(database: db);
    await crmService.init();
  });

  tearDown(() {
    crmService.stopAutoSendTimer();
  });

  tearDownAll(() async {
    try {
      await db.close();
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  test('موديول CRM يكون مقفلاً إذا لم يكن Pro مفعلاً ولا يوجد مفتاح منفصل', () {
    // رخصة غير مفعلة
    licensingService.licenseNotifier.value = const LicenseInfo(
      status: LicenseStatus.unlicensed,
      tier: LicenseTier.standard,
      machineId: 'TEST-PC',
    );

    expect(crmService.isCrmUnlocked, isFalse);
  });

  test('موديول CRM يتفعل تلقائياً بمجرد تفعيل باقة PRO دون الحاجة لأي مفتاح لـ CRM', () {
    // تفعيل باقة PRO
    licensingService.licenseNotifier.value = LicenseInfo(
      status: LicenseStatus.active,
      tier: LicenseTier.premium,
      machineId: 'TEST-PC',
      expiryDate: DateTime.now().add(const Duration(days: 365)),
      daysRemaining: 365,
    );

    // التحقق أن CRM مفتوح ونشط 100% رغم أن crmLicenseKey فارغ في قاعدة البيانات
    expect(crmService.settings?.crmLicenseKey, isEmpty);
    expect(crmService.isCrmUnlocked, isTrue);
  });

  test('موديول CRM يتفعل أيضاً خلال فترة التجربة المجانية للبرنامج (15 يوماً trial mode)', () {
    // تفعيل وضع Trial
    licensingService.licenseNotifier.value = LicenseInfo(
      status: LicenseStatus.unlicensed,
      tier: LicenseTier.premium,
      machineId: 'TEST-PC',
      expiryDate: DateTime.now().add(const Duration(days: 15)),
      daysRemaining: 15,
      isTrialMode: true,
    );

    expect(crmService.isCrmUnlocked, isTrue);
  });
}
