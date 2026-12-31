import 'package:sqflite/sqflite.dart';
import '../../../../core/error/exceptions.dart' as core;
import '../../../../core/services/audit_log_service.dart';
import '../../../../core/services/branch_scope_service.dart';
import '../models/member_model.dart';

abstract class MembersLocalDataSource {
  Future<List<MemberModel>> getMembers();
  Future<MemberModel> addMember(MemberModel member);
  Future<void> deleteMember(int id);
  Future<void> updateMember(MemberModel member);
  Future<List<MemberModel>> searchMembers(String query, String filter);
  Future<bool> isPhoneDuplicate(String phone);
}

class MembersLocalDataSourceImpl implements MembersLocalDataSource {
  final Database database;

  MembersLocalDataSourceImpl({required this.database});

  Future<Set<String>> _columns(String table) async {
    final cols = await database.rawQuery('PRAGMA table_info($table)');
    return cols.map((c) => c['name'] as String).toSet();
  }

  @override
  Future<List<MemberModel>> getMembers() async {
    try {
      final branchId = await BranchScopeService(
        database: database,
      ).activeBranchId();
      // زائر تذكرة اليوم مش عضو: خارج قائمة الأعضاء (يظهر في تبويب التذاكر).
      final List<Map<String, dynamic>> maps = await database.query(
        'members',
        where: branchId == null
            ? "(subscriptionType IS NULL OR subscriptionType != 'دخول يومي')"
            : "branchId = ? AND (subscriptionType IS NULL OR subscriptionType != 'دخول يومي')",
        whereArgs: branchId == null ? null : [branchId],
      );
      return maps.map((map) => MemberModel.fromJson(map)).toList();
    } catch (e) {
      throw core.DatabaseException();
    }
  }

  @override
  Future<MemberModel> addMember(MemberModel member) async {
    try {
      final original = DateTime.tryParse(member.originalDateTime ?? '');
      if (member.entrySource == 'ledger' &&
          original != null &&
          original.isAfter(DateTime.now())) {
        throw core.DatabaseException(
          'تاريخ الدفتر لا يمكن أن يكون في المستقبل',
        );
      }
      // تاريخ الدفع منفصل عن بدء الاشتراك: اشتراك بادئ يوم 23
      // والدفع النهاردة → الفلوس تظهر في يوم الدفع الحقيقي.
      final paymentAt = DateTime.tryParse(member.paymentDateTime ?? '');
      if (paymentAt != null && paymentAt.isAfter(DateTime.now())) {
        throw core.DatabaseException('تاريخ الدفع لا يمكن أن يكون في المستقبل');
      }
      if (member.phone != null && member.phone!.isNotEmpty) {
        final existing = await database.query(
          'members',
          where: 'phone = ?',
          whereArgs: [member.phone],
        );
        if (existing.isNotEmpty) {
          throw core.DatabaseException('رقم الهاتف مسجل بالفعل لعضو آخر');
        }
      }

      // Auto-generate code if empty or check uniqueness if provided
      String memberCode = member.code?.trim() ?? '';
      if (memberCode.isEmpty) {
        final maxIdResult = await database.rawQuery(
          'SELECT MAX(id) as maxId FROM members',
        );
        final nextId = (Sqflite.firstIntValue(maxIdResult) ?? 0) + 1;
        memberCode = (1000 + nextId).toString();
      } else {
        final existingCode = await database.query(
          'members',
          where: 'code = ?',
          whereArgs: [memberCode],
        );
        if (existingCode.isNotEmpty) {
          throw core.DatabaseException('كود العضو مسجل بالفعل لعضو آخر');
        }
      }

      final data = member.toJson();
      data.remove('id');
      data['code'] = memberCode;
      final memberCols = await _columns('members');
      if (memberCols.contains('entrySource')) {
        data['entrySource'] = member.entrySource;
      }
      if (memberCols.contains('enteredAt')) {
        data['enteredAt'] = DateTime.now().toIso8601String();
      }
      data['branchId'] ??= await BranchScopeService(
        database: database,
      ).activeBranchId();

      final price = member.initialPrice ?? 0.0;
      final createdAt = DateTime.now().toIso8601String();

      final subCols = await _columns('subscriptions');
      final payCols = await _columns('payments');
      final id = await database.transaction((txn) async {
        final newId = await txn.insert('members', data);

        // Automatically register initial subscription
        await txn.insert('subscriptions', {
          'memberId': newId,
          'type': member.subscriptionType,
          'startDate': member.startDate,
          'endDate': member.endDate,
          'price': member.subscriptionPrice ?? price,
          'status': member.status,
          if (subCols.contains('entrySource'))
            'entrySource': member.entrySource,
          if (subCols.contains('enteredAt')) 'enteredAt': createdAt,
        });

        // Automatically register initial payment to treasury if price > 0.
        // تاريخ الدفع في date للتقارير والدرج: الافتراضي تاريخ الدفع
        // المختار (النهاردة في شاشة النقل)، وإن لم يُمرَّر فالتاريخ
        // الأصلي كما كان. وقت الإدخال الفعلي منفصل في createdAt.
        if (price > 0) {
          await txn.insert('payments', {
            'memberId': newId,
            'description': 'اشتراك جديد - ${member.name}',
            'amount': price,
            'date':
                member.paymentDateTime ??
                member.originalDateTime ??
                member.startDate,
            'createdAt': createdAt,
            'paymentMethod': member.paymentMethod,
            'type': 'إيراد',
            if (payCols.contains('entrySource'))
              'entrySource': member.entrySource,
          });
        }

        return newId;
      });

      if (member.entrySource == 'ledger') {
        try {
          await AuditLogService(database: database).log(
            action: 'إدخال عضو من دفتر',
            entityType: 'member',
            entityId: '$id',
            details:
                '${member.name} — بدء الاشتراك في الدفتر: '
                '${member.originalDateTime ?? member.startDate} — '
                'تاريخ الدفع: '
                '${member.paymentDateTime ?? member.originalDateTime ?? member.startDate} — '
                'وقت الإدخال: ${DateTime.now().toIso8601String()} — '
                'اشتراك ${member.subscriptionType} حتى ${member.endDate} — '
                'إجمالي ${member.subscriptionPrice ?? price} — مدفوع $price — '
                'متبقي ${((member.subscriptionPrice ?? price) - price).toStringAsFixed(2)}',
          );
        } catch (_) {}
      }

      return member.copyWith(id: id, code: memberCode);
    } catch (e) {
      if (e is core.DatabaseException) {
        rethrow;
      }
      throw core.DatabaseException(
        'حدث خطأ في قاعدة البيانات: ${e.toString()}',
      );
    }
  }

  @override
  Future<bool> isPhoneDuplicate(String phone) async {
    try {
      final result = await database.query(
        'members',
        where: 'phone = ?',
        whereArgs: [phone],
      );
      return result.isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  @override
  Future<void> deleteMember(int id) async {
    try {
      final rows = await database.query(
        'members',
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      final memberName = rows.isNotEmpty
          ? (rows.first['name'] as String?)
          : null;
      await database.delete('members', where: 'id = ?', whereArgs: [id]);
      try {
        await AuditLogService(database: database).log(
          action: 'حذف عضو',
          entityType: 'member',
          entityId: '$id',
          details: memberName,
        );
      } catch (_) {}
    } catch (e) {
      throw core.DatabaseException();
    }
  }

  @override
  Future<void> updateMember(MemberModel member) async {
    try {
      // منع تكرار رقم الهاتف بين الأعضاء
      if (member.phone != null && member.phone!.isNotEmpty) {
        final existing = await database.query(
          'members',
          where: 'phone = ? AND id != ?',
          whereArgs: [member.phone, member.id],
        );
        if (existing.isNotEmpty) {
          throw core.DatabaseException('رقم الهاتف مسجل بالفعل لعضو آخر');
        }
      }

      // قراءة القيم القديمة قبل التعديل (لتوثيق ما تغيّر)
      final before = await database.query(
        'members',
        where: 'id = ?',
        whereArgs: [member.id],
        limit: 1,
      );
      final oldRow = before.isNotEmpty ? before.first : null;

      await database.update(
        'members',
        member.toJson(),
        where: 'id = ?',
        whereArgs: [member.id],
      );

      // تسجيل حركة التدقيق مع بيان التغييرات
      try {
        final changes = <String>[];
        void compare(String label, String? oldValue, String? newValue) {
          if ((oldValue ?? '') != (newValue ?? '')) {
            changes.add('$label: "${oldValue ?? '—'}" ← "${newValue ?? '—'}"');
          }
        }

        if (oldRow != null) {
          compare('الاسم', oldRow['name'] as String?, member.name);
          compare('الهاتف', oldRow['phone'] as String?, member.phone);
          compare(
            'نوع الاشتراك',
            oldRow['subscriptionType'] as String?,
            member.subscriptionType,
          );
          compare(
            'تاريخ الانتهاء',
            oldRow['endDate'] as String?,
            member.endDate,
          );
          compare('الحالة', oldRow['status'] as String?, member.status);
          compare(
            'البرنامج التدريبي',
            oldRow['trainingProgram'] as String?,
            member.trainingProgram,
          );
          compare(
            'الوزن',
            '${oldRow['weight'] ?? '—'}',
            '${member.weight ?? '—'}',
          );
          compare(
            'الطول',
            '${oldRow['height'] ?? '—'}',
            '${member.height ?? '—'}',
          );
        }

        await AuditLogService(database: database).log(
          action: 'تعديل بيانات عضو',
          entityType: 'member',
          entityId: '${member.id}',
          details: changes.isEmpty
              ? '${member.name} (بدون تغييرات جوهرية)'
              : '${member.name} — ${changes.join(' • ')}',
        );
      } catch (_) {}
    } catch (e) {
      if (e is core.DatabaseException) rethrow;
      throw core.DatabaseException();
    }
  }

  @override
  Future<List<MemberModel>> searchMembers(String query, String filter) async {
    try {
      // زائر تذكرة اليوم مش عضو: خارج البحث في الأعضاء أيضًا.
      String whereClause =
          "(subscriptionType IS NULL OR subscriptionType != 'دخول يومي')";
      List<dynamic> whereArgs = [];

      if (query.isNotEmpty) {
        whereClause +=
            ' AND (name LIKE ? OR CAST(id AS TEXT) LIKE ? OR code LIKE ? OR phone LIKE ?)';
        whereArgs.addAll(['%$query%', '%$query%', '%$query%', '%$query%']);
      }

      if (filter != 'الكل') {
        if (whereClause.isNotEmpty) whereClause += ' AND ';
        whereClause += 'status = ?';
        whereArgs.add(filter);
      }

      final branchId = await BranchScopeService(
        database: database,
      ).activeBranchId();
      if (branchId != null) {
        if (whereClause.isNotEmpty) whereClause += ' AND ';
        whereClause += 'branchId = ?';
        whereArgs.add(branchId);
      }
      final List<Map<String, dynamic>> maps = await database.query(
        'members',
        where: whereClause.isNotEmpty ? whereClause : null,
        whereArgs: whereArgs.isNotEmpty ? whereArgs : null,
      );
      return maps.map((map) => MemberModel.fromJson(map)).toList();
    } catch (e) {
      throw core.DatabaseException();
    }
  }
}
