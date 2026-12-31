import 'package:sqflite/sqflite.dart';
import '../../../../core/services/audit_log_service.dart';
import '../../../../core/services/branch_scope_service.dart';
import '../../domain/entities/pos_metrics.dart';
import '../../domain/entities/pos_order.dart';
import '../../domain/pos_money.dart';
import '../../domain/entities/pos_order_item.dart';
import '../models/product_model.dart';
import '../models/pos_order_model.dart';
import '../models/pos_order_item_model.dart';

abstract class PosLocalDataSource {
  Future<List<ProductModel>> getProducts({String? query, String? category});
  Future<ProductModel?> getProductByBarcode(String barcode);
  Future<int> addProduct(ProductModel product);
  Future<void> updateProduct(ProductModel product);
  Future<void> deleteProduct(int productId);
  Future<void> restockProduct({
    required int productId,
    required int addedQuantity,
    required double totalCost,
    required bool deductFromTreasury,
  });
  Future<PosOrderModel> createOrder(PosOrderModel order);
  Future<PosOrderModel> updateOrder(PosOrder order);

  /// تحصيل (جزء من) باقي فاتورة: قيد خزينة حقيقي بمبلغ اتقبض فعلًا.
  Future<PosOrderModel> collectRemaining({
    required int orderId,
    required double amount,
    required String paymentMethod,
  });
  Future<void> voidOrder(int orderId, {String? reason});
  Future<List<PosOrderModel>> getOrders({String? date, String? query});
  Future<PosMetrics> getPosMetrics();
}

class PosLocalDataSourceImpl implements PosLocalDataSource {
  final Database database;

  PosLocalDataSourceImpl({required this.database});

  bool _receivedColumnReady = false;

  /// عمود «المستلم فعليًا» على فواتير POS (لإيصال يعرض المستلم والباقي
  /// للعميل حتى عند إعادة الطباعة). بيتنشأ هنا من غير لمس مخطط القاعدة
  /// العام، والفواتير القديمة بتفضل null = المستلم هو المدفوع المسجل.
  Future<void> _ensureReceivedColumn() async {
    if (_receivedColumnReady) return;
    final cols = await database.rawQuery('PRAGMA table_info(pos_orders)');
    final has = cols.any((c) => c['name'] == 'receivedAmount');
    if (!has) {
      await database
          .execute('ALTER TABLE pos_orders ADD COLUMN receivedAmount REAL');
    }
    _receivedColumnReady = true;
  }

  /// تحقق الصنف قبل الحفظ: بيع أكبر من صفر، تنبيه نواقص مش سالب،
  /// وباركود مش مستخدم في صنف تاني — برسائل عربية واضحة، مش رفض صامت.
  Future<void> _validateProduct(ProductModel product) async {
    if (product.name.trim().isEmpty) {
      throw Exception('اكتب اسم الصنف');
    }
    if (!product.sellingPrice.isFinite || product.sellingPrice <= 0) {
      throw Exception('سعر البيع لازم يكون أكبر من صفر');
    }
    if (!product.costPrice.isFinite || product.costPrice < 0) {
      throw Exception('سعر التكلفة مينفعش يبقى بالسالب');
    }
    if (product.stockQuantity < 0) {
      throw Exception('الكمية مينفعش تبقى بالسالب');
    }
    if (product.minStockAlert < 0) {
      throw Exception('حد تنبيه النواقص مينفعش يبقى بالسالب — اكتبه صفر أو أكثر');
    }
    final barcode = product.barcode?.trim() ?? '';
    if (barcode.isNotEmpty) {
      final rows = await database.query(
        'pos_products',
        columns: ['id', 'name'],
        where: product.id == null
            ? 'barcode = ?'
            : 'barcode = ? AND id != ?',
        whereArgs:
            product.id == null ? [barcode] : [barcode, product.id],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        throw Exception(
            'الباركود مستخدم في صنف تاني (${rows.first['name']}) — غيّر الباركود');
      }
    }
  }

  @override
  Future<List<ProductModel>> getProducts({String? query, String? category}) async {
    String whereClause = '';
    List<dynamic> whereArgs = [];

    final conditions = <String>[];
    final branchId = await BranchScopeService(database: database).activeBranchId();
    if (branchId != null) {
      conditions.add('(branchId IS NULL OR branchId = ?)');
      whereArgs.add(branchId);
    }
    if (query != null && query.trim().isNotEmpty) {
      conditions.add('(name LIKE ? OR barcode LIKE ?)');
      whereArgs.add('%${query.trim()}%');
      whereArgs.add('%${query.trim()}%');
    }

    if (category != null && category.trim().isNotEmpty && category != 'الكل') {
      conditions.add('category = ?');
      whereArgs.add(category.trim());
    }

    if (conditions.isNotEmpty) {
      whereClause = conditions.join(' AND ');
    }

    final List<Map<String, dynamic>> maps = await database.query(
      'pos_products',
      where: whereClause.isNotEmpty ? whereClause : null,
      whereArgs: whereArgs.isNotEmpty ? whereArgs : null,
      orderBy: 'name ASC',
    );

    return maps.map((map) => ProductModel.fromMap(map)).toList();
  }

  @override
  Future<ProductModel?> getProductByBarcode(String barcode) async {
    final branchId = await BranchScopeService(database: database).activeBranchId();
    final List<Map<String, dynamic>> maps = await database.query(
      'pos_products',
      where: branchId == null ? 'barcode = ?' : 'barcode = ? AND (branchId IS NULL OR branchId = ?)',
      whereArgs: branchId == null ? [barcode.trim()] : [barcode.trim(), branchId],
      limit: 1,
    );

    if (maps.isNotEmpty) {
      return ProductModel.fromMap(maps.first);
    }
    return null;
  }

  @override
  Future<int> addProduct(ProductModel product) async {
    await _validateProduct(product);
    final map = product.toMap();
    if (map['branchId'] == null) {
      map['branchId'] =
          await BranchScopeService(database: database).activeBranchId();
    }
    return await database.insert('pos_products', map);
  }

  @override
  Future<void> updateProduct(ProductModel product) async {
    if (product.id == null) return;
    await _validateProduct(product);
    final map = product.toMap()..remove('branchId'); // الفرع ثابت بعد الإنشاء
    await database.update(
      'pos_products',
      map,
      where: 'id = ?',
      whereArgs: [product.id],
    );
  }

  @override
  Future<void> deleteProduct(int productId) async {
    await database.delete(
      'pos_products',
      where: 'id = ?',
      whereArgs: [productId],
    );
  }

  @override
  Future<void> restockProduct({
    required int productId,
    required int addedQuantity,
    required double totalCost,
    required bool deductFromTreasury,
  }) async {
    final branchId = await BranchScopeService(database: database).activeBranchId();
    await database.transaction((txn) async {
      // 1. Get current product
      final res = await txn.query(
        'pos_products',
        where: branchId == null ? 'id = ?' : 'id = ? AND (branchId IS NULL OR branchId = ?)',
        whereArgs: branchId == null ? [productId] : [productId, branchId],
        limit: 1,
      );
      if (res.isEmpty) return;
      final currentProduct = ProductModel.fromMap(res.first);
      final newQuantity = currentProduct.stockQuantity + addedQuantity;

      // 2. Update stock
      await txn.update(
        'pos_products',
        {'stockQuantity': newQuantity},
        where: 'id = ?',
        whereArgs: [productId],
      );

      // 3. Deduct from treasury if requested
      if (deductFromTreasury && totalCost > 0) {
        final nowStr = DateTime.now().toIso8601String().substring(0, 10);
        await txn.insert('payments', {
          'memberId': null,
          'description': 'توريد مخزون بوفيه: ${currentProduct.name} (كمية: $addedQuantity ${currentProduct.unit})',
          'amount': totalCost,
          'date': nowStr,
          'createdAt': DateTime.now().toIso8601String(),
          'paymentMethod': 'نقدي',
          'type': 'مصروف',
        });
      }
    });
  }

  @override
  Future<PosOrderModel> createOrder(PosOrderModel order) async {
    // المدفوع الغلط يترفض صراحة — مفيش قصّ صامت لصفر ولا سداد وهمي.
    if (!order.paidAmount.isFinite || order.paidAmount < 0) {
      throw Exception('المبلغ المدفوع مش مظبوط — اكتبه رقم صح');
    }
    if (!PosMoney.isExact(order.paidAmount)) {
      throw Exception('اكتب المبلغ المدفوع بالقرش بس — خانتين بعد العلامة بالكتير');
    }
    if (!order.discount.isFinite || order.discount < 0) {
      throw Exception('قيمة الخصم مش مظبوطة');
    }
    await _ensureReceivedColumn();
    // يُحلّ الفرع قبل فتح المعاملة — أي استعلام على database أثناء transaction يُقفل الاتصال.
    final activeBranchId =
        await BranchScopeService(database: database).activeBranchId();
    return await database.transaction((txn) async {
      // 0. إعادة حساب كل المبالغ من أسعار قاعدة البيانات — لا نثق في قيم الواجهة.
      final checkedItems = <PosOrderItem>[];
      double recalculatedSubtotal = 0.0;
      double recalculatedCost = 0.0;
      for (final item in order.items) {
        final res = await txn.query(
          'pos_products',
          where: activeBranchId == null
              ? 'id = ?'
              : 'id = ? AND (branchId IS NULL OR branchId = ?)',
          whereArgs: activeBranchId == null
              ? [item.productId]
              : [item.productId, activeBranchId],
          limit: 1,
        );
        if (res.isEmpty) {
          throw Exception('المنتج "${item.productName}" غير موجود في المخزون');
        }
        final row = res.first;
        final dbPrice = (row['sellingPrice'] as num).toDouble();
        final dbCost = (row['costPrice'] as num?)?.toDouble() ?? 0.0;
        final lineTotal = PosMoney.round(item.quantity * dbPrice);
        checkedItems.add(item.copyWith(
          unitPrice: dbPrice,
          unitCost: dbCost,
          subtotal: lineTotal,
        ));
        recalculatedSubtotal += lineTotal;
        recalculatedCost += item.quantity * dbCost;

        final currentStock = (row['stockQuantity'] as num).toInt();
        if (currentStock < item.quantity) {
          throw Exception('الكمية المتاحة من "${item.productName}" هي $currentStock فقط');
        }
        await txn.update(
          'pos_products',
          {'stockQuantity': currentStock - item.quantity},
          where: 'id = ?',
          whereArgs: [item.productId],
        );
      }

      recalculatedSubtotal = PosMoney.round(recalculatedSubtotal);
      recalculatedCost = PosMoney.round(recalculatedCost);
      if (order.discount > recalculatedSubtotal + 0.001) {
        throw Exception('الخصم أكبر من إجمالي الفاتورة — عدّل الخصم الأول');
      }
      final discount = PosMoney.round(order.discount);
      final netTotal = PosMoney.round(recalculatedSubtotal - discount);
      // الدفع الأكبر من الصافي نقدًا = باقي يرجع للعميل؛ اللي يتسجل
      // مدفوعًا هو الصافي بس، والفرق مش إيراد.
      final paidAmount = PosMoney.round(
          order.paidAmount > netTotal ? netTotal : order.paidAmount);
      // المستلم فعليًا زي ما سلّمه العميل (قبل قصّ المدفوع للصافي)،
      // عشان الإيصال يعرض المستلم والباقي اللي يرجع له.
      final receivedAmount = PosMoney.round(order.paidAmount);
      final recalculated = PosOrderModel.fromEntity(order.copyWith(
        items: checkedItems,
        totalAmount: recalculatedSubtotal,
        totalCost: recalculatedCost,
        discount: discount,
        paidAmount: paidAmount,
        receivedAmount: receivedAmount,
        remainingAmount: PosMoney.round(netTotal - paidAmount),
      ));

      // 2. Insert order (مرتبط بالفرع النشط)
      final orderMap = recalculated.toMap()..['status'] = 'completed';
      orderMap['branchId'] ??= activeBranchId;
      final orderId = await txn.insert('pos_orders', orderMap);

      // 3. Insert order items
      final savedItems = <PosOrderItemModel>[];
      for (final item in recalculated.items) {
        final itemModel = PosOrderItemModel(
          orderId: orderId,
          productId: item.productId,
          productName: item.productName,
          quantity: item.quantity,
          unitPrice: item.unitPrice,
          unitCost: item.unitCost,
          subtotal: item.subtotal,
        );
        final itemId = await txn.insert('pos_order_items', itemModel.toMap());
        savedItems.add(PosOrderItemModel.fromEntity(itemModel.copyWith(id: itemId)));
      }

      // 4. Automatic Treasury Integration (Insert into payments table)
      // بيع آجل بالكامل (مدفوع صفر) مفيهوش قيد خزينة — الدين على الفاتورة.
      if (recalculated.paidAmount > 0) {
        final now = DateTime.now();
        await txn.insert('payments', {
          'memberId': order.memberId,
          'description': 'مبيعات بوفيه - فاتورة #${order.orderNumber} (${order.customerName})',
          'amount': recalculated.paidAmount,
          'date': order.date,
          'createdAt': now.toIso8601String(),
          'paymentMethod': order.paymentMethod,
          'type': 'إيراد',
        });
      }

      return PosOrderModel.fromEntity(
        recalculated.copyWith(id: orderId, items: savedItems),
      );
    }).then((saved) async {
      await _logSale('عملية بيع بوفيه', saved.orderNumber, saved.paidAmount, saved.paymentMethod);
      return saved;
    });
  }

  /// تسجيل عملية بيع في سجل التدقيق.
  Future<void> _logSale(String action, String orderNumber, double amount, String? extra) async {
    try {
      await AuditLogService(database: database).log(
        action: action,
        entityType: 'pos_order',
        details: '$orderNumber — ${amount.toStringAsFixed(2)}${extra != null ? ' — $extra' : ''}',
      );
    } catch (_) {}
  }
  @override
  Future<PosOrderModel> updateOrder(PosOrder orderInput) async {
    await _ensureReceivedColumn();
    final order = PosOrderModel.fromEntity(orderInput);
    final branchId = await BranchScopeService(database: database).activeBranchId();
    return await database.transaction((txn) async {
      final orderId = order.id!;

      final orderRows = await txn.query(
        'pos_orders',
        where: 'id = ?',
        whereArgs: [orderId],
        limit: 1,
      );
      if (orderRows.isEmpty) throw Exception('الفاتورة غير موجودة');
      final oldStatus = (orderRows.first['status'] as String?) ?? 'completed';
      if (oldStatus == 'voided') {
        throw Exception('لا يمكن تعديل فاتورة ملغاة');
      }

      final oldItems = await txn.query(
        'pos_order_items',
        where: 'orderId = ?',
        whereArgs: [orderId],
      );

      // خريطة الكميات القديمة (productId -> quantity) وسعر وقت البيع.
      final oldQty = <int, int>{};
      final oldPrice = <int, double>{};
      final oldCost = <int, double>{};
      for (final item in oldItems) {
        final pid = (item['productId'] as num).toInt();
        final qty = (item['quantity'] as num).toInt();
        oldQty[pid] = (oldQty[pid] ?? 0) + qty;
        oldPrice.putIfAbsent(
            pid, () => (item['unitPrice'] as num?)?.toDouble() ?? 0.0);
        oldCost.putIfAbsent(
            pid, () => (item['unitCost'] as num?)?.toDouble() ?? 0.0);
      }

      // خريطة الكميات الجديدة
      final newQty = <int, int>{};
      for (final item in order.items) {
        newQty[item.productId] = (newQty[item.productId] ?? 0) + item.quantity;
      }

      // التسعير من قاعدة البيانات — لا نثق في قيم الواجهة، بس صنف كان
      // في الفاتورة أصلًا يفضل بسعر وقت البيع، مش سعر النهاردة. الصنف
      // الجديد على الفاتورة بس هو اللي ياخد سعر النهاردة.
      final checkedItems = <PosOrderItem>[];
      double recalculatedSubtotal = 0.0;
      double recalculatedCost = 0.0;
      for (final item in order.items) {
        final double unitPrice;
        final double unitCost;
        if (oldPrice.containsKey(item.productId)) {
          unitPrice = oldPrice[item.productId]!;
          unitCost = oldCost[item.productId] ?? 0.0;
        } else {
          final prod = await txn.query(
            'pos_products',
            where: 'id = ?',
            whereArgs: [item.productId],
            limit: 1,
          );
          if (prod.isEmpty) {
            throw Exception('أحد المنتجات لم يعد موجوداً في المخزون');
          }
          unitPrice = (prod.first['sellingPrice'] as num).toDouble();
          unitCost = (prod.first['costPrice'] as num?)?.toDouble() ?? 0.0;
        }
        final lineTotal = PosMoney.round(item.quantity * unitPrice);
        checkedItems.add(item.copyWith(
          unitPrice: unitPrice,
          unitCost: unitCost,
          subtotal: lineTotal,
        ));
        recalculatedSubtotal += lineTotal;
        recalculatedCost += item.quantity * unitCost;
      }
      recalculatedSubtotal = PosMoney.round(recalculatedSubtotal);
      recalculatedCost = PosMoney.round(recalculatedCost);

      // التعديل لا يغيّر الخصم الأصلي ولا المدفوع الحقيقي: الاتنين من
      // الفاتورة المسجلة، مش من الواجهة. الخصم بس يتقصّ لو الإجمالي
      // الجديد بقى أصغر منه (والحوار بيعرض ده للكاشير قبل الحفظ).
      final oldDiscount =
          (orderRows.first['discount'] as num?)?.toDouble() ?? 0.0;
      final discount = PosMoney.round(
          oldDiscount > recalculatedSubtotal ? recalculatedSubtotal : oldDiscount);
      final netTotal = PosMoney.round(recalculatedSubtotal - discount);
      final oldPaid =
          (orderRows.first['paidAmount'] as num?)?.toDouble() ?? 0.0;
      // صافي أكبر من المدفوع = باقي دين على العميل (يتحصّل صراحة بعدين)،
      // مش سداد وهمي. صافي أصغر = رد للعميل يتسجل في الخزينة تحت.
      final paidAmount = PosMoney.round(netTotal >= oldPaid ? oldPaid : netTotal);
      // المستلم الأصلي يفضل زي ما هو؛ لو الصافي قلّ واترد فرق،
      // المستلم الصافي بعد الرد هو المدفوع الجديد.
      final oldReceived =
          (orderRows.first['receivedAmount'] as num?)?.toDouble();
      final receivedAmount = (oldReceived != null && netTotal >= oldPaid)
          ? oldReceived
          : paidAmount;
      final recalculated = PosOrderModel.fromEntity(order.copyWith(
        items: checkedItems,
        totalAmount: recalculatedSubtotal,
        totalCost: recalculatedCost,
        discount: discount,
        paidAmount: paidAmount,
        receivedAmount: receivedAmount,
        remainingAmount: PosMoney.round(netTotal - paidAmount),
      ));

      // تسوية المخزون: الفرق بين القديم والجديد
      final allProductIds = <int>{...oldQty.keys, ...newQty.keys};
      for (final pid in allProductIds) {
        final diff = (oldQty[pid] ?? 0) - (newQty[pid] ?? 0);
        if (diff == 0) continue;
        final prodRows = await txn.query(
          'pos_products',
          where: branchId == null ? 'id = ?' : 'id = ? AND (branchId IS NULL OR branchId = ?)',
          whereArgs: branchId == null ? [pid] : [pid, branchId],
          limit: 1,
        );
        if (prodRows.isEmpty) {
          throw Exception('أحد المنتجات لم يعد موجوداً في المخزون');
        }
        final currentStock = (prodRows.first['stockQuantity'] as num).toInt();
        final newStock = currentStock + diff;
        if (newStock < 0) {
          throw Exception('الكمية المتاحة من المنتج غير كافية');
        }
        await txn.update(
          'pos_products',
          {'stockQuantity': newStock},
          where: 'id = ?',
          whereArgs: [pid],
        );
      }

      // استبدال الأصناف
      await txn.delete('pos_order_items', where: 'orderId = ?', whereArgs: [orderId]);
      final savedItems = <PosOrderItemModel>[];
      for (final item in recalculated.items) {
        final itemModel = PosOrderItemModel(
          orderId: orderId,
          productId: item.productId,
          productName: item.productName,
          quantity: item.quantity,
          unitPrice: item.unitPrice,
          unitCost: item.unitCost,
          subtotal: item.subtotal,
        );
        final itemId = await txn.insert('pos_order_items', itemModel.toMap());
        savedItems.add(PosOrderItemModel.fromEntity(itemModel.copyWith(id: itemId)));
      }

      // تحديث بيانات الفاتورة
      final orderMap = recalculated.toMap()..remove('id');
      await txn.update('pos_orders', orderMap, where: 'id = ?', whereArgs: [orderId]);

      // الخزينة تتحرك في حالة واحدة بس: الصافي قلّ عن المدفوع، ففيه رد
      // حقيقي للعميل. الزيادة عمرها ما تتسجل إيراد من التعديل نفسه —
      // بتبقى باقي على الفاتورة ويتحصّل بـ collectRemaining لما يتقبض.
      final refund = PosMoney.round(oldPaid - recalculated.paidAmount);
      if (refund > 0.001) {
        final now = DateTime.now();
        await txn.insert('payments', {
          'memberId': order.memberId,
          'description':
              'رد فرق تعديل فاتورة بوفيه #${order.orderNumber} للعميل',
          'amount': -refund,
          'date': now.toIso8601String().substring(0, 10),
          'createdAt': now.toIso8601String(),
          'paymentMethod': order.paymentMethod,
          'type': 'إيراد',
        });
      }

      return PosOrderModel.fromEntity(
        recalculated.copyWith(id: orderId, items: savedItems),
      );
    }).then((updated) async {
      await _logSale('تعديل فاتورة بوفيه', updated.orderNumber, updated.paidAmount,
          'صافي بعد التعديل ${updated.paidAmount.toStringAsFixed(2)}');
      return updated;
    });
  }

  /// تحصيل باقي فاتورة: الفلوس اتقبضت فعلًا دلوقتي، فتتسجل إيراد
  /// بتاريخ النهاردة وينقص المتبقي على الفاتورة بنفس القيمة بالقرش.
  @override
  Future<PosOrderModel> collectRemaining({
    required int orderId,
    required double amount,
    required String paymentMethod,
  }) async {
    if (!amount.isFinite || amount <= 0) {
      throw Exception('اكتب مبلغ التحصيل رقم صح أكبر من صفر');
    }
    if (!PosMoney.isExact(amount)) {
      throw Exception('اكتب مبلغ التحصيل بالقرش بس — خانتين بعد العلامة بالكتير');
    }
    final collect = PosMoney.round(amount);
    await _ensureReceivedColumn();
    String? orderNumber;
    final updated = await database.transaction((txn) async {
      final rows = await txn.query(
        'pos_orders',
        where: 'id = ?',
        whereArgs: [orderId],
        limit: 1,
      );
      if (rows.isEmpty) throw Exception('الفاتورة غير موجودة');
      final row = rows.first;
      if (((row['status'] as String?) ?? 'completed') == 'voided') {
        throw Exception('الفاتورة دي ملغاة — مفيش باقي يتحصّل منها');
      }
      final remaining =
          PosMoney.round((row['remainingAmount'] as num?)?.toDouble() ?? 0.0);
      if (remaining <= 0.001) {
        throw Exception('الفاتورة دي مسددة بالكامل — مفيش باقي عليها');
      }
      if (collect > remaining + 0.001) {
        throw Exception(
            'مبلغ التحصيل أكبر من الباقي على الفاتورة (${PosMoney.format(remaining)})');
      }
      final paid = PosMoney.round(
          ((row['paidAmount'] as num?)?.toDouble() ?? 0.0) + collect);
      final newRemaining = PosMoney.round(remaining - collect);
      orderNumber = row['orderNumber'] as String?;
      await txn.update(
        'pos_orders',
        {'paidAmount': paid, 'remainingAmount': newRemaining},
        where: 'id = ?',
        whereArgs: [orderId],
      );
      final now = DateTime.now();
      await txn.insert('payments', {
        'memberId': row['memberId'],
        'description':
            'تحصيل باقي فاتورة بوفيه #$orderNumber (${row['customerName'] ?? ''})',
        'amount': collect,
        'date': now.toIso8601String().substring(0, 10),
        'createdAt': now.toIso8601String(),
        'paymentMethod': paymentMethod,
        'type': 'إيراد',
      });
      final itemMaps = await txn.query(
        'pos_order_items',
        where: 'orderId = ?',
        whereArgs: [orderId],
      );
      final items =
          itemMaps.map((i) => PosOrderItemModel.fromMap(i)).toList();
      final updatedRow = Map<String, dynamic>.from(row)
        ..['paidAmount'] = paid
        ..['remainingAmount'] = newRemaining;
      return PosOrderModel.fromMap(updatedRow, items: items);
    });
    await _logSale('تحصيل باقي فاتورة بوفيه', orderNumber ?? '', collect,
        paymentMethod);
    return updated;
  }

  /// إلغاء فاتورة (مرتجع): يعيد الكميات للمخزون ويقيّد قيدًا عكسيًا في الخزينة.
  @override
  Future<void> voidOrder(int orderId, {String? reason}) async {
    String? orderNumber;
    double paidAmount = 0;
    await database.transaction((txn) async {
      final orderRows = await txn.query(
        'pos_orders',
        where: 'id = ?',
        whereArgs: [orderId],
        limit: 1,
      );
      if (orderRows.isEmpty) throw Exception('الفاتورة غير موجودة');
      final order = orderRows.first;

      final status = (order['status'] as String?) ?? 'completed';
      if (status == 'voided') {
        throw Exception('تم إلغاء هذه الفاتورة مسبقاً');
      }

      final items = await txn.query(
        'pos_order_items',
        where: 'orderId = ?',
        whereArgs: [orderId],
      );
      for (final item in items) {
        final productId = (item['productId'] as num).toInt();
        final quantity = (item['quantity'] as num).toInt();
        final productRows = await txn.query(
          'pos_products',
          where: 'id = ?',
          whereArgs: [productId],
          limit: 1,
        );
        if (productRows.isEmpty) continue;
        final currentStock = (productRows.first['stockQuantity'] as num).toInt();
        await txn.update(
          'pos_products',
          {'stockQuantity': currentStock + quantity},
          where: 'id = ?',
          whereArgs: [productId],
        );
      }

      final now = DateTime.now();
      final paid = (order['paidAmount'] as num?)?.toDouble() ?? 0.0;
      paidAmount = paid;
      orderNumber = order['orderNumber'] as String?;
      await txn.insert('payments', {
        'memberId': order['memberId'],
        'description': 'إلغاء فاتورة بوفيه #$orderNumber${reason != null && reason.trim().isNotEmpty ? ' - ${reason.trim()}' : ''}',
        'amount': -paid,
        'date': now.toIso8601String().substring(0, 10),
        'createdAt': now.toIso8601String(),
        'paymentMethod': order['paymentMethod'],
        'type': 'إيراد',
      });

      await txn.update(
        'pos_orders',
        {
          'status': 'voided',
          'voidedAt': now.toIso8601String(),
          'voidReason': reason?.trim(),
        },
        where: 'id = ?',
        whereArgs: [orderId],
      );
    });

    await _logSale(
      'إلغاء فاتورة بوفيه (مرتجع)',
      orderNumber ?? '',
      paidAmount,
      reason?.trim(),
    );
  }

  @override
  Future<List<PosOrderModel>> getOrders({String? date, String? query}) async {
    await _ensureReceivedColumn();
    String whereClause = '';
    List<dynamic> whereArgs = [];

    final conditions = <String>[];
    if (date != null && date.trim().isNotEmpty) {
      conditions.add('date = ?');
      whereArgs.add(date.trim());
    }

    if (query != null && query.trim().isNotEmpty) {
      conditions.add('(orderNumber LIKE ? OR customerName LIKE ?)');
      whereArgs.add('%${query.trim()}%');
      whereArgs.add('%${query.trim()}%');
    }

    if (conditions.isNotEmpty) {
      whereClause = conditions.join(' AND ');
    }

    final orderMaps = await database.query(
      'pos_orders',
      where: whereClause.isNotEmpty ? whereClause : null,
      whereArgs: whereArgs.isNotEmpty ? whereArgs : null,
      orderBy: 'id DESC',
    );

    final orders = <PosOrderModel>[];
    for (final oMap in orderMaps) {
      final orderId = oMap['id'] as int;
      final itemMaps = await database.query(
        'pos_order_items',
        where: 'orderId = ?',
        whereArgs: [orderId],
      );
      final items = itemMaps.map((i) => PosOrderItemModel.fromMap(i)).toList();
      orders.add(PosOrderModel.fromMap(oMap, items: items));
    }

    return orders;
  }

  @override
  Future<PosMetrics> getPosMetrics() async {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final branchId =
        await BranchScopeService(database: database).activeBranchId();

    // Sales metrics (voided orders are excluded)
    final salesRes = await database.rawQuery('''
      SELECT
        COALESCE(SUM(paidAmount), 0.0) as totalRevenue,
        COALESCE(SUM(totalCost), 0.0) as totalCost,
        COUNT(id) as totalOrders
      FROM pos_orders
      WHERE (status IS NULL OR status != 'voided')
        AND (? IS NULL OR branchId = ?)
    ''', [branchId, branchId]);

    final double totalRevenue = (salesRes.first['totalRevenue'] as num?)?.toDouble() ?? 0.0;
    final double totalCost = (salesRes.first['totalCost'] as num?)?.toDouble() ?? 0.0;
    final int totalOrders = (salesRes.first['totalOrders'] as num?)?.toInt() ?? 0;
    final double totalNetProfit = totalRevenue - totalCost;

    // Today sales
    final todayRes = await database.rawQuery('''
      SELECT 
        COALESCE(SUM(paidAmount), 0.0) as todayRevenue,
        COUNT(id) as todayOrders
      FROM pos_orders
      WHERE date = ? AND (status IS NULL OR status != 'voided')
        AND (? IS NULL OR branchId = ?)
    ''', [today, branchId, branchId]);
    final double todayRevenue = (todayRes.first['todayRevenue'] as num?)?.toDouble() ?? 0.0;
    final int todayOrders = (todayRes.first['todayOrders'] as num?)?.toInt() ?? 0;

    // Inventory metrics
    final invRes = await database.rawQuery('''
      SELECT 
        COALESCE(SUM(stockQuantity * costPrice), 0.0) as invCostValue,
        COALESCE(SUM(stockQuantity * sellingPrice), 0.0) as invSellingValue,
        COUNT(id) as totalProducts,
        COALESCE(SUM(CASE WHEN stockQuantity > 0 AND stockQuantity <= minStockAlert THEN 1 ELSE 0 END), 0) as lowStockCount,
        COALESCE(SUM(CASE WHEN stockQuantity <= 0 THEN 1 ELSE 0 END), 0) as outOfStockCount
      FROM pos_products
    ''');

    final double invCostValue = (invRes.first['invCostValue'] as num?)?.toDouble() ?? 0.0;
    final double invSellingValue = (invRes.first['invSellingValue'] as num?)?.toDouble() ?? 0.0;
    final int totalProducts = (invRes.first['totalProducts'] as num?)?.toInt() ?? 0;
    final int lowStockCount = (invRes.first['lowStockCount'] as num?)?.toInt() ?? 0;
    final int outOfStockCount = (invRes.first['outOfStockCount'] as num?)?.toInt() ?? 0;

    return PosMetrics(
      totalSalesRevenue: totalRevenue,
      totalSalesCost: totalCost,
      totalNetProfit: totalNetProfit,
      totalOrdersCount: totalOrders,
      totalInventoryCostValue: invCostValue,
      totalInventorySellingValue: invSellingValue,
      lowStockItemsCount: lowStockCount,
      outOfStockItemsCount: outOfStockCount,
      totalProductsCount: totalProducts,
      todaySales: todayRevenue,
      todayOrdersCount: todayOrders,
    );
  }
}
