import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/services/crm_license_key_validator.dart';
import 'package:gym/core/services/fitness_class_service.dart';
import 'package:gym/core/services/locker_service.dart';
import 'package:gym/features/classes/domain/entities/fitness_class.dart';

/// اختبار الترحيل على نسخة من قاعدة بيانات المستخدم الحقيقية + اختبارات وحدات سريعة.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  tearDownAll(() async {
    await DatabaseHelper.instance.close();
  });

  test('مولّد مفاتيح CRM يُنتج مفاتيح صالحة وقواعد غير صالحة تُرفض', () {
    final valid = CrmLicenseKeyValidator.build('CRM', 'ABCD1234EFGH');
    expect(CrmLicenseKeyValidator.isValid(valid), isTrue);
    expect(CrmLicenseKeyValidator.isValid('CRM-AAAA-BBBB-CCCC'), isFalse);
    expect(CrmLicenseKeyValidator.isValid('ANYTHING'), isFalse);
    expect(CrmLicenseKeyValidator.isValid('CRM-1234-5678-9012'), isFalse);
  });

  test('الترحيل على نسخة من قاعدة بيانات المستخدم الحقيقية ينجح', () async {
    final source = 'C:\\Users\\Kam Store\\Documents\\gym_database.db';
    if (!File(source).existsSync()) {
      // لا توجد قاعدة بيانات حقيقية على جهاز الاختبار — التخطي
      return;
    }

    final tempDir = Directory.systemTemp.createTempSync('gym_real_');
    final copyPath = '${tempDir.path}${Platform.pathSeparator}gym_database.db';
    File(source).copySync(copyPath);

    DatabaseHelper.pathOverride = copyPath;
    final db = await DatabaseHelper.instance.database;

    // الجداول والأعمدة الجديدة موجودة
    final paymentsCols = await db.rawQuery('PRAGMA table_info(payments)');
    expect(paymentsCols.map((c) => c['name']).toSet(),
        containsAll(['createdAt', 'paymentMethod']));

    final classCols = await db.rawQuery('PRAGMA table_info(fitness_classes)');
    expect(classCols.map((c) => c['name']).toSet(),
        containsAll(['instructor', 'capacity', 'colorHex', 'notes']));

    // الحصص تُقرأ بدون أخطاء وبأسماء أيام عربية
    final classes = await FitnessClassService(database: db).getClasses();
    expect(classes, isNotEmpty);
    for (final c in classes) {
      expect(c.dayOfWeek, isNotEmpty);
      expect(FitnessClass.resolveDayOfWeek(c.dayOfWeek), c.dayOfWeek);
      // الأيام المحوّلة نصوص عربية وليست أرقاماً
      expect(RegExp(r'^[0-9]+$').hasMatch(c.dayOfWeek), isFalse,
          reason: 'يوم الأسبوع يجب أن يكون نصاً عربياً بعد الترحيل');
    }

    // الخزائن تُقرأ بدون أخطاء
    final lockers = await LockerService(database: db).getAllLockers();
    expect(lockers, isNotNull);
    expect(lockers.length, greaterThan(0));

    // الأقسام الموحّدة
    final sections = await db.rawQuery('SELECT DISTINCT section FROM lockers');
    for (final row in sections) {
      expect(
        ['الكل', 'صالة رجال', 'صالة سيدات', 'قسم VIP', 'عام'],
        contains(row['section']),
        reason: 'قسم غير موحّد: ${row['section']}',
      );
    }

    // نسبة عمولة المدربين موحّدة (كسسر)
    final trainers = await db.query('trainers');
    for (final t in trainers) {
      final rate = (t['commissionRate'] as num?)?.toDouble() ?? 0;
      expect(rate <= 1.0, isTrue, reason: 'نسبة العمولة يجب أن تكون كسراً (0.20 = 20%)');
    }

    // المستخدمون: أعمدة salt/mustChangePassword موجودة
    final userCols = await db.rawQuery('PRAGMA table_info(users)');
    expect(userCols.map((c) => c['name']).toSet(),
        containsAll(['salt', 'mustChangePassword']));

    await DatabaseHelper.instance.close();
    tempDir.deleteSync(recursive: true);
  });
}
