import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/models/app_user.dart';
import 'package:gym/core/services/auth_service.dart';
import 'package:gym/core/services/backup_service.dart';
import 'package:gym/core/services/fitness_class_service.dart';
import 'package:gym/features/classes/domain/entities/fitness_class.dart';
import 'package:gym/features/members/data/datasources/members_local_data_source.dart';
import 'package:gym/features/members/data/models/member_model.dart';
import 'package:gym/features/pos/data/datasources/pos_local_data_source.dart';
import 'package:gym/features/pos/data/models/pos_order_model.dart';
import 'package:gym/features/pos/data/models/pos_order_item_model.dart';
import 'package:gym/features/subscriptions/data/datasources/subscriptions_local_data_source.dart';

Future<void> _seedAdmin(AuthService auth) async {
  if (await auth.hasAnyUsers()) return;
  await auth.createFirstAdmin(
    username: 'admin',
    displayName: 'Test Admin',
    password: 'Admin@12345',
    pin: '123456',
  );
  auth.logout();
}

/// اختبارات تكامل حقيقية على قاعدة SQLite (sqflite_common_ffi).
/// الهدف: التأكد من إصلاح الأعطال الحرجة فعلياً وليس فقط من خلو الكود من أخطاء التحليل.
void main() {
  late Directory tempDir;
  late Database db;

  setUpAll(() async {
    sqfliteFfiInit();
    tempDir = Directory.systemTemp.createTempSync('gym_test_');
    DatabaseHelper.pathOverride = '${tempDir.path}${Platform.pathSeparator}gym_database.db';
  });

  tearDownAll(() async {
    await DatabaseHelper.instance.close();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    db = await DatabaseHelper.instance.database;
    // تنظيف البيانات بين الاختبارات
    for (final t in [
      'pos_order_items',
      'pos_orders',
      'pos_products',
      'class_bookings',
      'fitness_classes',
      'payments',
      'subscriptions',
      'attendance',
      'members',
      'users',
    ]) {
      await db.delete(t);
    }
  });

  test('قاعدة البيانات تُفتح وتحتوي كل الجداول الأساسية', () async {
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table'",
    );
    final names = tables.map((t) => t['name']).toSet();
    expect(names, containsAll(['members', 'payments', 'subscriptions', 'fitness_classes', 'class_bookings', 'pos_orders', 'users', 'lockers']));
  });

  group('إصلاح POS (كانت كل عملية بيع تفشل)', () {
    test('إنشاء طلب بيع كامل يُحفظ مع أصنافه والدفعة والمخزون', () async {
      final productId = await db.insert('pos_products', {
        'barcode': 'TEST-1',
        'name': 'مياه معدنية',
        'category': 'مشروبات',
        'costPrice': 4.0,
        'sellingPrice': 7.0,
        'stockQuantity': 10,
        'minStockAlert': 2,
        'unit': 'زجاجة',
        'createdAt': DateTime.now().toIso8601String(),
      });

      final repo = PosLocalDataSourceImpl(database: db);
      final order = PosOrderModel(
        orderNumber: 'POS-TEST-1',
        customerName: 'عميل اختبار',
        totalAmount: 14.0,
        totalCost: 8.0,
        paidAmount: 14.0,
        paymentMethod: 'نقدي',
        date: DateFormatHelper.today(),
        time: '12:00:00',
        items: [
          PosOrderItemModel(
            productId: productId,
            productName: 'مياه معدنية',
            quantity: 2,
            unitPrice: 7.0,
            unitCost: 4.0,
            subtotal: 14.0,
          ),
        ],
      );

      final saved = await repo.createOrder(order);

      // الطلب محفوظ فعلياً (كان يفشلPreviously بسبب cast خاطئ)
      expect(saved.id, isNotNull);
      expect(saved.items.length, 1);
      expect(saved.items.first.id, isNotNull, reason: 'عنصر الفاتورة يجب أن يحمل رقمه');
      expect(saved.items.first.orderId, saved.id);

      // المخزون نقص
      final prod = await db.query('pos_products', where: 'id = ?', whereArgs: [productId]);
      expect((prod.first['stockQuantity'] as num).toInt(), 8);

      // قيد الخزينة
      final payments = await db.query('payments', where: "description LIKE ?", whereArgs: ['%POS-TEST-1%']);
      expect(payments.length, 1);
      expect((payments.first['amount'] as num).toDouble(), 14.0);
      expect(payments.first['createdAt'], isNotNull);
      expect(payments.first['paymentMethod'], 'نقدي');

      // الإلغاء يعيد المخزون ويقيّد مرتجعاً
      await repo.voidOrder(saved.id!, reason: 'اختبار مرتجع');
      final prod2 = await db.query('pos_products', where: 'id = ?', whereArgs: [productId]);
      expect((prod2.first['stockQuantity'] as num).toInt(), 10);

      final allPayments = await db.query('payments');
      expect(allPayments.length, 2);
      final refund = allPayments.firstWhere((p) => (p['amount'] as num).toDouble() < 0);
      expect((refund['amount'] as num).toDouble(), -14.0);

      final orderRow = await db.query('pos_orders', where: 'id = ?', whereArgs: [saved.id]);
      expect(orderRow.first['status'], 'voided');
    });

    test('رفض البيع عند نقص الكمية المتاحة', () async {
      final productId = await db.insert('pos_products', {
        'barcode': 'TEST-2',
        'name': 'سكوبر',
        'category': 'مكملات',
        'costPrice': 20.0,
        'sellingPrice': 30.0,
        'stockQuantity': 1,
        'minStockAlert': 2,
        'unit': 'سكوبر',
        'createdAt': DateTime.now().toIso8601String(),
      });

      final repo = PosLocalDataSourceImpl(database: db);
      final order = PosOrderModel(
        orderNumber: 'POS-TEST-2',
        customerName: 'عميل',
        totalAmount: 60.0,
        totalCost: 40.0,
        paidAmount: 60.0,
        date: DateFormatHelper.today(),
        time: '12:00:00',
        items: [
          PosOrderItemModel(
            productId: productId,
            productName: 'سكوبر',
            quantity: 3,
            unitPrice: 30.0,
            unitCost: 20.0,
            subtotal: 60.0,
          ),
        ],
      );

      expect(() => repo.createOrder(order), throwsA(anything));
      final orders = await db.query('pos_orders');
      expect(orders.length, 0, reason: 'لا يجب حفظ أي طلب عند فشل العملية');
    });
  });

  group('إصلاح الحصص الجماعية (كانت الوحدة معطّلة بالكامل)', () {
    test('إضافة حصة + قراءتها + حجز مقعد لمشترك', () async {
      final service = FitnessClassService(database: db);

      final classId = await service.addClass(
        title: 'كروس فيت',
        instructor: 'كابتن أحمد',
        dayOfWeek: 'السبت',
        startTime: '18:00',
        endTime: '19:00',
        capacity: 2,
        room: 'الصالة A',
      );
      expect(classId, greaterThan(0));

      final classes = await service.getClasses();
      expect(classes.length, 1);
      expect(classes.first.title, 'كروس فيت');
      expect(classes.first.dayOfWeek, 'السبت');
      expect(classes.first.instructor, 'كابتن أحمد');
      expect(classes.first.capacity, 2);

      // تصفية باليوم
      final saturday = await service.getClasses(dayOfWeek: 'السبت');
      expect(saturday.length, 1);
      final monday = await service.getClasses(dayOfWeek: 'الاثنين');
      expect(monday.length, 0);

      // عضو حقيقي
      final memberId = await db.insert('members', {
        'name': 'مشترك الاختبار',
        'subscriptionType': 'شهر',
        'startDate': '2024-01-01',
        'endDate': '2024-12-31',
        'status': 'نشط',
      });

      final today = DateFormatHelper.today();
      final booking = await service.bookClass(
        classId: classId,
        memberId: memberId,
        memberName: 'مشترك الاختبار',
        bookingDate: today,
      );
      expect(booking.id, isNotNull);

      final bookings = await service.getClassBookings(classId, today);
      expect(bookings.length, 1);

      // منع الحجز المكرر
      expect(
        () => service.bookClass(
          classId: classId,
          memberId: memberId,
          memberName: 'مشترك الاختبار',
          bookingDate: today,
        ),
        throwsA(anything),
      );

      // منع تجاوز السعة
      final member2 = await db.insert('members', {
        'name': 'مشترك ثانٍ',
        'subscriptionType': 'شهر',
        'startDate': '2024-01-01',
        'endDate': '2024-12-31',
        'status': 'نشط',
      });
      await service.bookClass(
        classId: classId,
        memberId: member2,
        memberName: 'مشترك ثانٍ',
        bookingDate: today,
      );

      final member3 = await db.insert('members', {
        'name': 'مشترك ثالث',
        'subscriptionType': 'شهر',
        'startDate': '2024-01-01',
        'endDate': '2024-12-31',
        'status': 'نشط',
      });
      expect(
        () => service.bookClass(
          classId: classId,
          memberId: member3,
          memberName: 'مشترك ثالث',
          bookingDate: today,
        ),
        throwsA(anything),
        reason: 'السعة 2 فقط ويجب رفض；第三 حجز',
      );
    });

    test('قراءة يوم الأسبوع من رقم قديم (ترحيل قاعدة البيانات)', () {
      expect(FitnessClass.resolveDayOfWeek(1), 'السبت');
      expect(FitnessClass.resolveDayOfWeek(3), 'الاثنين');
      expect(FitnessClass.resolveDayOfWeek('الإثنين'), 'الاثنين');
      expect(FitnessClass.resolveDayOfWeek('الأحد'), 'الأحد');
    });
  });

  group('إصلاح التجديد (سلامة البيانات)', () {
    test('التجديد يغلق الاشتراك القديم ولا يغيّر تاريخ الانضمام', () async {
      final memberId = await db.insert('members', {
        'name': 'عضو تجديد',
        'subscriptionType': 'شهر',
        'startDate': '2024-01-01',
        'endDate': '2024-02-01',
        'status': 'نشط',
      });
      await db.insert('subscriptions', {
        'memberId': memberId,
        'type': 'شهر',
        'startDate': '2024-01-01',
        'endDate': '2024-02-01',
        'price': 300.0,
        'status': 'نشط',
      });

      final repo = SubscriptionsLocalDataSourceImpl(database: db);
      await repo.renewSubscription(memberId, '3 شهور', 800.0, '2024-05-01');

      final subs = await db.query('subscriptions', where: 'memberId = ?', whereArgs: [memberId], orderBy: 'id ASC');
      expect(subs.length, 2);
      expect(subs[0]['status'], 'منتهي', reason: 'الاشتراك القديم يجب أن يُغلق');
      expect(subs[1]['status'], 'نشط');

      final member = await db.query('members', where: 'id = ?', whereArgs: [memberId]);
      expect(member.first['startDate'], '2024-01-01', reason: 'تاريخ الانضمام لا يجب أن يتغير');
      expect(member.first['endDate'], '2024-05-01');

      final payments = await db.query('payments', where: 'memberId = ?', whereArgs: [memberId]);
      expect(payments.length, 1);
      expect((payments.first['amount'] as num).toDouble(), 800.0);
    });

    test('التجميد ثم فكّه يخصم الأيام المتبقية فقط', () async {
      final memberId = await db.insert('members', {
        'name': 'عضو تجميد',
        'subscriptionType': 'شهر',
        'startDate': '2024-01-01',
        'endDate': '2024-02-01',
        'status': 'نشط',
      });
      await db.insert('subscriptions', {
        'memberId': memberId,
        'type': 'شهر',
        'startDate': '2024-01-01',
        'endDate': '2024-02-01',
        'price': 300.0,
        'status': 'نشط',
      });

      final repo = SubscriptionsLocalDataSourceImpl(database: db);
      await repo.freezeSubscription(memberId, 30, 'إجازة');

      // الاشتراك منتهٍ أصلاً → التجميد يمدّد من اليوم لمدة 30 يوماً
      final now = DateTime.now();
      final todayMidnight = DateTime(now.year, now.month, now.day);
      final expectedEnd = DateFormatHelper.fromDate(todayMidnight.add(const Duration(days: 30)));

      final frozen = await db.query('members', where: 'id = ?', whereArgs: [memberId]);
      expect(frozen.first['status'], 'مجمد');
      expect(frozen.first['endDate'], expectedEnd);
      expect(frozen.first['frozenUntil'], isNotNull);

      await repo.unfreezeSubscription(memberId);
      final thawed = await db.query('members', where: 'id = ?', whereArgs: [memberId]);
      expect(thawed.first['status'], 'نشط');
      expect(thawed.first['freezeDays'], 0);
      expect(thawed.first['frozenUntil'], isNull);
      expect(thawed.first['endDate'], DateFormatHelper.today(),
          reason: 'فك التجميد يجب أن يخصم الأيام المتبقية من التمديد');
    });
  });

  group('إصلاح العضو (transaction + تفرّد الهاتف)', () {
    test('إضافة عضو تضيف الاشتراك والدفعة معاً', () async {
      final repo = MembersLocalDataSourceImpl(database: db);
      final member = MemberModel(
        name: 'عضو جديد',
        phone: '01000000001',
        subscriptionType: 'شهر',
        startDate: '2024-01-01',
        endDate: '2024-02-01',
        status: 'نشط',
        initialPrice: 300.0,
      );

      final saved = await repo.addMember(member);
      expect(saved.id, isNotNull);
      expect(saved.code, isNotNull);

      final subs = await db.query('subscriptions');
      expect(subs.length, 1);
      final payments = await db.query('payments');
      expect(payments.length, 1);
    });

    test('منع تكرار رقم الهاتف', () async {
      final repo = MembersLocalDataSourceImpl(database: db);
      MemberModel build() => MemberModel(
            name: 'عضو',
            phone: '01000000002',
            subscriptionType: 'شهر',
            startDate: '2024-01-01',
            endDate: '2024-02-01',
            status: 'نشط',
          );
      await repo.addMember(build());
      expect(() => repo.addMember(build()), throwsA(anything));
    });
  });

  // مهلة موسّعة: زرع مدير + عمليات دخول/تحقق متعددة (PBKDF2-120k لكل عملية)؛
  // تحت حمل التشغيل المتوازي تتجاوز المهلة الافتراضية 30 ثانية.
  group('إصلاح الصلاحيات (PIN فريد + آخر مدير)', () {
    test('لا يمكن تكرار PIN بين الحسابات', () async {
      final auth = AuthService(database: db);
      await _seedAdmin(auth);

      expect(await auth.isPinAvailable('123456'), isFalse);
      expect(await auth.isPinAvailable('999999'), isTrue);

      final admin = (await auth.getAllUsers()).firstWhere((u) => u.username == 'admin');
      expect(await auth.hasDefaultPassword(admin.id!), isFalse,
          reason: 'لا توجد كلمة مرور افتراضية في النظام الجديد');
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('لا يمكن تعطيل آخر مدير نشط', () async {
      final auth = AuthService(database: db);
      await _seedAdmin(auth);
      final admin = (await auth.getAllUsers()).firstWhere((u) => u.username == 'admin');

      expect(
        () => auth.updateUser(admin.copyWith(isActive: false)),
        throwsA(anything),
      );
      expect(
        () => auth.updateUser(admin.copyWith(role: UserRole.receptionist)),
        throwsA(anything),
      );
    }, timeout: const Timeout(Duration(minutes: 3)));

    test('تسجيل الدخول بالـ PIN وكلمة المرور salted', () async {
      final auth = AuthService(database: db);
      await _seedAdmin(auth);

      expect(await auth.loginWithPin('123456'), isTrue);
      expect(await auth.login(username: 'admin', password: 'Admin@12345'), isTrue);

      await auth.changeOwnPassword(auth.currentUser!.id!, 'NewPass123');
      auth.logout();
      expect(await auth.login(username: 'admin', password: 'NewPass123'), isTrue);
      expect(await auth.login(username: 'admin', password: 'Admin@12345'), isFalse);
      expect(await auth.hasDefaultPassword(auth.currentUser!.id!), isFalse);
    }, timeout: const Timeout(Duration(minutes: 3)));
  });

  group('إصلاح النسخ الاحتياطي', () {
    test('إنشاء نسخة والتحقق من سلامتها', () async {
      await db.insert('members', {
        'name': 'عضو نسخة',
        'subscriptionType': 'شهر',
        'startDate': '2024-01-01',
        'endDate': '2024-02-01',
        'status': 'نشط',
      });

      final service = BackupService(database: db);
      final path = await service.createManualBackup();
      expect(File(path).existsSync(), isTrue);

      await service.validateBackupFile(path);
      final backups = await service.listLocalBackups();
      expect(backups.length, 1);
      expect(BackupService.creationTimeOf(backups.first).year, DateTime.now().year);
    });

    test('رفض ملف تالف كنسخة احتياطية', () async {
      final invalid = File('${tempDir.path}${Platform.pathSeparator}bad.db');
      invalid.writeAsStringSync('this is not a database');
      final service = BackupService(database: db);
      expect(() => service.validateBackupFile(invalid.path), throwsA(anything));
    });

    test('رفض النسخة القديمة غير المشفّرة حتى لو كانت قاعدة بيانات صالحة', () async {
      final plain = File('${tempDir.path}${Platform.pathSeparator}legacy_plain.db');
      await File(DatabaseHelper.pathOverride!).copy(plain.path);
      final service = BackupService(database: db);
      expect(
        () => service.validateBackupFile(plain.path),
        throwsA(isA<Exception>().having(
          (e) => e.toString(),
          'message',
          contains('غير المشفّرة'),
        )),
      );
    });
  });
}

/// مساعد بسيط لتاريخ اليوم دون الاعتماد على intl في الاختبار.
class DateFormatHelper {
  static String today() => fromDate(DateTime.now());

  static String fromDate(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }
}
