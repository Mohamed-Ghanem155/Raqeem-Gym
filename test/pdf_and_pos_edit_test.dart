import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/services/pdf_export_service.dart';
import 'package:gym/core/utils/arabic_text.dart';
import 'package:gym/features/pos/data/datasources/pos_local_data_source.dart';
import 'package:gym/features/pos/data/models/pos_order_item_model.dart';
import 'package:gym/features/pos/data/models/pos_order_model.dart';

/// اختبارات: تشكيل الحروف العربية، توليد PDF، وتعديل فاتورة POS.
void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    await initializeDateFormatting('ar_AE', null);
    await initializeDateFormatting('ar', null);
    databaseFactory = databaseFactoryFfi;
  });

  group('تشكيل الحروف العربية', () {
    test('يحوّل الحروف إلى أشكالها السياقية', () {
      // "محمد" → م ح م د (حرفان متوسّطان)
      final shaped = ArabicText.shape('محمد');
      expect(shaped.codeUnits, isNot(equals('محمد'.codeUnits)));
      expect(shaped.runes.length, 4);

      // الألف لا تتصل بما بعدها
      final alif = ArabicText.shape('أحمد');
      expect(alif.runes.length, 4);

      // النص المختلط (عربي + أرقام) يبقى صحيح الطول
      final mixed = ArabicText.shape('عضو 1234');
      expect(mixed.runes.length, 8);

      // النص الفارغ
      expect(ArabicText.shape(''), '');
    });

    test('يكشف وجود الحروف العربية', () {
      expect(ArabicText.containsArabic('مرحبا'), isTrue);
      expect(ArabicText.containsArabic('Hello 123'), isFalse);
    });
  });

  group('توليد PDF', () {
    test('ينشئ ملف PDF صالح بالعربية', () async {
      final service = PdfExportService(
        gymName: 'MG-Raqeem Gym',
        gymAddress: 'القاهرة',
        gymPhone: '01000000000',
        slogan: 'نظام الإدارة الرياضية الذكي',
        currency: 'ج.م',
      );

      final bytes = await service.buildFinancialReportPdf(
        startDate: '2026-01-01',
        endDate: '2026-01-31',
        totalIncome: 15000,
        totalExpenses: 6000,
        netProfit: 9000,
        activeMembers: 42,
        expiredMembers: 7,
        dailyFinancials: [
          {'date': '2026-01-01', 'income': 500.0, 'expense': 100.0},
          {'date': '2026-01-02', 'income': 700.0, 'expense': 200.0},
        ],
        peakDays: {'السبت': 25},
        timeSlots: {'06:00 - 12:00': 10},
        subscriptionDistribution: {'شهر': 30, '3 شهور': 12},
      );

      expect(bytes, isNotEmpty);
      expect(bytes.length, greaterThan(1000));

      // ترويسة PDF صحيحة
      final header = String.fromCharCodes(bytes.take(5));
      expect(header, '%PDF-');

      // الملف يحتوي على نص الجيم (مضغوط، لكن نتحقق من وجود بنية PDF صحيحة)
      final dir = Directory.systemTemp.createTempSync('pdf_test_');
      final file = File('${dir.path}${Platform.pathSeparator}report.pdf');
      await file.writeAsBytes(bytes);
      expect(file.existsSync(), isTrue);
      expect(file.lengthSync(), greaterThan(1000));
      dir.deleteSync(recursive: true);
    });

    test('ينشئ كشف أعضاء PDF', () async {
      final service = PdfExportService(
        gymName: 'MG-Raqeem Gym',
        gymAddress: 'القاهرة',
        gymPhone: '01000000000',
        slogan: 'نظام الإدارة الرياضية الذكي',
        currency: 'ج.م',
      );

      final bytes = await service.buildMembersReportPdf(
        members: [
          {
            'code': '1001',
            'name': 'أحمد محمد',
            'phone': '01000000001',
            'subscriptionType': 'شهر',
            'endDate': '2026-12-31',
            'status': 'نشط',
          },
        ],
      );
      expect(bytes.length, greaterThan(800));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });
  });

  group('تعديل فاتورة POS', () {
    late Directory tempDir;
    late Database db;

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('pos_edit_');
      DatabaseHelper.pathOverride = '${tempDir.path}${Platform.pathSeparator}gym_database.db';
      db = await DatabaseHelper.instance.database;
      await db.delete('pos_order_items');
      await db.delete('pos_orders');
      await db.delete('pos_products');
      await db.delete('payments');
    });

    tearDown(() async {
      await DatabaseHelper.instance.close();
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    test('التعديل يحدّث الأصناف ويسوّي المخزون والخزينة', () async {
      final p1 = await db.insert('pos_products', {
        'barcode': 'A1',
        'name': 'مياه',
        'category': 'مشروبات',
        'costPrice': 4.0,
        'sellingPrice': 7.0,
        'stockQuantity': 10,
        'minStockAlert': 2,
        'unit': 'زجاجة',
        'createdAt': DateTime.now().toIso8601String(),
      });
      final p2 = await db.insert('pos_products', {
        'barcode': 'A2',
        'name': 'سكوبر',
        'category': 'مكملات',
        'costPrice': 20.0,
        'sellingPrice': 30.0,
        'stockQuantity': 5,
        'minStockAlert': 1,
        'unit': 'سكوبر',
        'createdAt': DateTime.now().toIso8601String(),
      });

      final repo = PosLocalDataSourceImpl(database: db);
      final order = PosOrderModel(
        orderNumber: 'POS-EDIT-1',
        customerName: 'عميل',
        totalAmount: 14.0,
        totalCost: 8.0,
        paidAmount: 14.0,
        date: '2026-01-01',
        time: '12:00:00',
        items: [
          PosOrderItemModel(
            productId: p1,
            productName: 'مياه',
            quantity: 2,
            unitPrice: 7.0,
            unitCost: 4.0,
            subtotal: 14.0,
          ),
        ],
      );

      final saved = await repo.createOrder(order);
      expect(saved.id, isNotNull);

      // التعديل: استبدال مية 2 بصنف آخر + إضافة
      final updated = await repo.updateOrder(
        saved.copyWith(
          totalAmount: 30.0,
          totalCost: 20.0,
          paidAmount: 30.0,
          items: [
            PosOrderItemModel(
              productId: p2,
              productName: 'سكوبر',
              quantity: 1,
              unitPrice: 30.0,
              unitCost: 20.0,
              subtotal: 30.0,
            ),
          ],
        ),
      );
      expect(updated.items.length, 1);
      expect(updated.items.first.productId, p2);

      // المخزون:عاد 2 مياه + نقص سكوبر واحد
      final waters = await db.query('pos_products', where: 'id = ?', whereArgs: [p1]);
      final scoops = await db.query('pos_products', where: 'id = ?', whereArgs: [p2]);
      expect((waters.first['stockQuantity'] as num).toInt(), 10);
      expect((scoops.first['stockQuantity'] as num).toInt(), 4);

      // الخزينة: مفيش قيد فرق وهمي — العميل دفع 14 بس، والزيادة (16)
      // باقي دين على الفاتورة يتحصّل صراحة لما يتقبض (2026-12-31).
      expect(updated.paidAmount, closeTo(14.0, 0.001));
      expect(updated.remainingAmount, closeTo(16.0, 0.001));
      final payments = await db.query('payments');
      expect(payments.length, 1);
      expect((payments.first['amount'] as num).toDouble(), closeTo(14.0, 0.001));

      // عدد الأصناف في القاعدة
      final items = await db.query('pos_order_items');
      expect(items.length, 1);
      expect((items.first['productId'] as num).toInt(), p2);
    });

    test('لا يمكن تعديل فاتورة ملغاة', () async {
      final p1 = await db.insert('pos_products', {
        'barcode': 'B1',
        'name': 'مياه',
        'category': 'مشروبات',
        'costPrice': 4.0,
        'sellingPrice': 7.0,
        'stockQuantity': 10,
        'minStockAlert': 2,
        'unit': 'زجاجة',
        'createdAt': DateTime.now().toIso8601String(),
      });

      final repo = PosLocalDataSourceImpl(database: db);
      final saved = await repo.createOrder(PosOrderModel(
        orderNumber: 'POS-EDIT-2',
        customerName: 'عميل',
        totalAmount: 7.0,
        totalCost: 4.0,
        paidAmount: 7.0,
        date: '2026-01-01',
        time: '12:00:00',
        items: [
          PosOrderItemModel(
            productId: p1,
            productName: 'مياه',
            quantity: 1,
            unitPrice: 7.0,
            unitCost: 4.0,
            subtotal: 7.0,
          ),
        ],
      ));

      await repo.voidOrder(saved.id!, reason: 'اختبار');
      expect(
        () => repo.updateOrder(saved.copyWith(totalAmount: 14.0, paidAmount: 14.0)),
        throwsA(anything),
      );
    });
  });
}
