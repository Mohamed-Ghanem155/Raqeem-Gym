import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import 'package:gym/core/utils/input_validators.dart';

import 'package:gym/injection_container.dart';

import 'audit_log_service.dart';
import 'auth_service.dart';
import 'permission_service.dart';
import 'day_pass_service.dart';
import 'branch_scope_service.dart';

/// خدمة توسعة ERP: الموردون، المصروفات، الخزائن، المشتريات، المخزون،
/// تذاكر اليوم، الصلاحيات، نقاط الولاء، المبيعات المعلّقة وسجل التدقيق.
class GymErpService {
  final Database database;

  GymErpService({required this.database});

  /// ينطلق بعد أي إضافة/تعديل/حذف حتى تتحدث شيبس العدّ والقوائم فورًا
  /// بلا إعادة تشغيل (C-D6).
  final ValueNotifier<int> changes = ValueNotifier<int>(0);

  void _notifyChange() => changes.value++;

  /// تسجيل تدقيق آمن: أي فشل في السجل لا يجب أن يوقف العملية الأصلية.
  Future<void> _audit({
    required String action,
    String? entityType,
    String? entityId,
    String? details,
    String? beforeValue,
    String? afterValue,
  }) async {
    try {
      String? username;
      if (sl.isRegistered<AuthService>()) {
        username = sl<AuthService>().currentUser?.username;
      }
      await sl<AuditLogService>().log(
        action: action,
        entityType: entityType,
        entityId: entityId,
        details: details,
        username: username,
        beforeValue: beforeValue,
        afterValue: afterValue,
      );
    } catch (_) {
      // ignore audit failures
    }
    // كل عملية ERP مسجلة تدقيقًا هي تغيير بيانات: حدّث العدّادات فورًا.
    _notifyChange();
  }

  String _now() => DateTime.now().toIso8601String();

  Future<int?> _branchOrActive(int? branchId) async =>
      branchId ??
      await BranchScopeService(database: database).activeBranchId();

  /// إنفاذ صلاحية ERP قبل العمليات الحساسة.
  /// في الاختبارات/بدون مستخدم مسجّل نسمح بالعمل (لا يوجد سياق مستخدم للتحقق).
  Future<void> _requireErp() async {
    if (!sl.isRegistered<AuthService>()) return;
    if (sl<AuthService>().currentUser == null) return;
    if (sl.isRegistered<PermissionService>()) {
      await sl<PermissionService>().require('erp');
    }
  }


  int? _asInt(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  double _asDouble(dynamic value, [double fallback = 0.0]) {
    if (value == null) return fallback;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? fallback;
  }

  Future<int> _resolveSupplierId(DatabaseExecutor executor, String name) async {
    final trimmed = name.trim();
    final rows = await executor.query(
      'suppliers',
      where: 'name = ?',
      whereArgs: [trimmed],
      limit: 1,
    );
    if (rows.isNotEmpty) return (rows.first['id'] as num).toInt();
    return executor.insert('suppliers', {
      'name': trimmed,
      'balance': 0.0,
      'openingBalance': 0.0,
      'isActive': 1,
      'createdAt': _now(),
    });
  }

  Future<int> _resolveCategoryId(DatabaseExecutor executor, String name) async {
    final trimmed = name.trim();
    final rows = await executor.query(
      'expense_categories',
      where: 'name = ?',
      whereArgs: [trimmed],
      limit: 1,
    );
    if (rows.isNotEmpty) return (rows.first['id'] as num).toInt();
    return executor.insert('expense_categories', {
      'name': trimmed,
      'isActive': 1,
    });
  }

  Future<int> _resolveTreasuryId(DatabaseExecutor executor, String name) async {
    final trimmed = name.trim();
    final rows = await executor.query(
      'treasuries',
      where: 'name = ?',
      whereArgs: [trimmed],
      limit: 1,
    );
    if (rows.isNotEmpty) return (rows.first['id'] as num).toInt();
    return executor.insert('treasuries', {
      'name': trimmed,
      'type': 'cash',
      'balance': 0.0,
      'isMain': 0,
      'isActive': 1,
    });
  }

  // ---------------------------------------------------------------------
  // الموردون
  // ---------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getSuppliers() {
    return database.query('suppliers', orderBy: 'id DESC');
  }

  Future<int> addSupplier({
    required String name,
    String? company,
    String? phone,
    String? email,
    String? address,
    String? notes,
  }) async {
    if (name.trim().isEmpty) {
      throw ArgumentError('يرجى إدخال اسم المورد');
    }
    final emailErr = InputValidators.emailError(email);
    if (emailErr != null) throw ArgumentError(emailErr);
    final phoneErr = InputValidators.phoneError(phone);
    if (phoneErr != null) throw ArgumentError(phoneErr);
    final id = await database.insert('suppliers', {
      'name': name.trim(),
      'company': company,
      'phone': phone,
      'email': email,
      'address': address,
      'balance': 0.0,
      'openingBalance': 0.0,
      'isActive': 1,
      'notes': notes,
      'createdAt': _now(),
    });
    await _audit(
      action: 'erp_supplier_add',
      entityType: 'suppliers',
      entityId: '$id',
      details: name,
    );
    return id;
  }

  Future<void> updateSupplier(int id, Map<String, dynamic> data) async {
    final emailErr = InputValidators.emailError(data['email']?.toString());
    if (emailErr != null) throw ArgumentError(emailErr);
    final phoneErr = InputValidators.phoneError(data['phone']?.toString());
    if (phoneErr != null) throw ArgumentError(phoneErr);
    if (data.containsKey('name') &&
        (data['name']?.toString().trim().isEmpty ?? true)) {
      throw ArgumentError('يرجى إدخال اسم المورد');
    }
    final payload = Map<String, dynamic>.from(data);
    payload.remove('id');
    await database.update(
      'suppliers',
      payload,
      where: 'id = ?',
      whereArgs: [id],
    );
    await _audit(
      action: 'erp_supplier_update',
      entityType: 'suppliers',
      entityId: '$id',
      details: payload.toString(),
    );
  }

  Future<void> deleteSupplier(int id) async {
    // لا نحذف مورداً له فواتير — نؤرشفه بدلاً من ذلك حتى تبقى التقارير سليمة.
    final purchases = await database.rawQuery(
      'SELECT COUNT(*) AS c FROM purchases WHERE supplierId = ?',
      [id],
    );
    final count = (purchases.first['c'] as num?)?.toInt() ?? 0;
    if (count > 0) {
      await database.update(
        'suppliers',
        {'isActive': 0},
        where: 'id = ?',
        whereArgs: [id],
      );
      await _audit(
        action: 'erp_supplier_archive',
        entityType: 'suppliers',
        entityId: '$id',
        details: 'مؤرشف: له $count فاتورة مشتريات',
      );
      return;
    }
    await database.rawDelete('DELETE FROM suppliers WHERE id = ?', [id]);
    await _audit(
      action: 'erp_supplier_delete',
      entityType: 'suppliers',
      entityId: '$id',
    );
  }

  // ---------------------------------------------------------------------
  // بنود المصروفات
  // ---------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getExpenseCategories() {
    return database.query('expense_categories', orderBy: 'id ASC');
  }

  Future<int> addExpenseCategory(String name) async {
    final id = await database.insert('expense_categories', {
      'name': name.trim(),
      'isActive': 1,
    });
    await _audit(
      action: 'erp_expense_category_add',
      entityType: 'expense_categories',
      entityId: '$id',
      details: name,
    );
    return id;
  }

  Future<void> deleteExpenseCategory(int id) async {
    final used = await database.rawQuery(
      'SELECT COUNT(*) AS c FROM expenses WHERE categoryId = ?',
      [id],
    );
    final count = (used.first['c'] as num?)?.toInt() ?? 0;
    if (count > 0) {
      await database.update(
        'expense_categories',
        {'isActive': 0},
        where: 'id = ?',
        whereArgs: [id],
      );
      await _audit(
        action: 'erp_expense_category_archive',
        entityType: 'expense_categories',
        entityId: '$id',
        details: 'مؤرشف: مستخدم في $count مصروف',
      );
      return;
    }
    await database.rawDelete(
      'DELETE FROM expense_categories WHERE id = ?',
      [id],
    );
    await _audit(
      action: 'erp_expense_category_delete',
      entityType: 'expense_categories',
      entityId: '$id',
    );
  }

  // ---------------------------------------------------------------------
  // المصروفات
  // ---------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getExpenses({
    int? branchId,
    String? from,
    String? to,
  }) async {
    final where = <String>[];
    final args = <dynamic>[];
    if (branchId != null) {
      where.add('(e.branchId IS NULL OR e.branchId = ?)');
      args.add(branchId);
    }
    if (from != null && from.isNotEmpty) {
      where.add('e.expenseDate >= ?');
      args.add(from);
    }
    if (to != null && to.isNotEmpty) {
      where.add('e.expenseDate <= ?');
      args.add(to);
    }
    final clause = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    return database.rawQuery(
      '''
      SELECT e.*,
             COALESCE(c.name, '') AS categoryName,
             COALESCE(t.name, '') AS treasuryName
      FROM expenses e
      LEFT JOIN expense_categories c ON c.id = e.categoryId
      LEFT JOIN treasuries t ON t.id = e.treasuryId
      $clause
      ORDER BY e.id DESC
      ''',
      args,
    );
  }

  Future<int> addExpense({
    required double amount,
    required String categoryName,
    String? treasuryName,
    String? description,
    String? paymentMethod,
    String? expenseDate,
    int? branchId,
  }) async {
    await _requireErp();
    if (amount <= 0) {
      throw ArgumentError('مبلغ المصروف يجب أن يكون أكبر من صفر');
    }
    if (categoryName.trim().isEmpty) {
      throw ArgumentError('يرجى إدخال بند المصروف');
    }
    branchId = await _branchOrActive(branchId);
    final now = DateTime.now();
    final createdAt = now.toIso8601String();
    final categoryId = await _resolveCategoryId(database, categoryName);
    final int? treasuryId =
        (treasuryName != null && treasuryName.trim().isNotEmpty)
        ? await _resolveTreasuryId(database, treasuryName)
        : null;

    final id = await database.insert('expenses', {
      'categoryId': categoryId,
      'treasuryId': treasuryId,
      'amount': amount,
      'expenseDate': expenseDate ?? createdAt.substring(0, 10),
      'description': description,
      'paymentMethod': paymentMethod ?? 'نقدي',
      'branchId': branchId,
      'createdAt': createdAt,
    });
    final reference = 'EXP-$id';
    await database.update(
      'expenses',
      {'reference': reference},
      where: 'id = ?',
      whereArgs: [id],
    );

    if (treasuryId != null) {
      await database.rawUpdate(
        'UPDATE treasuries SET balance = COALESCE(balance, 0) - ? WHERE id = ?',
        [amount, treasuryId],
      );
      await database.insert('treasury_transactions', {
        'treasuryId': treasuryId,
        'reference': reference,
        'amount': -amount,
        'type': 'expense',
        'description': description ?? categoryName,
        'paymentMethod': paymentMethod ?? 'نقدي',
        'createdAt': createdAt,
      });
    }

    await _audit(
      action: 'erp_expense_add',
      entityType: 'expenses',
      entityId: '$id',
      details: '$categoryName — $amount',
    );
    return id;
  }

  Future<void> updateExpense(
    int id, {
    required double amount,
    required String categoryName,
    String? treasuryName,
    String? description,
    String? paymentMethod,
    String? expenseDate,
  }) async {
    await _requireErp();
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'المبلغ يجب أن يكون أكبر من صفر');
    }
    final rows = await database.query(
      'expenses',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final old = rows.first;
    final oldAmount = _asDouble(old['amount']);
    final oldTreasuryId = _asInt(old['treasuryId']);
    final categoryId = await _resolveCategoryId(database, categoryName);
    final int? treasuryId =
        (treasuryName != null && treasuryName.trim().isNotEmpty)
        ? await _resolveTreasuryId(database, treasuryName)
        : null;
    final now = _now();
    final reference = 'EXP-$id-EDIT-${DateTime.now().millisecondsSinceEpoch}';

    await database.transaction((txn) async {
      // عكس الأثر المالي القديم حتى لا يتحول التعديل إلى مصروف مزدوج
      if (oldTreasuryId != null) {
        await txn.rawUpdate(
          'UPDATE treasuries SET balance = COALESCE(balance, 0) + ? WHERE id = ?',
          [oldAmount, oldTreasuryId],
        );
        await txn.insert('treasury_transactions', {
          'treasuryId': oldTreasuryId,
          'reference': '$reference-REV',
          'amount': oldAmount,
          'type': 'expense_reversal',
          'description': 'عكس تعديل مصروف',
          'paymentMethod': old['paymentMethod'] as String? ?? 'نقدي',
          'createdAt': now,
        });
      }
      await txn.update(
        'expenses',
        {
          'categoryId': categoryId,
          'treasuryId': treasuryId,
          'amount': amount,
          'expenseDate': expenseDate ?? old['expenseDate'] ?? now.substring(0, 10),
          'description': description,
          'paymentMethod': paymentMethod ?? 'نقدي',
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      if (treasuryId != null) {
        await txn.rawUpdate(
          'UPDATE treasuries SET balance = COALESCE(balance, 0) - ? WHERE id = ?',
          [amount, treasuryId],
        );
        await txn.insert('treasury_transactions', {
          'treasuryId': treasuryId,
          'reference': reference,
          'amount': -amount,
          'type': 'expense',
          'description': description ?? categoryName,
          'paymentMethod': paymentMethod ?? 'نقدي',
          'createdAt': now,
        });
      }
    });
    await _audit(
      action: 'erp_expense_update',
      entityType: 'expenses',
      entityId: '$id',
      details: '$categoryName — $amount',
    );
  }

  Future<void> deleteExpense(int id) async {
    final rows = await database.query(
      'expenses',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final expense = rows.first;
    final treasuryId = _asInt(expense['treasuryId']);
    final amount = _asDouble(expense['amount']);

    if (treasuryId != null) {
      await database.rawUpdate(
        'UPDATE treasuries SET balance = COALESCE(balance, 0) + ? WHERE id = ?',
        [amount, treasuryId],
      );
      await database.insert('treasury_transactions', {
        'treasuryId': treasuryId,
        'reference': 'EXP-$id-reversal',
        'amount': amount,
        'type': 'expense_reversal',
        'description': 'عكس مصروف محذوف',
        'paymentMethod': expense['paymentMethod'] as String? ?? 'نقدي',
        'createdAt': _now(),
      });
    }
    await database.rawDelete('DELETE FROM expenses WHERE id = ?', [id]);
    await _audit(
      action: 'erp_expense_delete',
      entityType: 'expenses',
      entityId: '$id',
    );
  }

  // ---------------------------------------------------------------------
  // الخزائن والتحويلات
  // ---------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getTreasuries({int? branchId}) {
    return database.query(
      'treasuries',
      where: branchId == null ? null : '(branchId IS NULL OR branchId = ?)',
      whereArgs: branchId == null ? null : [branchId],
      orderBy: 'isMain DESC, id ASC',
    );
  }

  Future<int> addTreasury({
    required String name,
    String? type,
    int? branchId,
  }) async {
    if (name.trim().isEmpty) {
      throw ArgumentError('يرجى إدخال اسم الخزنة');
    }
    const allowedTypes = {'cash', 'bank', 'drawer', 'other'};
    if (type != null && !allowedTypes.contains(type)) {
      throw ArgumentError('نوع الخزنة غير معروف');
    }
    branchId = await _branchOrActive(branchId);
    final id = await database.insert('treasuries', {
      'name': name.trim(),
      'type': type ?? 'cash',
      'balance': 0.0,
      'isMain': 0,
      'isActive': 1,
      'branchId': branchId,
    });
    await _audit(
      action: 'erp_treasury_add',
      entityType: 'treasuries',
      entityId: '$id',
      details: name,
    );
    return id;
  }

  Future<void> updateTreasury(
    int id, {
    String? name,
    String? type,
    int? isActive,
  }) async {
    const allowedTypes = {'cash', 'bank', 'drawer', 'other'};
    if (type != null && type.isNotEmpty && !allowedTypes.contains(type)) {
      throw ArgumentError('نوع الخزنة غير معروف');
    }
    final data = <String, dynamic>{
      if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      if (type != null && type.isNotEmpty) 'type': type,
      if (isActive != null) 'isActive': isActive,
    };
    if (data.isEmpty) return;
    await database.update('treasuries', data, where: 'id = ?', whereArgs: [id]);
    await _audit(
      action: 'erp_treasury_update',
      entityType: 'treasuries',
      entityId: '$id',
      details: data.toString(),
    );
  }

  Future<void> deleteTreasury(int id) async {
    final rows = await database.query(
      'treasuries',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return;
    if ((rows.first['isMain'] as num?) == 1) {
      throw StateError('لا يمكن حذف الخزنة الرئيسية');
    }
    final used = await database.rawQuery(
      'SELECT COUNT(*) AS c FROM treasury_transactions WHERE treasuryId = ?',
      [id],
    );
    if (((used.first['c'] as num?)?.toInt() ?? 0) > 0) {
      throw StateError('لا يمكن حذف خزنة لها حركات مسجّلة — أوقفها بدلاً من الحذف');
    }
    await database.rawDelete('DELETE FROM treasuries WHERE id = ?', [id]);
    await _audit(
      action: 'erp_treasury_delete',
      entityType: 'treasuries',
      entityId: '$id',
    );
  }

  Future<List<Map<String, dynamic>>> getTreasuryTransactions() {
    return database.query('treasury_transactions', orderBy: 'id DESC');
  }

  Future<void> transferBetweenTreasuries({
    required int fromId,
    required int toId,
    required double amount,
    String? note,
  }) async {
    await _requireErp();
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'يجب أن يكون المبلغ أكبر من صفر');
    }
    if (fromId == toId) {
      throw ArgumentError.value(toId, 'toId', 'لا يمكن التحويل لنفس الخزنة');
    }

    final createdAt = _now();
    final reference = 'TRF-${DateTime.now().millisecondsSinceEpoch}';

    await database.transaction((txn) async {
      final fromRows = await txn.query(
        'treasuries',
        where: 'id = ?',
        whereArgs: [fromId],
        limit: 1,
      );
      final toRows = await txn.query(
        'treasuries',
        where: 'id = ?',
        whereArgs: [toId],
        limit: 1,
      );
      if (fromRows.isEmpty || toRows.isEmpty) {
        throw StateError('إحدى الخزنتين غير موجودة');
      }
      final fromBalance = _asDouble(fromRows.first['balance']);
      final toBalance = _asDouble(toRows.first['balance']);
      if (fromBalance < amount) {
        throw StateError('رصيد الخزنة المصدر غير كافٍ للتحويل');
      }
      await txn.update(
        'treasuries',
        {'balance': fromBalance - amount},
        where: 'id = ?',
        whereArgs: [fromId],
      );
      await txn.update(
        'treasuries',
        {'balance': toBalance + amount},
        where: 'id = ?',
        whereArgs: [toId],
      );
      await txn.insert('treasury_transactions', {
        'treasuryId': fromId,
        'reference': reference,
        'amount': -amount,
        'type': 'transfer_out',
        'description': note,
        'paymentMethod': 'نقدي',
        'createdAt': createdAt,
      });
      await txn.insert('treasury_transactions', {
        'treasuryId': toId,
        'reference': reference,
        'amount': amount,
        'type': 'transfer_in',
        'description': note,
        'paymentMethod': 'نقدي',
        'createdAt': createdAt,
      });
    });

    await _audit(
      action: 'erp_treasury_transfer',
      entityType: 'treasuries',
      entityId: '$fromId>$toId',
      details: '$amount — ${note ?? ''}',
    );
  }

  // ---------------------------------------------------------------------
  // المشتريات والمخزون
  // ---------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getPurchases({int? branchId}) {
    return database.rawQuery(
      '''
      SELECT p.*, COALESCE(s.name, '') AS supplierName
      FROM purchases p
      LEFT JOIN suppliers s ON s.id = p.supplierId
      WHERE (? IS NULL OR p.branchId IS NULL OR p.branchId = ?)
      ORDER BY p.id DESC
      ''',
      [branchId, branchId],
    );
  }

  Future<int> addPurchase({
    required String supplierName,
    required double total,
    double? paid,
    String? paymentMethod,
    String? notes,
    int? branchId,
    List<Map<String, dynamic>>? items,
  }) async {
    await _requireErp();
    if (supplierName.trim().isEmpty) {
      throw ArgumentError('يرجى إدخال اسم المورد');
    }
    if (total <= 0) {
      throw ArgumentError('إجمالي المشترى يجب أن يكون أكبر من صفر');
    }
    if ((paid ?? 0) < 0) {
      throw ArgumentError('المبلغ المدفوع لا يمكن أن يكون سالبًا');
    }
    if ((paid ?? 0) > total) {
      throw ArgumentError(
          'المبلغ المدفوع أكبر من إجمالي المشترى — راجع الأرقام');
    }
    branchId = await _branchOrActive(branchId);
    final now = DateTime.now();
    final createdAt = now.toIso8601String();
    final reference = 'PUR-${now.millisecondsSinceEpoch}';
    final paidValue = paid ?? 0.0;

    late final int purchaseId;
    await database.transaction((txn) async {
      final supplierId = await _resolveSupplierId(txn, supplierName);

      double subtotal = 0.0;
      if (items != null) {
        for (final item in items) {
          final qty = _asDouble(item['quantity']);
          final unitCost = _asDouble(item['unitCost']);
          final itemTotal = item['total'] == null ? qty * unitCost : _asDouble(item['total']);
          subtotal += itemTotal;
        }
      }
      final discount = (subtotal > total) ? subtotal - total : 0.0;

      purchaseId = await txn.insert('purchases', {
        'reference': reference,
        'supplierId': supplierId,
        'purchaseDate': createdAt,
        'subtotal': subtotal > 0 ? subtotal : total,
        'discount': discount,
        'total': total,
        'paid': paidValue,
        'paymentMethod': paymentMethod ?? 'نقدي',
        'notes': notes,
        'branchId': branchId,
        'createdAt': createdAt,
      });

      if (items != null) {
        for (final item in items) {
          final qty = _asDouble(item['quantity']);
          final unitCost = _asDouble(item['unitCost']);
          final itemTotal = item['total'] == null ? qty * unitCost : _asDouble(item['total']);
          final productId = _asInt(item['productId']);

          await txn.insert('purchase_items', {
            'purchaseId': purchaseId,
            'productId': productId,
            'productName': item['productName']?.toString(),
            'quantity': qty,
            'unitCost': unitCost,
            'total': itemTotal,
          });

          double balanceAfter = qty;
          if (productId != null) {
            final stockRows = await txn.query(
              'pos_products',
              columns: ['stockQuantity'],
              where: 'id = ?',
              whereArgs: [productId],
              limit: 1,
            );
            if (stockRows.isNotEmpty) {
              final current = _asDouble(stockRows.first['stockQuantity']);
              balanceAfter = current + qty;
              await txn.rawUpdate(
                'UPDATE pos_products SET stockQuantity = stockQuantity + ? WHERE id = ?',
                [qty, productId],
              );
            }
            await txn.insert('stock_lots', {
              'productId': productId,
              'quantity': qty,
              'unitCost': unitCost,
              'expiryDate': item['expiryDate']?.toString(),
              'purchaseId': purchaseId,
              'createdAt': createdAt,
            });
          }

          await txn.insert('stock_movements', {
            'productId': productId ?? 0,
            'type': 'purchase',
            'reference': reference,
            'quantityIn': qty,
            'quantityOut': 0.0,
            'balanceAfter': balanceAfter,
            'note': item['productName']?.toString(),
            'branchId': branchId,
            'createdAt': createdAt,
          });
        }
      }

      final due = total - paidValue;
      if (due != 0) {
        await txn.rawUpdate(
          'UPDATE suppliers SET balance = COALESCE(balance, 0) + ? WHERE id = ?',
          [due, supplierId],
        );
      }
    });

    await _audit(
      action: 'erp_purchase_add',
      entityType: 'purchases',
      entityId: '$purchaseId',
      details: '$supplierName — $total',
    );
    return purchaseId;
  }

  Future<void> deletePurchase(int id) async {
    final rows = await database.query(
      'purchases',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final purchase = rows.first;
    final reference = purchase['reference']?.toString();
    final supplierId = _asInt(purchase['supplierId']) ?? 0;
    final due = _asDouble(purchase['total']) - _asDouble(purchase['paid']);

    await database.transaction((txn) async {
      // عكس حركات المخزون المرتبطة بالفاتورة وإعادة الكميات للمنتجات
      if (reference != null && reference.isNotEmpty) {
        final movements = await txn.query(
          'stock_movements',
          columns: ['id', 'productId', 'quantityIn', 'quantityOut'],
          where: 'reference = ?',
          whereArgs: [reference],
        );
        for (final movement in movements) {
          final productId = _asInt(movement['productId']) ?? 0;
          final delta =
              _asDouble(movement['quantityIn']) - _asDouble(movement['quantityOut']);
          if (productId > 0 && delta != 0) {
            final stockRows = await txn.query(
              'pos_products',
              columns: ['id'],
              where: 'id = ?',
              whereArgs: [productId],
              limit: 1,
            );
            if (stockRows.isNotEmpty) {
              await txn.rawUpdate(
                'UPDATE pos_products SET stockQuantity = stockQuantity - ? WHERE id = ?',
                [delta, productId],
              );
            }
          }
          await txn.rawDelete(
            'DELETE FROM stock_movements WHERE id = ?',
            [movement['id']],
          );
        }
      }

      await txn.rawDelete('DELETE FROM purchase_items WHERE purchaseId = ?', [id]);
      await txn.rawDelete('DELETE FROM stock_lots WHERE purchaseId = ?', [id]);

      if (supplierId > 0 && due != 0) {
        await txn.rawUpdate(
          'UPDATE suppliers SET balance = COALESCE(balance, 0) - ? WHERE id = ?',
          [due, supplierId],
        );
      }
      await txn.rawDelete('DELETE FROM purchases WHERE id = ?', [id]);
    });

    await _audit(
      action: 'erp_purchase_delete',
      entityType: 'purchases',
      entityId: '$id',
    );
  }

  Future<List<Map<String, dynamic>>> getPurchaseItems(int purchaseId) {
    return database.query(
      'purchase_items',
      where: 'purchaseId = ?',
      whereArgs: [purchaseId],
      orderBy: 'id ASC',
    );
  }

  Future<List<Map<String, dynamic>>> getStockMovements({int? branchId}) {
    return database.query(
      'stock_movements',
      where: branchId == null ? null : '(branchId IS NULL OR branchId = ?)',
      whereArgs: branchId == null ? null : [branchId],
      orderBy: 'id DESC',
    );
  }

  Future<void> recordStockMovement({
    required int productId,
    required String type,
    double qtyIn = 0,
    double qtyOut = 0,
    String? reference,
    String? note,
    int? branchId,
  }) async {
    branchId = await _branchOrActive(branchId);
    late final double balanceAfter;
    await database.transaction((txn) async {
      final stockRows = await txn.query(
        'pos_products',
        columns: ['stockQuantity'],
        where: 'id = ?',
        whereArgs: [productId],
        limit: 1,
      );
      final current = stockRows.isEmpty
          ? 0.0
          : _asDouble(stockRows.first['stockQuantity']);
      balanceAfter = current + qtyIn - qtyOut;
      if (balanceAfter < 0) {
        throw StateError('الكمية المتاحة غير كافية لتسجيل هذا الصرف');
      }
      if (stockRows.isNotEmpty) {
        await txn.rawUpdate(
          'UPDATE pos_products SET stockQuantity = ? WHERE id = ?',
          [balanceAfter, productId],
        );
      }
      await txn.insert('stock_movements', {
        'productId': productId,
        'type': type,
        'reference': reference,
        'quantityIn': qtyIn,
        'quantityOut': qtyOut,
        'balanceAfter': balanceAfter,
        'note': note,
        'branchId': branchId,
        'createdAt': _now(),
      });
    });
    await _audit(
      action: 'erp_stock_movement',
      entityType: 'stock_movements',
      entityId: '$productId',
      details: '$type +$qtyIn -$qtyOut',
    );
  }

  Future<List<Map<String, dynamic>>> getStockLots(int productId) {
    return database.query(
      'stock_lots',
      where: 'productId = ?',
      whereArgs: [productId],
      orderBy: 'id DESC',
    );
  }

  // ---------------------------------------------------------------------
  // تذاكر اليوم
  // ---------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getDayPasses({int? branchId}) {
    return database.query(
      'day_passes',
      where: branchId == null ? null : '(branchId IS NULL OR branchId = ?)',
      whereArgs: branchId == null ? null : [branchId],
      orderBy: 'id DESC',
    );
  }

  Future<int> addDayPass({
    required String memberName,
    required double price,
    String? paymentMethod,
    String? notes,
    int? memberId,
    int? branchId,
    String? phone,
  }) async {
    await _requireErp();
    // تفويض كامل لتدفق تذكرة اليوم الحقيقي: عضو + اشتراك + دفعة + حضور + سجل تذكرة،
    // كلها في معاملة واحدة ذرّية — وليس مجرد سجل مستقل.
    final result = await DayPassService(database: database).issueDayPass(
      visitorName: memberName,
      phone: phone,
      price: price,
      notes: notes,
      paymentMethod: paymentMethod,
      branchId: branchId,
    );
    final id = result['dayPassId'] as int? ?? 0;
    await _audit(
      action: 'erp_day_pass_add',
      entityType: 'day_passes',
      entityId: '$id',
      details: '$memberName — $price',
    );
    return id;
  }

  // ---------------------------------------------------------------------
  // الصلاحيات
  // ---------------------------------------------------------------------

  Future<Map<String, bool>> getPermissions(String role) async {
    final rows = await database.query(
      'role_permissions',
      where: 'role = ?',
      whereArgs: [role],
      orderBy: 'id ASC',
    );
    return <String, bool>{
      for (final row in rows)
        row['permission'] as String: (row['allowed'] as num?)?.toInt() == 1,
    };
  }

  Future<void> setPermission(String role, String permission, bool allowed) async {
    final rows = await database.query(
      'role_permissions',
      where: 'role = ? AND permission = ?',
      whereArgs: [role, permission],
      limit: 1,
    );
    final beforeAllowed = rows.isEmpty
        ? null
        : (rows.first['allowed'] as num?)?.toInt() == 1;
    if (rows.isNotEmpty) {
      await database.update(
        'role_permissions',
        {'allowed': allowed ? 1 : 0},
        where: 'id = ?',
        whereArgs: [rows.first['id']],
      );
    } else {
      await database.insert('role_permissions', {
        'role': role,
        'permission': permission,
        'allowed': allowed ? 1 : 0,
      });
    }
    await _audit(
      action: 'erp_permission_set',
      entityType: 'role_permissions',
      entityId: '$role/$permission',
      details: allowed ? 'allowed' : 'denied',
      beforeValue: beforeAllowed == null
          ? 'غير مضبوطة (افتراضي)'
          : (beforeAllowed ? 'allowed' : 'denied'),
      afterValue: allowed ? 'allowed' : 'denied',
    );
  }

  // ---------------------------------------------------------------------
  // نقاط الولاء
  // ---------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getLoyaltyTransactions(int memberId) {
    return database.query(
      'loyalty_transactions',
      where: 'memberId = ?',
      whereArgs: [memberId],
      orderBy: 'id DESC',
    );
  }

  Future<void> adjustLoyaltyPoints({
    required int memberId,
    required int points,
    required String reason,
  }) async {
    final beforeRows = await database.query(
      'members',
      columns: ['loyaltyPoints'],
      where: 'id = ?',
      whereArgs: [memberId],
      limit: 1,
    );
    final beforePoints =
        (beforeRows.isEmpty ? null : beforeRows.first['loyaltyPoints'] as num?)
                ?.toInt() ??
            0;
    await database.rawUpdate(
      'UPDATE members SET loyaltyPoints = COALESCE(loyaltyPoints, 0) + ? WHERE id = ?',
      [points, memberId],
    );
    await database.insert('loyalty_transactions', {
      'memberId': memberId,
      'points': points,
      'reason': reason,
      'createdAt': _now(),
    });
    await _audit(
      action: 'erp_loyalty_adjust',
      entityType: 'members',
      entityId: '$memberId',
      details: '$points — $reason',
      beforeValue: '$beforePoints نقطة',
      afterValue: '${beforePoints + points} نقطة',
    );
  }

  // ---------------------------------------------------------------------
  // المبيعات المعلّقة
  // ---------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getHoldSales() {
    return database.query('hold_sales', orderBy: 'id DESC');
  }

  Future<int> saveHoldSale({
    required String reference,
    required String payload,
    required double total,
    int? branchId,
  }) async {
    final id = await database.insert('hold_sales', {
      'reference': reference,
      'payload': payload,
      'total': total,
      'branchId': branchId,
      'createdAt': _now(),
    });
    await _audit(
      action: 'erp_hold_sale_save',
      entityType: 'hold_sales',
      entityId: '$id',
      details: reference,
    );
    return id;
  }

  Future<void> deleteHoldSale(int id) async {
    await database.rawDelete('DELETE FROM hold_sales WHERE id = ?', [id]);
    await _audit(
      action: 'erp_hold_sale_delete',
      entityType: 'hold_sales',
      entityId: '$id',
    );
  }

  // ---------------------------------------------------------------------
  // الموظفون والرواتب والسلف
  // ---------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getEmployees({int? branchId}) {
    return database.query(
      'employees',
      where: branchId == null ? null : '(branchId IS NULL OR branchId = ?)',
      whereArgs: branchId == null ? null : [branchId],
      orderBy: 'id DESC',
    );
  }

  Future<int> addEmployee({
    required String name,
    String? phone,
    String? position,
    double salary = 0,
    int? branchId,
    String? notes,
  }) async {
    if (name.trim().isEmpty) {
      throw ArgumentError('يرجى إدخال اسم الموظف');
    }
    final phoneErr = InputValidators.phoneError(phone);
    if (phoneErr != null) throw ArgumentError(phoneErr);
    if (salary < 0) {
      throw ArgumentError('الراتب لا يمكن أن يكون سالبًا');
    }
    branchId = await _branchOrActive(branchId);
    final id = await database.insert('employees', {
      'name': name.trim(),
      'phone': phone,
      'position': position,
      'salary': salary,
      'branchId': branchId,
      'isActive': 1,
      'notes': notes,
      'createdAt': DateTime.now().toIso8601String(),
    });
    await _audit(action: 'erp_employee_create', entityType: 'employees', entityId: '$id', details: name);
    return id;
  }

  Future<void> updateEmployee(
    int id, {
    String? name,
    String? phone,
    String? position,
    double? salary,
  }) async {
    final phoneErr = InputValidators.phoneError(phone);
    if (phoneErr != null) throw ArgumentError(phoneErr);
    if (salary != null && salary < 0) {
      throw ArgumentError('الراتب لا يمكن أن يكون سالبًا');
    }
    final data = <String, dynamic>{
      if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      'phone': phone,
      'position': position,
      if (salary != null) 'salary': salary,
    };
    await database.update('employees', data, where: 'id = ?', whereArgs: [id]);
    await _audit(
      action: 'erp_employee_update',
      entityType: 'employees',
      entityId: '$id',
      details: name ?? 'تعديل بيانات الموظف',
    );
  }

  Future<void> deleteEmployee(int id) async {
    await database.transaction((txn) async {
      await txn.rawDelete('DELETE FROM salary_payments WHERE employeeId = ?', [id]);
      await txn.rawDelete('DELETE FROM employee_advances WHERE employeeId = ?', [id]);
      await txn.rawDelete('DELETE FROM employees WHERE id = ?', [id]);
    });
    await _audit(action: 'erp_employee_delete', entityType: 'employees', entityId: '$id');
  }

  Future<List<Map<String, dynamic>>> getSalaryPayments() {
    return database.query('salary_payments', orderBy: 'id DESC', limit: 300);
  }

  Future<int> paySalary({
    required int employeeId,
    required double amount,
    String? period,
    String? notes,
  }) async {
    await _requireErp();
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'مبلغ الراتب يجب أن يكون أكبر من صفر');
    }
    final employees = await database.query(
      'employees',
      columns: ['name'],
      where: 'id = ?',
      whereArgs: [employeeId],
      limit: 1,
    );
    final employeeName = employees.isNotEmpty
        ? employees.first['name']?.toString() ?? 'موظف'
        : 'موظف';
    final mainTreasury = await database.query(
      'treasuries',
      where: 'isMain = 1',
      limit: 1,
    );
    final int? treasuryId = mainTreasury.isNotEmpty
        ? _asInt(mainTreasury.first['id'])
        : null;

    final now = DateTime.now();
    final createdAt = now.toIso8601String();
    final today = createdAt.substring(0, 10);
    final reference = 'SAL-${now.millisecondsSinceEpoch}';

    late final int paymentId;
    await database.transaction((txn) async {
      paymentId = await txn.insert('salary_payments', {
        'employeeId': employeeId,
        'amount': amount,
        'period': period,
        'paymentDate': today,
        'notes': notes,
        'createdAt': createdAt,
      });

      // الراتب مصروف حقيقي → يظهر في المدفوعات والتقارير المالية
      await txn.insert('payments', {
        'description': 'راتب الموظف: $employeeName',
        'amount': amount,
        'date': today,
        'createdAt': createdAt,
        'type': 'مصروف',
        'paymentMethod': 'نقدي',
      });

      if (treasuryId != null) {
        await txn.rawUpdate(
          'UPDATE treasuries SET balance = COALESCE(balance, 0) - ? WHERE id = ?',
          [amount, treasuryId],
        );
        await txn.insert('treasury_transactions', {
          'treasuryId': treasuryId,
          'reference': reference,
          'amount': -amount,
          'type': 'salary',
          'description': 'راتب $employeeName${period == null ? '' : ' — $period'}',
          'paymentMethod': 'نقدي',
          'createdAt': createdAt,
        });
      }
    });

    await _audit(
      action: 'erp_salary_payment',
      entityType: 'salary_payments',
      entityId: '$paymentId',
      details: '$employeeName — $amount',
    );
    return paymentId;
  }

  Future<List<Map<String, dynamic>>> getAdvances() {
    return database.query('employee_advances', orderBy: 'id DESC', limit: 300);
  }

  Future<int> _mainTreasuryId() async {
    final rows = await database.query(
      'treasuries',
      where: 'isMain = 1',
      limit: 1,
    );
    return rows.isNotEmpty ? (_asInt(rows.first['id']) ?? 0) : 0;
  }

  Future<int> addAdvance({
    required int employeeId,
    required double amount,
    int months = 1,
    String? note,
  }) async {
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'مبلغ السلفة يجب أن يكون أكبر من صفر');
    }
    final monthly = months > 0 ? amount / months : amount;
    final treasuryId = await _mainTreasuryId();
    final createdAt = DateTime.now().toIso8601String();
    final reference = 'ADV-${DateTime.now().millisecondsSinceEpoch}';

    late final int id;
    await database.transaction((txn) async {
      id = await txn.insert('employee_advances', {
        'employeeId': employeeId,
        'amount': amount,
        'months': months,
        'monthlyAmount': monthly,
        'paidAmount': 0,
        'status': 'نشط',
        'note': note,
        'createdAt': createdAt,
      });
      if (treasuryId > 0) {
        await txn.rawUpdate(
          'UPDATE treasuries SET balance = COALESCE(balance, 0) - ? WHERE id = ?',
          [amount, treasuryId],
        );
        await txn.insert('treasury_transactions', {
          'treasuryId': treasuryId,
          'reference': reference,
          'amount': -amount,
          'type': 'advance_out',
          'description': 'سلفة للموظف #$employeeId',
          'paymentMethod': 'نقدي',
          'createdAt': createdAt,
        });
      }
    });
    await _audit(action: 'erp_advance_create', entityType: 'employee_advances', entityId: '$id', details: '$employeeId: $amount');
    return id;
  }

  Future<void> payAdvanceInstallment(int id, double amount) async {
    if (amount <= 0) return;
    final rows = await database.query('employee_advances', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return;
    final paid = ((rows.first['paidAmount'] as num?) ?? 0).toDouble() + amount;
    final total = ((rows.first['amount'] as num?) ?? 0).toDouble();
    final employeeId = _asInt(rows.first['employeeId']) ?? 0;
    final treasuryId = await _mainTreasuryId();
    final createdAt = DateTime.now().toIso8601String();

    await database.transaction((txn) async {
      await txn.update(
        'employee_advances',
        {'paidAmount': paid, 'status': paid >= total ? 'مسدّد' : 'نشط'},
        where: 'id = ?',
        whereArgs: [id],
      );
      if (treasuryId > 0) {
        await txn.rawUpdate(
          'UPDATE treasuries SET balance = COALESCE(balance, 0) + ? WHERE id = ?',
          [amount, treasuryId],
        );
        await txn.insert('treasury_transactions', {
          'treasuryId': treasuryId,
          'reference': 'ADV-RET-$id-${DateTime.now().millisecondsSinceEpoch}',
          'amount': amount,
          'type': 'advance_in',
          'description': 'ردّ سلفة — الموظف #$employeeId',
          'paymentMethod': 'نقدي',
          'createdAt': createdAt,
        });
      }
    });
    await _audit(action: 'erp_advance_payment', entityType: 'employee_advances', entityId: '$id', details: '$amount');
  }

  // سجل التدقيق
  // ---------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getAuditLog({int limit = 200}) {
    return database.query('audit_log', orderBy: 'id DESC', limit: limit);
  }
}
