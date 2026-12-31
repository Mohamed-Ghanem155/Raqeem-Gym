import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/error/failures.dart';
import 'package:gym/core/services/fitness_class_service.dart';
import 'package:gym/core/services/gym_profile_service.dart';
import 'package:gym/core/services/locker_service.dart';
import 'package:gym/features/classes/domain/entities/fitness_class.dart';
import 'package:gym/features/classes/presentation/pages/classes_page.dart';
import 'package:gym/features/classes/presentation/widgets/add_class_dialog.dart';
import 'package:gym/features/classes/presentation/widgets/book_class_dialog.dart';
import 'package:gym/features/lockers/domain/entities/locker.dart';
import 'package:gym/features/lockers/presentation/widgets/locker_details_dialog.dart';
import 'package:gym/features/pos/data/datasources/pos_local_data_source.dart';
import 'package:gym/features/pos/data/models/pos_order_item_model.dart';
import 'package:gym/features/pos/data/models/pos_order_model.dart';
import 'package:gym/features/pos/data/models/product_model.dart';
import 'package:gym/features/pos/domain/entities/pos_metrics.dart';
import 'package:gym/features/pos/domain/entities/pos_order.dart';
import 'package:gym/features/pos/domain/entities/pos_order_item.dart';
import 'package:gym/features/pos/domain/entities/product.dart';
import 'package:gym/features/pos/domain/pos_money.dart';
import 'package:gym/features/pos/domain/repositories/pos_repository.dart';
import 'package:gym/features/pos/presentation/bloc/pos_bloc.dart';
import 'package:gym/features/pos/presentation/bloc/pos_event.dart';
import 'package:gym/features/pos/presentation/widgets/add_product_dialog.dart';
import 'package:gym/features/pos/presentation/widgets/pos_invoices_widget.dart';
import 'package:gym/features/pos/presentation/widgets/pos_receipt_dialog.dart';
import 'package:gym/features/pt/domain/entities/pt_subscription.dart';
import 'package:gym/features/pt/domain/entities/trainer.dart';
import 'package:gym/features/pt/presentation/widgets/add_pt_subscription_dialog.dart';
import 'package:gym/features/pt/presentation/widgets/add_trainer_dialog.dart';
import 'package:gym/injection_container.dart';

/// جولة إصلاح قسم B (2026-12-31): لوكر/POS/مخزون/حصص/PT.
/// كل اختبار هنا كان بيقع قبل الإصلاح.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Directory tempDir;
  late Database db;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('fix_b_');
    DatabaseHelper.pathOverride =
        '${tempDir.path}${Platform.pathSeparator}gym_database.db';
    db = await DatabaseHelper.instance.database;
    for (final t in [
      'payments',
      'lockers',
      'pos_order_items',
      'pos_orders',
      'pos_products',
      'class_bookings',
      'fitness_classes',
      'members',
      'trainers',
      'pt_packages',
    ]) {
      try {
        await db.delete(t);
      } catch (_) {}
    }
    await sl.reset();
    sl.registerSingleton<Database>(db);
    sl.registerSingleton<GymProfileService>(GymProfileService(database: db));
    sl.registerSingleton<LockerService>(LockerService(database: db));
    sl.registerSingleton<FitnessClassService>(
      FitnessClassService(database: db),
    );
  });

  tearDown(() async {
    await sl.reset();
    await DatabaseHelper.instance.close();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<int> addMember(String name) => db.insert('members', {
    'name': name,
    'phone': '01000000002',
    'code': '1001',
    'subscriptionType': 'شهر',
    'startDate': '2026-12-31',
    'endDate': '2027-01-31',
    'status': 'نشط',
  });

  void bigSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1600, 1100);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  /// DB حقيقي (ffi) ما بيكملش جوه fake-async بتاع widget tests:
  /// بنبدّل بين وقت حقيقي وpump لحد ما الواجهة تستقر.
  Future<void> settleReal(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  /// فتح الديالوج كروت حقيقي (قيود ارتفاع/عرض صحيحة) بدل تضمينه في الجسم.
  Future<void> openDialog(WidgetTester tester, Widget dialog) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () =>
                  showDialog(context: context, builder: (_) => dialog),
              child: const Text('افتح'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('افتح'));
    await settleReal(tester);
  }

  group('B-R1 تجديد اللوكر', () {
    test(
      'الخدمة: التمديد من نهاية الحجز، الرسوم إيراد والتأمين الإضافي أمانة',
      () async {
        final id = await db.insert('lockers', {
          'lockerNumber': '209',
          'section': 'A',
          'status': 'rented',
          'currentMemberName': 'عضو',
          'currentMemberPhone': '01000000002',
          'rentalStartDate': '2026-12-31',
          'rentalEndDate': '2027-01-31',
          'rentalFee': 120.0,
          'depositFee': 40.0,
        });
        await LockerService(database: db).renewLocker(
          lockerId: id,
          lockerNumber: '209',
          newEndDate: DateTime(2027, 2, 28),
          renewalFee: 120.25,
          additionalDeposit: 10.50,
          memberName: 'عضو',
          paymentMethod: 'انستاباي',
        );
        final row = (await db.query(
          'lockers',
          where: 'id = ?',
          whereArgs: [id],
        )).first;
        expect(row['rentalEndDate'], '2027-02-28');
        expect(
          (row['depositFee'] as num).toDouble(),
          50.50,
          reason: 'التأمين الإضافي يزود الأمانة المحتجزة',
        );
        final pays = await db.query('payments', orderBy: 'id ASC');
        expect(pays.length, 2);
        expect(pays[0]['type'], 'إيراد');
        expect((pays[0]['amount'] as num).toDouble(), 120.25);
        expect(pays[0]['paymentMethod'], 'انستاباي');
        expect(pays[1]['type'], 'أمانة');
        expect((pays[1]['amount'] as num).toDouble(), 10.50);
      },
    );

    test('الخدمة ترفض تجديد بتاريخ لا يمدد الحجز أو رسوم سالبة', () async {
      final id = await db.insert('lockers', {
        'lockerNumber': '210',
        'section': 'A',
        'status': 'rented',
        'currentMemberName': 'عضو',
        'rentalEndDate': '2027-01-31',
        'rentalFee': 120.0,
        'depositFee': 40.0,
      });
      expect(
        () => LockerService(database: db).renewLocker(
          lockerId: id,
          lockerNumber: '210',
          newEndDate: DateTime(2027, 1, 31),
          renewalFee: 100,
        ),
        throwsA(
          predicate(
            (e) => e.toString().contains('بعد تاريخ نهاية الحجز الحالي'),
          ),
        ),
      );
      expect(
        () => LockerService(database: db).renewLocker(
          lockerId: id,
          lockerNumber: '210',
          newEndDate: DateTime(2027, 3, 1),
          renewalFee: -5,
        ),
        throwsA(anything),
      );
    });

    testWidgets('الواجهة: زر تجديد في تفاصيل اللوكر المحجوز ويتمم التجديد', (
      tester,
    ) async {
      bigSurface(tester);
      final end = DateTime.now().add(const Duration(days: 30));
      final endStr = end.toIso8601String().substring(0, 10);
      final id = (await tester.runAsync(
        () => db.insert('lockers', {
          'lockerNumber': '209',
          'section': 'A',
          'status': 'rented',
          'currentMemberName': 'عضو',
          'currentMemberPhone': '01000000002',
          'rentalStartDate': '2026-12-31',
          'rentalEndDate': endStr,
          'rentalFee': 120.0,
          'depositFee': 40.0,
        }),
      ))!;
      final locker = Locker(
        id: id,
        lockerNumber: '209',
        status: 'rented',
        currentMemberName: 'عضو',
        currentMemberPhone: '01000000002',
        rentalStartDate: '2026-12-31',
        rentalEndDate: endStr,
        rentalFee: 120,
        depositFee: 40,
      );
      await openDialog(tester, LockerDetailsDialog(locker: locker));
      expect(
        find.text('تجديد'),
        findsOneWidget,
        reason: 'زر التجديد لازم يظهر للوكر المحجوز',
      );
      await tester.tap(find.text('تجديد'));
      await settleReal(tester);
      expect(find.text('تأكيد التجديد'), findsOneWidget);
      await tester.tap(find.text('تأكيد التجديد'));
      await settleReal(tester);
      final check = await tester.runAsync(() async {
        final row = (await db.query(
          'lockers',
          where: 'id = ?',
          whereArgs: [id],
        )).first;
        final pays = await db.query('payments');
        return (row, pays);
      });
      final newEnd = DateTime.parse(check!.$1['rentalEndDate'] as String);
      expect(
        newEnd.isAfter(end),
        isTrue,
        reason: 'التاريخ النهائي اتمدد بعد التجديد من الواجهة',
      );
      expect(check.$2.where((p) => p['type'] == 'إيراد').length, 1);
    });
  });

  group('POS تحصيل الباقي', () {
    testWidgets('دوسة مزدوجة لا تفتح ديالوجين، والتأكيد يقفل ويحدث الباقي', (
      tester,
    ) async {
      bigSurface(tester);
      final fake = _FakePosRepository();
      final bloc = PosBloc(posRepository: fake)..add(LoadPosData());
      addTearDown(bloc.close);
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<PosBloc>.value(
            value: bloc,
            child: const Scaffold(body: PosInvoicesWidget()),
          ),
        ),
      );
      await settleReal(tester);
      expect(find.textContaining('باقي عليه 35.00'), findsOneWidget);

      final collectBtn = find.byTooltip('تحصيل الباقي (35.00 ج.م)');
      expect(collectBtn, findsOneWidget);
      // دوسة مزدوجة قبل ما الديالوج يظهر (سبب العيب الحقيقي):
      // استدعاء onPressed مرتين في نفس اللحظة.
      final collectButton = tester.widget<IconButton>(
        find.ancestor(of: collectBtn, matching: find.byType(IconButton)),
      );
      collectButton.onPressed!();
      collectButton.onPressed!();
      await settleReal(tester);
      expect(
        find.byType(AlertDialog),
        findsOneWidget,
        reason: 'ديالوج تحصيل واحد بس، مش اتنين فوق بعض',
      );

      await tester.enterText(
        find.widgetWithText(TextField, 'قبضت كام دلوقتي؟'),
        '15',
      );
      await tester.tap(find.text('تأكيد التحصيل'));
      await settleReal(tester);
      expect(
        find.byType(AlertDialog),
        findsNothing,
        reason: 'الديالوج قفل بعد التأكيد',
      );
      expect(
        find.textContaining('باقي عليه 20.00'),
        findsOneWidget,
        reason: 'الباقي في الجدول اتحدث لـ20',
      );
      expect(fake.collectCalls, 1);
    });
  });

  group('POS إيصال المستلم والباقي', () {
    test('الحفظ: صافي100 ومستلم150 يتحفظ المستلم والمدفوع100', () async {
      final pid = await db.insert('pos_products', {
        'barcode': '111222',
        'name': 'ProteinB',
        'category': 'مكملات وسكوبات',
        'costPrice': 40.0,
        'sellingPrice': 111.0,
        'stockQuantity': 5,
        'minStockAlert': 1,
        'unit': 'Scoop',
        'createdAt': DateTime.now().toIso8601String(),
      });
      final ds = PosLocalDataSourceImpl(database: db);
      final saved = await ds.createOrder(
        PosOrderModel(
          orderNumber: 'POS-B1',
          customerName: 'زائر',
          totalAmount: 111,
          totalCost: 40,
          discount: 11,
          paidAmount: 150,
          paymentMethod: 'نقدي',
          date: '2026-12-31',
          time: '12:00:00',
          items: [
            PosOrderItemModel(
              productId: pid,
              productName: 'ProteinB',
              quantity: 1,
              unitPrice: 111,
              unitCost: 40,
              subtotal: 111,
            ),
          ],
        ),
      );
      expect(saved.paidAmount, 100.0, reason: 'الإيراد الصافي بس');
      expect(saved.receivedAmount, 150.0, reason: 'المستلم فعليًا محفوظ');
      expect(saved.changeAmount, 50.0);
      final orders = await ds.getOrders();
      expect(
        orders.first.receivedAmount,
        150.0,
        reason: 'إعادة طباعة الإيصال من الفواتير تلاقي المستلم',
      );
      final pays = await db.query('payments');
      expect(
        (pays.first['amount'] as num).toDouble(),
        100.0,
        reason: 'الخزينة دخلها الصافي بس، الباقي مش إيراد',
      );
    });

    testWidgets('شاشة الإيصال والنص يعرضان الصافي والمستلم والباقي للعميل', (
      tester,
    ) async {
      bigSurface(tester);
      const order = PosOrder(
        id: 1,
        orderNumber: 'POS-B1',
        customerName: 'زائر',
        totalAmount: 111,
        totalCost: 40,
        discount: 11,
        paidAmount: 100,
        receivedAmount: 150,
        paymentMethod: 'نقدي',
        date: '2026-12-31',
        time: '12:00:00',
        items: [
          PosOrderItem(
            productId: 1,
            productName: 'ProteinB',
            quantity: 1,
            unitPrice: 111,
            unitCost: 40,
            subtotal: 111,
          ),
        ],
      );
      await openDialog(tester, PosReceiptDialog(order: order));
      expect(find.textContaining('المستلم'), findsWidgets);
      expect(find.textContaining('150.00'), findsWidgets);
      expect(find.textContaining('الباقي للعميل'), findsWidgets);
      expect(find.textContaining('50.00'), findsWidgets);
      final text = PosReceiptDialog.receiptPlainText(order, 'جيم', 'ج.م');
      expect(text, contains('الصافي المطلوب: 100.00'));
      expect(text, contains('المستلم: 150.00'));
      expect(text, contains('الباقي للعميل: 50.00'));
      expect(text, contains('طريقة الدفع: نقدي'));
    });
  });

  group('مخزون POS', () {
    ProductModel product({
      int? id,
      String name = 'صنف',
      String? barcode,
      double cost = 10,
      double sell = 25.5,
      int stock = 10,
      int alert = 2,
    }) => ProductModel(
      id: id,
      name: name,
      barcode: barcode,
      category: 'مشروبات',
      costPrice: cost,
      sellingPrice: sell,
      stockQuantity: stock,
      minStockAlert: alert,
      unit: 'قطعة',
      createdAt: DateTime.now().toIso8601String(),
    );

    test('تكرار الباركود يترفض برسالة عربية واضحة (إضافة وتعديل)', () async {
      final ds = PosLocalDataSourceImpl(database: db);
      await ds.addProduct(product(name: 'ProteinB', barcode: '111222'));
      expect(
        () => ds.addProduct(product(name: 'DummyB', barcode: '111222')),
        throwsA(
          predicate(
            (e) => e.toString().contains('الباركود مستخدم في صنف تاني'),
          ),
        ),
      );
      final other = await ds.addProduct(
        product(name: 'WaterB', barcode: '999'),
      );
      expect(
        () => ds.updateProduct(
          product(id: other, name: 'WaterB', barcode: '111222'),
        ),
        throwsA(
          predicate(
            (e) => e.toString().contains('الباركود مستخدم في صنف تاني'),
          ),
        ),
      );
      // نفس الصنف يحتفظ بباركوده عادي.
      final first = (await ds.getProducts()).firstWhere(
        (p) => p.name == 'ProteinB',
      );
      await ds.updateProduct(
        product(id: first.id, name: 'ProteinB', barcode: '111222', sell: 60),
      );
    });

    test('سعر بيع صفر وتنبيه مخزون سالب يترفضا في مصدر البيانات', () async {
      final ds = PosLocalDataSourceImpl(database: db);
      expect(
        () => ds.addProduct(product(sell: 0)),
        throwsA(
          predicate(
            (e) => e.toString().contains('سعر البيع لازم يكون أكبر من صفر'),
          ),
        ),
      );
      expect(
        () => ds.addProduct(product(alert: -1)),
        throwsA(
          predicate(
            (e) =>
                e.toString().contains('حد تنبيه النواقص مينفعش يبقى بالسالب'),
          ),
        ),
      );
    });

    testWidgets(
      'ديالوج الصنف: رسائل تحقق ظاهرة والديالوج يفضل مفتوح عند خطأ الحفظ',
      (tester) async {
        bigSurface(tester);
        String? saveError =
            'الباركود مستخدم في صنف تاني (ProteinB) — غيّر الباركود';
        var saveCalls = 0;
        await openDialog(
          tester,
          AddProductDialog(
            onSave: (p) async {
              saveCalls++;
              return saveError;
            },
          ),
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'اسم الصنف أو المكمل *'),
          'DummyB',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'سعر الشراء *'),
          '10',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'سعر البيع *'),
          '0',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'حد تنبيه النواقص'),
          '-1',
        );
        await tester.tap(find.text('إضافة الصنف'));
        await settleReal(tester);
        expect(saveCalls, 0, reason: 'بيع صفر وتنبيه سالب ما يوصلوش للحفظ');
        expect(find.textContaining('أكبر من صفر'), findsWidgets);
        expect(find.textContaining('بالسالب'), findsWidgets);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'سعر البيع *'),
          '25.50',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'حد تنبيه النواقص'),
          '2',
        );
        await tester.tap(find.text('إضافة الصنف'));
        await settleReal(tester);
        expect(saveCalls, 1);
        expect(
          find.textContaining('الباركود مستخدم في صنف تاني'),
          findsWidgets,
          reason: 'رسالة التكرار ظاهرة جوه الديالوج',
        );
        expect(
          find.byType(AddProductDialog),
          findsOneWidget,
          reason: 'الديالوج فضل مفتوح عشان يصلح الباركود',
        );
        saveError = null;
      },
    );

    test('هامش سالب إشارة واحدة وبالقرش', () {
      expect(PosMoney.signed(-10), '- 10.00');
      expect(PosMoney.signed(15.5), '+ 15.50');
      expect(PosMoney.signed(0), '0.00');
      expect(PosMoney.signed(-15.255), '- 15.26');
    });
  });

  group('حصص جماعية', () {
    Future<int> addClass({double price = 50, int capacity = 15}) =>
        db.insert('fitness_classes', {
          'title': 'Crossfit',
          'instructor': 'CoachB',
          'trainerName': 'CoachB',
          'dayOfWeek': 'السبت',
          'startTime': '10:00 ص',
          'endTime': '11:00 ص',
          'capacity': capacity,
          'maxCapacity': capacity,
          'room': 'صالة 1',
          'pricePerSession': price,
          'isActive': 1,
        });

    test(
      'إلغاء حجز مدفوع يرد المبلغ بنفس طريقة الدفع ولا يفضل إيراد',
      () async {
        final memberId = await addMember('MemberB1');
        final classId = await addClass();
        final svc = FitnessClassService(database: db);
        final booking = await svc.bookClass(
          classId: classId,
          memberId: memberId,
          memberName: 'MemberB1',
          bookingDate: '2026-12-31',
          paymentMethod: 'انستاباي',
        );
        var pays = await db.query('payments');
        expect(pays.length, 1);
        expect((pays.first['amount'] as num).toDouble(), 50.0);
        expect(pays.first['paymentMethod'], 'انستاباي');

        final refunded = await svc.cancelBooking(booking.id!);
        expect(refunded, 50.0);
        pays = await db.query('payments', orderBy: 'id ASC');
        expect(pays.length, 2);
        expect(
          (pays[1]['amount'] as num).toDouble(),
          -50.0,
          reason: 'قيد عكسي بنفس القيمة',
        );
        expect(
          pays[1]['paymentMethod'],
          'انستاباي',
          reason: 'الرد بنفس طريقة الدفع الأصلية',
        );
        expect(pays[1]['description'], contains('رد مبلغ'));
        final net = pays.fold<double>(
          0,
          (s, p) => s + (p['amount'] as num).toDouble(),
        );
        expect(net, 0.0, reason: 'مفيش إيراد صامت بعد الإلغاء');

        // إلغاء تاني ما يردش مرتين.
        final again = await svc.cancelBooking(booking.id!);
        expect(again, 0.0);
        expect((await db.query('payments')).length, 2);
      },
    );

    test('إلغاء حجز قديم (قيد بلا رقم حجز) يرد برضه', () async {
      final memberId = await addMember('MemberB1');
      final classId = await addClass();
      final bookingId = await db.insert('class_bookings', {
        'classId': classId,
        'memberId': memberId,
        'memberName': 'MemberB1',
        'bookingDate': '2026-12-31',
        'status': 'confirmed',
      });
      await db.insert('payments', {
        'memberId': memberId,
        'description': 'حصة جماعية: Crossfit',
        'amount': 50.0,
        'date': '2026-12-31',
        'paymentMethod': 'نقدي',
        'type': 'إيراد',
      });
      final refunded = await FitnessClassService(
        database: db,
      ).cancelBooking(bookingId);
      expect(refunded, 50.0);
      final pays = await db.query('payments', orderBy: 'id ASC');
      expect((pays[1]['amount'] as num).toDouble(), -50.0);
      expect(pays[1]['paymentMethod'], 'نقدي');
    });

    test('تكرار الحجز رسالته عربية نظيفة بلا Exception خام', () async {
      final memberId = await addMember('MemberB1');
      final classId = await addClass();
      final svc = FitnessClassService(database: db);
      await svc.bookClass(
        classId: classId,
        memberId: memberId,
        memberName: 'MemberB1',
        bookingDate: '2026-12-31',
        paymentMethod: 'نقدي',
      );
      Object? err;
      try {
        await svc.bookClass(
          classId: classId,
          memberId: memberId,
          memberName: 'MemberB1',
          bookingDate: '2026-12-31',
          paymentMethod: 'نقدي',
        );
      } catch (e) {
        err = e;
      }
      expect(err, isNotNull);
      final clean = FitnessClassService.cleanError(err!);
      expect(clean, contains('محجوز بالفعل'));
      expect(clean, isNot(contains('Exception')));
    });

    testWidgets('ديالوج الحجز يعرض سعر الحصة قبل التأكيد', (tester) async {
      bigSurface(tester);
      await tester.runAsync(() => addMember('MemberB1'));
      final fc = FitnessClass(
        id: 1,
        title: 'Crossfit',
        instructor: 'CoachB',
        dayOfWeek: 'السبت',
        startTime: '10:00 ص',
        endTime: '11:00 ص',
        capacity: 15,
        pricePerSession: 50,
      );
      await openDialog(
        tester,
        BookClassDialog(fitnessClass: fc, bookingDate: '2026-12-31'),
      );
      expect(find.textContaining('سعر الحصة'), findsWidgets);
      expect(find.textContaining('50.00'), findsWidgets);
    });

    testWidgets('تحقق إضافة حصة: فارغ وسعة صفر برسائل ظاهرة', (tester) async {
      bigSurface(tester);
      await openDialog(tester, const AddClassDialog());
      await tester.enterText(
        find.widgetWithText(TextFormField, 'الحد الأقصى *'),
        '0',
      );
      await tester.tap(find.text('حفظ وجدولة الحصة'));
      await settleReal(tester);
      expect(find.textContaining('اكتب اسم الحصة'), findsWidgets);
      expect(find.textContaining('السعة لازم تكون أكبر من صفر'), findsWidgets);
      expect(find.byType(AddClassDialog), findsOneWidget);
    });

    test('تعديل حصة يحفظ السعر، وحذف حصة فيها حجز مدفوع يترفض', () async {
      final memberId = await addMember('MemberB1');
      final classId = await addClass();
      final svc = FitnessClassService(database: db);
      await svc.updateClass(
        id: classId,
        title: 'Crossfit Pro',
        instructor: 'CoachB',
        dayOfWeek: 'الأحد',
        startTime: '12:00 م',
        endTime: '01:00 م',
        capacity: 10,
        room: 'صالة 1',
        pricePerSession: 75.25,
      );
      var row = (await db.query(
        'fitness_classes',
        where: 'id = ?',
        whereArgs: [classId],
      )).first;
      expect(row['title'], 'Crossfit Pro');
      expect((row['pricePerSession'] as num).toDouble(), 75.25);

      final booking = await svc.bookClass(
        classId: classId,
        memberId: memberId,
        memberName: 'MemberB1',
        bookingDate: '2026-12-31',
        paymentMethod: 'نقدي',
      );
      expect(
        () => svc.deleteClass(classId),
        throwsA(predicate((e) => e.toString().contains('حجوزات مدفوعة'))),
        reason: 'الحذف ما يمسحش فلوس ناس دفعت',
      );
      await svc.cancelBooking(booking.id!);
      await svc.deleteClass(classId);
      final left = await db.query(
        'fitness_classes',
        where: 'id = ?',
        whereArgs: [classId],
      );
      expect(left.isEmpty, isTrue, reason: 'بعد رد الفلوس الحذف يمشي');
    });

    testWidgets('كارت الحصة فيه تعديل وحذف', (tester) async {
      bigSurface(tester);
      await tester.runAsync(() => addClass());
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(1920, 1080),
        builder: (_, __) => const MaterialApp(home: ClassesPage()),
      ));
      await settleReal(tester);
      expect(find.byTooltip('تعديل الحصة'), findsOneWidget);
      expect(find.byTooltip('حذف الحصة'), findsOneWidget);
    });
  });

  group('PT', () {
    test('وسم الباقة يعكس العدد الفعلي حتى للسجلات القديمة', () {
      const sub = PtSubscription(
        memberId: 1,
        memberName: 'عضو',
        memberCode: '1001',
        trainerId: 1,
        trainerName: 'مدرب',
        packageType: '12 حصة',
        totalSessions: 10,
        completedSessions: 0,
        price: 1000.25,
        startDate: '2026-12-31',
        endDate: '2027-02-04',
        status: 'نشط',
      );
      expect(sub.displayPackageType, '10 حصة');
    });

    testWidgets('تخصيص 10 حصص من باقة 12 يتسجل وسمه 10 حصة', (tester) async {
      bigSurface(tester);
      await tester.runAsync(() => addMember('MemberB1'));
      PtSubscription? captured;
      await openDialog(
        tester,
        AddPtSubscriptionDialog(
          trainers: const [Trainer(id: 1, name: 'TrainerB')],
          onAdd: (s) => captured = s,
        ),
      );
      await tester.enterText(find.byType(TextFormField).first, '10');
      await tester.tap(find.text('تسجيل الباقة وتحصيل المبلغ'));
      await settleReal(tester);
      expect(captured, isNotNull);
      expect(captured!.totalSessions, 10);
      expect(
        captured!.packageType,
        '10 حصة',
        reason: 'الوسم ما يقولش 12 والفعلي 10',
      );
    });

    testWidgets('هاتف مدرب 123 يترفض برسالة واضحة', (tester) async {
      bigSurface(tester);
      var added = 0;
      await openDialog(tester, AddTrainerDialog(onAdd: (_) => added++));
      await tester.enterText(
        find.widgetWithText(TextFormField, 'مثال: كابتن محمود إبراهيم'),
        'TrainerB',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, '01xxxxxxxxx'),
        '123',
      );
      await tester.tap(find.text('حفظ المدرب'));
      await settleReal(tester);
      expect(added, 0);
      expect(find.textContaining('رقم هاتف صحيح'), findsWidgets);

      await tester.enterText(
        find.widgetWithText(TextFormField, '01xxxxxxxxx'),
        '01000000003',
      );
      await tester.tap(find.text('حفظ المدرب'));
      await settleReal(tester);
      expect(added, 1);
    });
  });
}

class _FakePosRepository implements PosRepository {
  PosOrder order = const PosOrder(
    id: 2,
    orderNumber: 'POS-261231-1240',
    memberId: 1,
    customerName: 'MemberB1',
    totalAmount: 60,
    totalCost: 40,
    paidAmount: 25,
    remainingAmount: 35,
    paymentMethod: 'محفظة',
    date: '2026-12-31',
    time: '00:46:31',
    items: [
      PosOrderItem(
        productId: 1,
        productName: 'ProteinB',
        quantity: 1,
        unitPrice: 60,
        unitCost: 40,
        subtotal: 60,
      ),
    ],
  );
  int collectCalls = 0;

  @override
  Future<Either<Failure, List<PosOrder>>> getOrders({
    String? date,
    String? query,
  }) async => Right([order]);

  @override
  Future<Either<Failure, PosOrder>> collectRemaining({
    required int orderId,
    required double amount,
    required String paymentMethod,
  }) async {
    collectCalls++;
    order = order.copyWith(
      paidAmount: order.paidAmount + amount,
      remainingAmount: order.remainingAmount - amount,
    );
    return Right(order);
  }

  @override
  Future<Either<Failure, List<Product>>> getProducts({
    String? query,
    String? category,
  }) async => const Right([]);

  @override
  Future<Either<Failure, PosMetrics>> getPosMetrics() async =>
      Right(PosMetrics.empty());

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
