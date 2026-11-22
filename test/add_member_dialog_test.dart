import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/services/gym_profile_service.dart';
import 'package:gym/features/members/domain/entities/member.dart';
import 'package:gym/features/members/presentation/widgets/add_member_dialog.dart';
import 'package:gym/injection_container.dart';

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final db = await openDatabase(
      inMemoryDatabasePath,
      version: 1,
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE gym_profile (id INTEGER PRIMARY KEY, gymName TEXT, phone TEXT, address TEXT, slogan TEXT, currency TEXT)',
        );
        await db.insert('gym_profile', {
          'id': 1,
          'gymName': 'MG-Raqeem Gym',
          'phone': '01000000000',
          'address': 'الفرع الرئيسي',
          'slogan': 'لياقتك أولويتنا',
          'currency': 'ج.م',
        });
      },
    );
    if (!sl.isRegistered<GymProfileService>()) {
      sl.registerLazySingleton<GymProfileService>(() => GymProfileService(database: db));
    }
  });

  testWidgets('زر حفظ وإضافة يرفع الحدث للأب مع بيانات العضو', (tester) async {
    Member? added;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () => showDialog(
              context: context,
              builder: (_) => AddMemberDialog(onAdd: (m) => added = m),
            ),
            child: const Text('افتح'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();

    final nameField = find.byType(TextFormField).at(1);
    expect(nameField, findsOneWidget);

    await tester.enterText(nameField, 'أحمد');
    await tester.tap(find.text('حفظ وإضافة'));
    await tester.pumpAndSettle();

    expect(added, isNotNull, reason: 'onAdd يجب أن يُستدعى بعد الضغط على حفظ وإضافة');
    expect(added!.name, 'أحمد');
    expect(added!.subscriptionType, 'شهر');
  });

  testWidgets('اسم العضو فارغ → لا يُستدعى onAdd وتظهر رسالة التحقق', (tester) async {
    Member? added;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () => showDialog(
              context: context,
              builder: (_) => AddMemberDialog(onAdd: (m) => added = m),
            ),
            child: const Text('افتح'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('حفظ وإضافة'));
    await tester.pumpAndSettle();

    expect(added, isNull, reason: 'حقل الاسم مطلوب — يجب رفض الحفظ');
    expect(find.text('مطلوب إدخال الاسم'), findsOneWidget);
  });
}
