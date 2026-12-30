import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/error/failures.dart';
import 'package:gym/features/pos/data/datasources/pos_local_data_source.dart';
import 'package:gym/features/pos/data/models/pos_order_item_model.dart';
import 'package:gym/features/pos/data/models/pos_order_model.dart';
import 'package:gym/features/pos/domain/entities/pos_metrics.dart';
import 'package:gym/features/pos/domain/pos_money.dart';
import 'package:gym/features/pos/domain/entities/pos_order.dart';
import 'package:gym/features/pos/domain/entities/product.dart';
import 'package:gym/features/pos/domain/repositories/pos_repository.dart';
import 'package:gym/features/pos/presentation/bloc/pos_bloc.dart';
import 'package:gym/features/pos/presentation/bloc/pos_event.dart';
import 'package:gym/core/services/gym_profile_service.dart';
import 'package:gym/features/pos/domain/entities/pos_order_item.dart';
import 'package:gym/features/pos/presentation/widgets/edit_pos_order_dialog.dart';
import 'package:gym/features/pos/presentation/widgets/pos_cart_widget.dart';
import 'package:gym/injection_container.dart';

/// عيبا فلوس POS (2026-12-31):
/// 1) تعديل الفاتورة كان يحوّلها مسددة بالكامل ويسجّل فرقًا وهميًا في
///    الخزينة ويعيد تسعير الأصناف بسعر اليوم.
/// 2) المدفوع الغلط/النص كان يتحول سدادًا كاملًا صامتًا، والباقي (change)
///    والمتبقي الجزئي لا يظهران ولا يُحصّلان.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('تعديل فاتورة POS — سعر وقت البيع وحالة السداد الحقيقية', () {
    late Directory tempDir;
    late Database db;
    late PosLocalDataSourceImpl repo;

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('pos_money_');
      DatabaseHelper.pathOverride =
          '${tempDir.path}${Platform.pathSeparator}gym_database.db';
      db = await DatabaseHelper.instance.database;
      await db.delete('pos_order_items');
      await db.delete('pos_orders');
      await db.delete('pos_products');
      await db.delete('payments');
      repo = PosLocalDataSourceImpl(database: db);
    });

    tearDown(() async {
      await DatabaseHelper.instance.close();
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    Future<int> addProduct({
      required String name,
      required double cost,
      required double price,
      required int stock,
    }) {
      return db.insert('pos_products', {
        'barcode': name,
        'name': name,
        'category': 'مشروبات',
        'costPrice': cost,
        'sellingPrice': price,
        'stockQuantity': stock,
        'minStockAlert': 1,
        'unit': 'قطعة',
        'createdAt': DateTime.now().toIso8601String(),
      });
    }

    PosOrderModel order({
      required String number,
      required int productId,
      required String name,
      required int qty,
      required double price,
      required double cost,
      double discount = 0,
      required double paid,
    }) {
      return PosOrderModel(
        orderNumber: number,
        customerName: 'عميل',
        totalAmount: qty * price,
        totalCost: qty * cost,
        discount: discount,
        paidAmount: paid,
        date: '2026-01-01',
        time: '12:00:00',
        items: [
          PosOrderItemModel(
            productId: productId,
            productName: name,
            quantity: qty,
            unitPrice: price,
            unitCost: cost,
            subtotal: qty * price,
          ),
        ],
      );
    }

    test('التعديل لا يعيد تسعير الصنف بسعر اليوم ولا يخترع سدادًا', () async {
      final p = await addProduct(name: 'مياه', cost: 4, price: 7, stock: 10);
      final saved = await repo.createOrder(order(
        number: 'POS-M1',
        productId: p,
        name: 'مياه',
        qty: 1,
        price: 7,
        cost: 4,
        paid: 7,
      ));

      // سعر الصنف اتغيّر بعد البيع.
      await db.update('pos_products', {'sellingPrice': 10.0, 'costPrice': 6.0},
          where: 'id = ?', whereArgs: [p]);

      // تعديل: الكمية بقت 2. الحوار القديم كان يبعت paidAmount = الإجمالي.
      final updated = await repo.updateOrder(saved.copyWith(
        totalAmount: 14,
        paidAmount: 14,
        items: [
          PosOrderItemModel(
            productId: p,
            productName: 'مياه',
            quantity: 2,
            unitPrice: 7,
            unitCost: 4,
            subtotal: 14,
          ),
        ],
      ));

      // سعر وقت البيع (7) مش سعر النهاردة (10): الإجمالي 14 مش 20.
      expect(updated.totalAmount, closeTo(14, 0.001));
      expect(updated.items.first.unitPrice, closeTo(7, 0.001));
      expect(updated.items.first.unitCost, closeTo(4, 0.001));
      // العميل دفع 7 بس؛ الزيادة دين عليه مش سداد وهمي.
      expect(updated.paidAmount, closeTo(7, 0.001));
      expect(updated.remainingAmount, closeTo(7, 0.001));
      // الخزينة: قيد البيع الأصلي بس، مفيش فرق وهمي.
      final payments = await db.query('payments');
      expect(payments.length, 1);
      expect((payments.first['amount'] as num).toDouble(), closeTo(7, 0.001));
      final stock = await db.query('pos_products', where: 'id = ?', whereArgs: [p]);
      expect((stock.first['stockQuantity'] as num).toInt(), 8);
    });

    test('فاتورة جزئية بخصم: التعديل يحافظ على المدفوع والمتبقي', () async {
      final p = await addProduct(name: 'بروتين', cost: 20, price: 50, stock: 10);
      final saved = await repo.createOrder(order(
        number: 'POS-M2',
        productId: p,
        name: 'بروتين',
        qty: 2,
        price: 50,
        cost: 20,
        discount: 10,
        paid: 50,
      ));
      expect(saved.remainingAmount, closeTo(40, 0.001)); // صافي 90، دفع 50

      final updated = await repo.updateOrder(saved.copyWith(
        totalAmount: 150,
        paidAmount: 150, // سلوك الحوار القديم
        items: [
          PosOrderItemModel(
            productId: p,
            productName: 'بروتين',
            quantity: 3,
            unitPrice: 50,
            unitCost: 20,
            subtotal: 150,
          ),
        ],
      ));

      // صافي جديد 140، المدفوع الحقيقي لسه 50، المتبقي 90.
      expect(updated.paidAmount, closeTo(50, 0.001));
      expect(updated.remainingAmount, closeTo(90, 0.001));
      final payments = await db.query('payments');
      expect(payments.length, 1);
      expect((payments.first['amount'] as num).toDouble(), closeTo(50, 0.001));
    });

    test('تعديل يقلّل الصافي عن المدفوع: رد حقيقي مسجل في الخزينة', () async {
      final p = await addProduct(name: 'عصير', cost: 20, price: 50, stock: 10);
      final saved = await repo.createOrder(order(
        number: 'POS-M3',
        productId: p,
        name: 'عصير',
        qty: 2,
        price: 50,
        cost: 20,
        discount: 10,
        paid: 90,
      ));

      final updated = await repo.updateOrder(saved.copyWith(
        totalAmount: 50,
        paidAmount: 50,
        items: [
          PosOrderItemModel(
            productId: p,
            productName: 'عصير',
            quantity: 1,
            unitPrice: 50,
            unitCost: 20,
            subtotal: 50,
          ),
        ],
      ));

      // صافي 40 بعد الخصم، كان دافع 90 → يرجع له 50.
      expect(updated.paidAmount, closeTo(40, 0.001));
      expect(updated.remainingAmount, closeTo(0, 0.001));
      final payments = await db.query('payments', orderBy: 'id ASC');
      expect(payments.length, 2);
      expect((payments.last['amount'] as num).toDouble(), closeTo(-50, 0.001));
    });

    test('تحصيل الباقي: جزئي ثم كامل، والزيادة تترفض', () async {
      final p = await addProduct(name: 'شيك', cost: 20, price: 50, stock: 10);
      final saved = await repo.createOrder(order(
        number: 'POS-M5',
        productId: p,
        name: 'شيك',
        qty: 2,
        price: 50,
        cost: 20,
        discount: 10,
        paid: 50.25,
      ));
      expect(saved.remainingAmount, closeTo(39.75, 0.001));

      // تحصيل أكتر من الباقي يترفض.
      expect(
        () => repo.collectRemaining(
            orderId: saved.id!, amount: 40, paymentMethod: 'نقدي'),
        throwsA(anything),
      );

      final afterPart = await repo.collectRemaining(
          orderId: saved.id!, amount: 20, paymentMethod: 'محفظة');
      expect(afterPart.paidAmount, closeTo(70.25, 0.001));
      expect(afterPart.remainingAmount, closeTo(19.75, 0.001));

      final afterFull = await repo.collectRemaining(
          orderId: saved.id!, amount: 19.75, paymentMethod: 'نقدي');
      expect(afterFull.paidAmount, closeTo(90, 0.001));
      expect(afterFull.remainingAmount, closeTo(0, 0.001));

      // الخزينة: بيع 50.25 + تحصيل 20 + تحصيل 19.75 = الصافي 90 بالقرش.
      final payments = await db.query('payments', orderBy: 'id ASC');
      expect(payments.length, 3);
      final total = payments.fold<double>(
          0, (sum, row) => sum + (row['amount'] as num).toDouble());
      expect(total, closeTo(90, 0.001));
      expect('${payments[1]['description']}', contains('تحصيل باقي'));
      expect(payments[1]['paymentMethod'], 'محفظة');

      // مفيش تحصيل بعد السداد الكامل.
      expect(
        () => repo.collectRemaining(
            orderId: saved.id!, amount: 1, paymentMethod: 'نقدي'),
        throwsA(anything),
      );
    });

    test('بيع آجل بالكامل: مفيش قيد خزينة بصفر، والدين قابل للتحصيل', () async {
      final p = await addProduct(name: 'بار', cost: 10, price: 25, stock: 5);
      final saved = await repo.createOrder(order(
        number: 'POS-M6',
        productId: p,
        name: 'بار',
        qty: 1,
        price: 25,
        cost: 10,
        paid: 0,
      ));
      expect(saved.remainingAmount, closeTo(25, 0.001));
      expect((await db.query('payments')).length, 0);
      final collected = await repo.collectRemaining(
          orderId: saved.id!, amount: 25, paymentMethod: 'نقدي');
      expect(collected.remainingAmount, closeTo(0, 0.001));
      expect((await db.query('payments')).length, 1);
    });

    test('مدفوع سالب في بيع جديد يُرفض ولا يلمس مخزون ولا خزينة', () async {
      final p = await addProduct(name: 'قهوة', cost: 10, price: 25, stock: 5);
      expect(
        () => repo.createOrder(order(
          number: 'POS-M4',
          productId: p,
          name: 'قهوة',
          qty: 1,
          price: 25,
          cost: 10,
          paid: -5,
        )),
        throwsA(anything),
      );
      expect((await db.query('pos_orders')).length, 0);
      expect((await db.query('payments')).length, 0);
      final stock = await db.query('pos_products', where: 'id = ?', whereArgs: [p]);
      expect((stock.first['stockQuantity'] as num).toInt(), 5);
    });
  });

  group('إدخال الكاشير — نص غلط يترفض، عربي وفاصلة يتفهموا', () {
    test('نص وحروف تترفض برسالة', () {
      expect(PosMoney.parse('abc').error, isNotNull);
      expect(PosMoney.parse('12a').error, isNotNull);
      expect(PosMoney.parse('-50').error, isNotNull);
      expect(PosMoney.parse('1.2.3').error, isNotNull);
    });

    test('أكتر من قرشين يترفض بدل التقريب الصامت', () {
      expect(PosMoney.parse('10.505').error, isNotNull);
    });

    test('فارغ يفضل فارغ (معناه معلن في الواجهة)', () {
      expect(PosMoney.parse('  ').isEmpty, isTrue);
    });

    test('أرقام عربية وفاصلة عشرية', () {
      expect(PosMoney.parse('٣٠٠٫٥٠').value, closeTo(300.50, 0.001));
      expect(PosMoney.parse('300,50').value, closeTo(300.50, 0.001));
      expect(PosMoney.parse('150').value, closeTo(150, 0.001));
      expect(PosMoney.parse('150.5').value, closeTo(150.50, 0.001));
    });
  });

  group('دفع POS — رفض الغلط وإظهار الباقي والمتبقي', () {
    late _FakePosRepository fake;
    late PosBloc bloc;

    setUp(() async {
      fake = _FakePosRepository();
      bloc = PosBloc(posRepository: fake);
      bloc.add(AddToCart(Product(
        id: 1,
        name: 'صنف',
        category: 'عام',
        costPrice: 40,
        sellingPrice: 100,
        stockQuantity: 10,
        createdAt: '2026-01-01',
      )));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });

    tearDown(() => bloc.close());

    Future<void> checkout(double? paid, {String method = 'نقدي'}) async {
      bloc.add(CheckoutOrder(paymentMethod: method, paidAmount: paid));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }

    test('مدفوع سالب يترفض ولا يتعمل بيع', () async {
      await checkout(-5);
      expect(fake.created, isEmpty);
      expect(bloc.state.errorMessage, isNotNull);
      expect(bloc.state.cartItems, isNotEmpty); // السلة زي ما هي
    });

    test('مدفوع NaN يترفض ولا يتعمل بيع', () async {
      await checkout(double.nan);
      expect(fake.created, isEmpty);
      expect(bloc.state.errorMessage, isNotNull);
    });

    test('دفع أكتر من الصافي نقدي: الباقي يظهر للكاشير', () async {
      await checkout(150);
      expect(fake.created.length, 1);
      expect(bloc.state.successMessage, contains('الباقي'));
      expect(bloc.state.successMessage, contains('50'));
    });

    test('دفع جزئي: المتبقي يظهر للكاشير', () async {
      await checkout(40);
      expect(fake.created.length, 1);
      expect(bloc.state.successMessage, contains('60'));
    });

    test('دفع أكتر من الصافي بالمحفظة يترفض (مفيش باقي يرجع)', () async {
      await checkout(150, method: 'محفظة');
      expect(fake.created, isEmpty);
      expect(bloc.state.errorMessage, isNotNull);
    });
  });

  group('واجهة الكاشير — الباقي والمتبقي ظاهرين، والنص يترفض', () {
    late _FakePosRepository fake;
    late PosBloc bloc;

    setUpAll(() async {
      // خط Cairo الحقيقي واتجاه RTL عشان الأحجام تبقى زي البرنامج فعلًا.
      final loader = FontLoader('Cairo');
      for (final a in [
        'assets/fonts/Cairo_regular.ttf',
        'assets/fonts/Cairo_600.ttf',
        'assets/fonts/Cairo_700.ttf',
      ]) {
        loader.addFont(rootBundle.load(a));
      }
      await loader.load();
      final memDb = await databaseFactoryFfi
          .openDatabase(sqflite.inMemoryDatabasePath);
      await memDb.execute(
          'CREATE TABLE gym_profile (id INTEGER PRIMARY KEY, gymName TEXT, phone TEXT, address TEXT, slogan TEXT, currency TEXT)');
      await memDb.execute(
          'CREATE TABLE pos_products (id INTEGER PRIMARY KEY, name TEXT, barcode TEXT, sellingPrice REAL, costPrice REAL, stockQuantity INTEGER)');
      await memDb.insert('pos_products', {
        'id': 1,
        'name': 'صنف',
        'barcode': 'X1',
        'sellingPrice': 100.0,
        'costPrice': 40.0,
        'stockQuantity': 10,
      });
      if (!sl.isRegistered<sqflite.Database>()) {
        sl.registerSingleton<sqflite.Database>(memDb);
      }
      if (!sl.isRegistered<GymProfileService>()) {
        sl.registerSingleton<GymProfileService>(
            GymProfileService(database: memDb));
      }
    });

    setUp(() async {
      fake = _FakePosRepository();
      bloc = PosBloc(posRepository: fake);
      bloc.add(AddToCart(Product(
        id: 1,
        name: 'صنف',
        category: 'عام',
        costPrice: 40,
        sellingPrice: 100,
        stockQuantity: 10,
        createdAt: '2026-01-01',
      )));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });

    tearDown(() => bloc.close());

    Future<void> pumpCart(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(fontFamily: 'Cairo'),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: Scaffold(
          body: BlocProvider<PosBloc>.value(
            value: bloc,
            child: PosCartWidget(onPrintCheckout: () {}),
          ),
        ),
      ));
      await tester.pump();
    }

    Finder paidField() => find.byType(TextField).first;

    testWidgets('فارغ معلن، وأكتر من الصافي يظهر الباقي', (tester) async {
      await pumpCart(tester);
      expect(find.textContaining('دفع الصافي كله'), findsWidgets);

      await tester.enterText(paidField(), '150');
      await tester.pump();
      expect(find.textContaining('الباقي للعميل: 50.00'), findsOneWidget);
    });

    testWidgets('دفع جزئي يظهر المتبقي كدين', (tester) async {
      await pumpCart(tester);
      await tester.enterText(paidField(), '40');
      await tester.pump();
      expect(find.textContaining('باقي عليه 60.00'), findsOneWidget);
    });

    testWidgets('نص غلط: رسالة وزر البيع مقفول', (tester) async {
      await pumpCart(tester);
      await tester.enterText(paidField(), 'abc');
      await tester.pump();
      expect(find.textContaining('المبلغ مش مظبوط'), findsOneWidget);
      final button = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'دفع سريع ⚡'));
      expect(button.onPressed, isNull);
      expect(fake.created, isEmpty);
    });

    testWidgets('حوار التعديل يعرض الباقي والتحصيل بتعليم الكاشير',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      ({PosOrder order, bool collectDifference})? result;
      final order = PosOrder(
        id: 7,
        orderNumber: 'POS-W1',
        customerName: 'عميل',
        totalAmount: 100,
        totalCost: 40,
        paidAmount: 40,
        remainingAmount: 60,
        date: '2026-01-01',
        time: '12:00:00',
        items: const [
          PosOrderItem(
            productId: 1,
            productName: 'صنف',
            quantity: 1,
            unitPrice: 100,
            unitCost: 40,
            subtotal: 100,
          ),
        ],
      );
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(fontFamily: 'Cairo'),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await EditPosOrderDialog.show(context, order);
              },
              child: const Text('افتح'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('افتح'));
      await tester.pump();
      // تحميل المنتجات من قاعدة البيانات عملية حقيقية بره زمن التيست الوهمي.
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump();

      expect(find.textContaining('العميل عليه باقي 60.00'), findsOneWidget);
      expect(find.textContaining('العميل دفع قبل كده'), findsOneWidget);

      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      await tester.tap(find.text('حفظ التعديل وتسوية المخزون'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(result, isNotNull);
      expect(result!.collectDifference, isTrue);
      // المدفوع ما اتغيّرش من الحوار نفسه.
      expect(result!.order.paidAmount, closeTo(40, 0.001));
    });
  });
}

class _FakePosRepository implements PosRepository {
  final List<PosOrder> created = [];

  @override
  Future<Either<Failure, PosOrder>> createOrder(PosOrder order) async {
    created.add(order);
    final net = order.totalAmount - order.discount;
    final paid = order.paidAmount > net ? net : order.paidAmount;
    return Right(order.copyWith(
      id: 1,
      paidAmount: paid,
      remainingAmount: net - paid,
    ));
  }

  @override
  Future<Either<Failure, List<Product>>> getProducts(
          {String? query, String? category}) async =>
      const Right([]);

  @override
  Future<Either<Failure, List<PosOrder>>> getOrders(
          {String? date, String? query}) async =>
      const Right([]);

  @override
  Future<Either<Failure, PosMetrics>> getPosMetrics() async =>
      Right(PosMetrics.empty());

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}