import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../utils/input_validators.dart';

class GymBranch {
  final int? id;
  final String name;
  final String? phone;
  final String? address;
  final bool isMain;
  final String status;
  final String? notes;

  const GymBranch({
    this.id,
    required this.name,
    this.phone,
    this.address,
    this.isMain = false,
    this.status = 'نشط',
    this.notes,
  });

  factory GymBranch.fromMap(Map<String, dynamic> map) {
    return GymBranch(
      id: map['id'] as int?,
      name: map['name'] as String? ?? '',
      phone: map['phone'] as String?,
      address: map['address'] as String?,
      isMain: (map['isMain'] as int? ?? 0) == 1,
      status: map['status'] as String? ?? 'نشط',
      notes: map['notes'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'phone': phone,
      'address': address,
      'isMain': isMain ? 1 : 0,
      'status': status,
      'notes': notes,
    };
  }
}

class GymHall {
  final int? id;
  final int branchId;
  final String branchName;
  final String name;
  final String type; // fitness, cardio, studio, boxing, lockers, spa
  final int capacity;
  final String status;
  final String? notes;

  const GymHall({
    this.id,
    required this.branchId,
    required this.branchName,
    required this.name,
    this.type = 'fitness',
    this.capacity = 30,
    this.status = 'نشط',
    this.notes,
  });

  factory GymHall.fromMap(Map<String, dynamic> map) {
    return GymHall(
      id: map['id'] as int?,
      branchId: map['branchId'] as int? ?? 1,
      branchName: map['branchName'] as String? ?? 'الفرع الرئيسي',
      name: map['name'] as String? ?? '',
      type: map['type'] as String? ?? 'fitness',
      capacity: (map['capacity'] as num?)?.toInt() ?? 30,
      status: map['status'] as String? ?? 'نشط',
      notes: map['notes'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'branchId': branchId,
      'branchName': branchName,
      'name': name,
      'type': type,
      'capacity': capacity,
      'status': status,
      'notes': notes,
    };
  }
}

class GymBranchesService {
  final Database database;

  GymBranchesService({required this.database});

  Future<List<GymBranch>> getBranches() async {
    try {
      final rows = await database.query('gym_branches', orderBy: 'isMain DESC, id ASC');
      return rows.map((r) => GymBranch.fromMap(r)).toList();
    } catch (e) {
      debugPrint('[GymBranchesService] getBranches error: $e');
      return [];
    }
  }

  Future<int> addBranch({
    required String name,
    String? phone,
    String? address,
    bool isMain = false,
    String? notes,
  }) async {
    if (name.trim().isEmpty) {
      throw ArgumentError('يرجى كتابة اسم الفرع');
    }
    final phoneErr = InputValidators.phoneError(phone);
    if (phoneErr != null) throw ArgumentError(phoneErr);
    if (isMain) {
      await database.update('gym_branches', {'isMain': 0});
    }
    return await database.insert('gym_branches', {
      'name': name.trim(),
      'phone': phone?.trim(),
      'address': address?.trim(),
      'isMain': isMain ? 1 : 0,
      'status': 'نشط',
      'notes': notes?.trim(),
    });
  }

  Future<void> updateBranch(GymBranch branch) async {
    if (branch.id == null) return;
    final phoneErr = InputValidators.phoneError(branch.phone);
    if (phoneErr != null) throw ArgumentError(phoneErr);
    if (branch.isMain) {
      await database.update('gym_branches', {'isMain': 0});
    }
    await database.update(
      'gym_branches',
      branch.toMap(),
      where: 'id = ?',
      whereArgs: [branch.id],
    );
    // Update branchName in halls
    await database.update(
      'gym_halls',
      {'branchName': branch.name},
      where: 'branchId = ?',
      whereArgs: [branch.id],
    );
  }

  Future<void> deleteBranch(int branchId) async {
    await database.delete('gym_halls', where: 'branchId = ?', whereArgs: [branchId]);
    await database.delete('gym_branches', where: 'id = ?', whereArgs: [branchId]);
  }

  Future<List<GymHall>> getHalls({int? branchId, String? type}) async {
    try {
      List<String> where = [];
      List<dynamic> args = [];

      if (branchId != null) {
        // صالة قديمة بلا فرع تظهر ولا تختفي (C-D5).
        where.add('(branchId IS NULL OR branchId = ?)');
        args.add(branchId);
      }
      if (type != null && type.isNotEmpty && type != 'الكل') {
        where.add('type = ?');
        args.add(type);
      }

      final rows = await database.query(
        'gym_halls',
        where: where.isEmpty ? null : where.join(' AND '),
        whereArgs: args.isEmpty ? null : args,
        orderBy: 'branchId ASC, id ASC',
      );
      return rows.map((r) => GymHall.fromMap(r)).toList();
    } catch (e) {
      debugPrint('[GymBranchesService] getHalls error: $e');
      return [];
    }
  }

  Future<int> addHall({
    required int branchId,
    required String branchName,
    required String name,
    String type = 'fitness',
    int capacity = 30,
    String? notes,
  }) async {
    if (name.trim().isEmpty) {
      throw ArgumentError('يرجى إدخال اسم الصالة');
    }
    if (capacity <= 0) {
      throw ArgumentError('الطاقة الاستيعابية يجب أن تكون أكبر من صفر');
    }
    return await database.insert('gym_halls', {
      'branchId': branchId,
      'branchName': branchName,
      'name': name.trim(),
      'type': type,
      'capacity': capacity,
      'status': 'نشط',
      'notes': notes?.trim(),
    });
  }

  Future<void> updateHall(GymHall hall) async {
    if (hall.id == null) return;
    await database.update(
      'gym_halls',
      hall.toMap(),
      where: 'id = ?',
      whereArgs: [hall.id],
    );
  }

  Future<void> deleteHall(int hallId) async {
    await database.delete('gym_halls', where: 'id = ?', whereArgs: [hallId]);
  }
}
