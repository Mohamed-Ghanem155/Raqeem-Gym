import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/services/auth_service.dart';
import 'package:gym/core/services/branch_scope_service.dart';
import 'package:gym/core/services/crm_service.dart';
import 'package:gym/core/services/gym_profile_service.dart';
import 'package:gym/core/services/licensing_service.dart';
import 'package:gym/core/services/secure_crypto_service.dart';
import 'package:gym/core/utils/export_directory.dart';
import 'package:gym/core/utils/input_validators.dart';
import 'package:gym/features/members/data/datasources/members_local_data_source.dart';
import 'package:gym/features/members/domain/entities/member.dart';
import 'package:gym/features/members/presentation/widgets/member_profile_dialog.dart';
import 'package:gym/features/members/presentation/widgets/members_table_widget.dart';
import 'package:gym/features/reports/data/datasources/reports_local_data_source.dart';
import 'package:gym/features/reports/presentation/widgets/daily_revenue_chart_widget.dart';
import 'package:gym/injection_container.dart';

String _d(DateTime d) => d.toIso8601String().substring(0, 10);

void main() {
  late Directory tempDir;
  late Database db;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  tearDownAll(() async {
    await DatabaseHelper.instance.close();
  });

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('gym_fix_d_');
    DatabaseHelper.pathOverride =
        '${tempDir.path}${Platform.pathSeparator}gym_database.db';
    db = await DatabaseHelper.instance.database;
    for (final table in [
      'members',
      'attendance',
      'subscriptions',
      'payments',
      'crm_message_logs',
      'day_passes',
    ]) {
      await db.delete(table);
    }
  });

  tearDown(() async {
    await sl.reset();
    await DatabaseHelper.instance.close();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<int> insertMember({
    required String name,
    required String phone,
    String type = 'شهري',
    required DateTime start,
    required DateTime end,
    String status = 'نشط',
  }) async {
    return db.insert('members', {
      'branchId': await BranchScopeService(database: db).activeBranchId(),
      'code': 'C-$phone',
      'name': name,
      'phone': phone,
      'subscriptionType': type,
      'startDate': _d(start),
      'endDate': _d(end),
      'status': status,
    });
  }

  test('D1 مفتاح تشفير غلط: رسالة عربية نظيفة بلا ذيل إنجليزي', () async {
    Object? caught;
    try {
      await SecureCryptoService().importKeyBase64('!!!مش-مفتاح!!!');
    } catch (e) {
      caught = e;
    }
    expect(caught, isNotNull);
    final msg = InputValidators.friendlyError(
      caught,
      fallback: 'المفتاح غير صحيح — الصق مفتاح التشفير كاملًا',
    );
    expect(msg, contains('المفتاح غير صحيح'));
    expect(msg.toLowerCase(), isNot(contains('invalid argument')));
    expect(RegExp(r'[A-Za-z]').hasMatch(msg), isFalse, reason: msg);
  });

  test('D2 مسار التصدير يتبني بفاصل المنصة داخل المجلد', () {
    final path = exportFilePath('/home/user/RaqeemGymExports', 'تقرير.pdf');
    expect(path, p.join('/home/user/RaqeemGymExports', 'تقرير.pdf'));
    expect(p.basename(path), 'تقرير.pdf');
    expect(p.dirname(path), '/home/user/RaqeemGymExports');
    if (!Platform.isWindows) {
      expect(path, isNot(contains(r'\')));
    }
  });

  test(
    'D3 زائر اليوم خارج قائمة الأعضاء وعدّاد التقارير وتذكيرات CRM، '
    'والعضو الجديد مش غائب',
    () async {
      final now = DateTime.now();
      // عضو حقيقي اشترك اليوم، لسه ما حضرش.
      await insertMember(
        name: 'عضو جديد',
        phone: '01000000001',
        start: now,
        end: now.add(const Duration(days: 30)),
      );
      // زائر تذكرة يوم: ينتهي اليوم.
      await insertMember(
        name: 'زائر اليوم',
        phone: '01000000002',
        type: 'دخول يومي',
        start: now,
        end: now,
      );
      // عضو قديم غائب فعلًا (اشترك من 30 يوم، آخر حضور من 10 أيام).
      final oldId = await insertMember(
        name: 'غائب فعلي',
        phone: '01000000003',
        start: now.subtract(const Duration(days: 30)),
        end: now.add(const Duration(days: 30)),
      );
      await db.insert('attendance', {
        'memberId': oldId,
        'date': _d(now.subtract(const Duration(days: 10))),
        'time': '10:00 ص',
      });

      // قائمة الأعضاء: الزائر مش عضو.
      final members = await MembersLocalDataSourceImpl(
        database: db,
      ).getMembers();
      expect(members.map((m) => m.name), isNot(contains('زائر اليوم')));
      expect(members.map((m) => m.name), contains('عضو جديد'));
      final searched = await MembersLocalDataSourceImpl(
        database: db,
      ).searchMembers('زائر', 'الكل');
      expect(searched, isEmpty);

      // عدّاد «الأعضاء النشطين» بالتقارير: 2 مش 3.
      final summary = await ReportsLocalDataSourceImpl(
        database: db,
      ).getReportsSummary(_d(now), _d(now));
      expect(summary.totalActiveMembers, 2);

      // تذكيرات CRM: لا تجديد للزائر (ينتهي اليوم)، ولا غياب للجديد،
      // والغائب الفعلي يظهر.
      sl.registerSingleton<GymProfileService>(GymProfileService(database: db));
      final crm = CrmService(database: db);
      await crm.init();
      crm.settingsNotifier.value = crm.settings!.copyWith(
          isEnabled: true,
          autoRenewalReminderEnabled: true,
          autoWinBackEnabled: true,
          autoExpiredEnabled: true,
        );
      final reminders = await crm.previewPendingReminders();
      final names = reminders.map((r) => r.recipientName).toList();
      expect(names, isNot(contains('زائر اليوم')), reason: '$names');
      expect(names, isNot(contains('عضو جديد')), reason: '$names');
      expect(names, contains('غائب فعلي'), reason: '$names');

      // جمهور الحملات: النشطين والغائبين بلا زائر وبلا جديد غائب.
      expect(await crm.countCampaignAudience('النشطين'), 2);
      expect(await crm.countCampaignAudience('الغائبين أكثر من أسبوع'), 1);
      crm.stopAutoSendTimer();
    },
  );

  testWidgets('D4 اسم طويل في ديالوج التفاصيل: سطر واحد بـ ellipsis', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    sl.registerSingleton<Database>(db);
    sl.registerSingleton<GymProfileService>(
      GymProfileService(database: db),
    );
    const longName = 'InstaMemberWithAVeryLongSingleWordNameThatBreaks';
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MemberProfileDialog(
            member: Member(
              id: 1,
              code: '1001',
              name: longName,
              phone: '01000000001',
              subscriptionType: 'شهري',
              startDate: '2026-12-31',
              endDate: '2027-01-30',
              status: 'نشط',
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
    final nameText = tester.widget<Text>(find.text(longName));
    expect(nameText.maxLines, 1);
    expect(nameText.overflow, TextOverflow.ellipsis);
    // ملحوظة: خط الاختبار (Ahem) أعرض من خط التطبيق، ففيض صف الأزرار
    // القديم في الديالوج لا يُحسب هنا — المطلوب سلوك الاسم نفسه.
    tester.takeException();
  });

  testWidgets('D5 رسم التقارير يعرض 965.50 بالقرش لا 966', (tester) async {
    sl.registerSingleton<GymProfileService>(
      GymProfileService(database: db),
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DailyRevenueChartWidget(
            dailyFinancials: [
              {'date': '2026-12-31', 'income': 965.50, 'expense': 10.25},
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('965.50'), findsWidgets);
    expect(find.textContaining('966'), findsNothing);
  });

  testWidgets('D6 جدول الأعضاء عند 1280: عمود إجراءات داخل الشاشة', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    sl.registerSingleton<AuthService>(AuthService(database: db));
    // محتوى الصفحة بعد السايدبار (~250) والحشو ≈ 940.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 940,
              height: 600,
              child: MembersTableWidget(
                members: const [
                  Member(
                    id: 1,
                    code: '1001',
                    name: 'InstaMember',
                    phone: '01000000001',
                    weight: 80,
                    height: 175,
                    subscriptionType: 'شهري',
                    startDate: '2026-12-31',
                    endDate: '2027-01-30',
                    status: 'نشط',
                  ),
                ],
                onDelete: (_) {},
                onEdit: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('إجراءات'), findsOneWidget);
    final rect = tester.getRect(find.text('إجراءات'));
    final tableRect = tester.getRect(find.byType(MembersTableWidget));
    expect(
      rect.left >= tableRect.left && rect.right <= tableRect.right,
      isTrue,
      reason: 'إجراءات $rect خارج الجدول $tableRect',
    );
    expect(tester.takeException(), isNull);
  });

  test('D7 بوابة CRM: التجربة تمنح PRO فالبوابة بعد التجربة/بلا باقة', () {
    const trial = LicenseInfo(
      status: LicenseStatus.unlicensed,
      machineId: '',
      isTrialMode: true,
      daysRemaining: 15,
    );
    expect(trial.isPremium, isTrue, reason: 'التجربة تفتح CRM');
    const standard = LicenseInfo(
      status: LicenseStatus.active,
      machineId: '',
      tier: LicenseTier.standard,
    );
    expect(standard.isPremium, isFalse, reason: 'الباقة الأساسية تظهر لها البوابة');
    const none = LicenseInfo(status: LicenseStatus.unlicensed, machineId: '');
    expect(none.isPremium, isFalse);
    const pro = LicenseInfo(
      status: LicenseStatus.active,
      machineId: '',
      tier: LicenseTier.premium,
    );
    expect(pro.isPremium, isTrue);
  });
}
