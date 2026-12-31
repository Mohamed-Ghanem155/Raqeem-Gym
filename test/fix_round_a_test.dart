import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/error/failures.dart';
import 'package:gym/core/models/app_user.dart';
import 'package:gym/core/services/admin_recovery_service.dart';
import 'package:gym/core/services/audit_log_service.dart';
import 'package:gym/core/services/auth_service.dart';
import 'package:gym/core/services/dialog_bus.dart';
import 'package:gym/core/services/external_scanner_service.dart';
import 'package:gym/core/services/follow_up_automation_service.dart';
import 'package:gym/core/services/gym_profile_service.dart';
import 'package:gym/core/services/licensing_service.dart';
import 'package:gym/core/services/shift_service.dart';
import 'package:gym/core/services/thermal_printer_service.dart';
import 'package:gym/features/auth/domain/repositories/auth_repository.dart';
import 'package:gym/features/auth/domain/usecases/check_default_password.dart';
import 'package:gym/features/auth/domain/usecases/login_with_password.dart';
import 'package:gym/features/auth/domain/usecases/login_with_pin.dart';
import 'package:gym/features/auth/domain/usecases/logout.dart';
import 'package:gym/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:gym/features/auth/presentation/widgets/first_admin_setup_widget.dart';
import 'package:gym/features/dashboard/data/datasources/dashboard_local_data_source.dart';
import 'package:gym/features/dashboard/domain/entities/dashboard_stats.dart';
import 'package:gym/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:gym/features/dashboard/domain/usecases/get_dashboard_stats.dart';
import 'package:gym/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:gym/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:gym/features/dashboard/presentation/widgets/day_pass_dialog.dart';
import 'package:gym/features/dashboard/presentation/widgets/morning_brief_dialog.dart';
import 'package:gym/features/dashboard/presentation/widgets/stats_row_widget.dart';
import 'package:gym/features/members/domain/entities/body_measurement.dart';
import 'package:gym/features/members/domain/entities/member.dart';
import 'package:gym/features/members/presentation/widgets/add_measurement_dialog.dart';
import 'package:gym/features/members/presentation/widgets/add_member_dialog.dart';
import 'package:gym/features/payments/domain/entities/payment.dart';
import 'package:gym/features/payments/presentation/widgets/payment_receipt_dialog.dart';
import 'package:gym/features/subscriptions/data/datasources/subscriptions_local_data_source.dart';
import 'package:gym/injection_container.dart';

class _FakeAuthRepository implements AuthRepository {
  @override
  AppUser? get currentUser => null;
  @override
  ValueListenable<AppUser?> get currentUserNotifier =>
      ValueNotifier<AppUser?>(null);
  @override
  String? get lastLoginError => null;
  @override
  Future<bool> hasAnyUsers() async => false;
  @override
  Future<AppUser> createFirstAdmin({
    required String username,
    required String displayName,
    required String password,
    required String pin,
  }) async => AppUser(
    id: 1,
    username: username,
    displayName: displayName,
    role: UserRole.admin,
    createdAt: '2026-01-01',
  );
  @override
  Future<AppUser> loginWithPin(String pin) async => throw Exception('no');
  @override
  Future<AppUser> loginWithPassword(String u, String p) async =>
      throw Exception('no');
  @override
  Future<void> logout() async {}
  @override
  Future<bool> hasDefaultPassword(int userId) async => false;
  @override
  Future<void> changePassword(int userId, String newPassword) async {}
}

class _FakeDashboardRepository implements DashboardRepository {
  @override
  Future<Either<Failure, DashboardStats>> getDashboardStats() async =>
      const Right(
        DashboardStats(
          newMembersThisMonth: 0,
          subscriptionsToFollowUp: 0,
          todaysRevenue: 60.50,
          todaysAttendance: 0,
          attendancePercentage: 0,
        ),
      );
}

class _FakeLicensingService extends LicensingService {
  _FakeLicensingService({required super.database});
  @override
  Future<String> getMachineId() async => 'TEST-PC-0001';
  @override
  String? verifyPasswordResetToken(
    String token,
    String machineId, {
    DateTime? now,
  }) => null;
}

String _day(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

void main() {
  late Database memDb;

  setUpAll(() async {
    await initializeDateFormatting('ar_AE');
    // خط عربي حقيقي حتى لا تنفجر الصفوف بخط الاختبار الافتراضي العريض.
    final fontLoader = FontLoader('Cairo')
      ..addFont(rootBundle.load('assets/fonts/Cairo_regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Cairo_700.ttf'));
    await fontLoader.load();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    memDb = await openDatabase(
      inMemoryDatabasePath,
      version: 1,
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE gym_profile (id INTEGER PRIMARY KEY, gymName TEXT, phone TEXT, address TEXT, slogan TEXT, currency TEXT)',
        );
        await db.execute(
          'CREATE TABLE members (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, phone TEXT, code TEXT, subscriptionType TEXT, startDate TEXT, endDate TEXT, status TEXT, notes TEXT)',
        );
        await db.execute(
          'CREATE TABLE attendance (id INTEGER PRIMARY KEY AUTOINCREMENT, memberId INTEGER, date TEXT, time TEXT)',
        );
        await db.execute(
          'CREATE TABLE payments (id INTEGER PRIMARY KEY AUTOINCREMENT, memberId INTEGER, description TEXT, amount REAL, date TEXT, type TEXT, paymentMethod TEXT)',
        );
        await db.execute(
          'CREATE TABLE app_settings (key TEXT PRIMARY KEY, value TEXT)',
        );
      },
    );
    if (!sl.isRegistered<Database>()) {
      sl.registerSingleton<Database>(memDb);
    }
    if (!sl.isRegistered<GymProfileService>()) {
      sl.registerSingleton<GymProfileService>(
        GymProfileService(database: memDb),
      );
    }
    if (!sl.isRegistered<ExternalScannerService>()) {
      sl.registerSingleton<ExternalScannerService>(ExternalScannerService());
    }
    if (!sl.isRegistered<ThermalPrinterService>()) {
      sl.registerSingleton<ThermalPrinterService>(
        ThermalPrinterService(database: memDb),
      );
    }
    if (!sl.isRegistered<FollowUpAutomationService>()) {
      sl.registerSingleton<FollowUpAutomationService>(
        FollowUpAutomationService(database: memDb),
      );
    }
    if (!sl.isRegistered<AuthService>()) {
      sl.registerSingleton<AuthService>(AuthService(database: memDb));
    }
    if (!sl.isRegistered<ShiftService>()) {
      sl.registerSingleton<ShiftService>(ShiftService(memDb));
    }
    if (!sl.isRegistered<DashboardBloc>()) {
      sl.registerFactory<DashboardBloc>(
        () => DashboardBloc(
          getDashboardStats: GetDashboardStats(_FakeDashboardRepository()),
        ),
      );
    }
  });

  Widget wrap(Widget child) => ScreenUtilInit(
    designSize: const Size(1920, 1080),
    builder: (_, __) => MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo'),
      home: Scaffold(body: child),
    ),
  );

  Future<void> openDialog(WidgetTester tester, Widget dialog) async {
    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) => ElevatedButton(
            onPressed: () =>
                showDialog(context: context, builder: (_) => dialog),
            child: const Text('افتح'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();
  }

  // A-D1
  test('A-D1 كود ترخيص غلط يعرض رسالة عربية بسيطة بلا مصطلحات تقنية', () async {
    final service = LicensingService(database: memDb);
    final info = service.verifyToken('INVALID-CODE-123', 'TEST-PC');
    expect(info.errorMessage, isNotNull);
    expect(info.errorMessage, isNot(contains('JWS')));
    expect(info.errorMessage, isNot(contains('Serialization')));
    expect(info.errorMessage, contains('كود الترخيص غير صحيح'));
  });

  // A-D3 + A-D4
  testWidgets(
    'A-D3/D4 إعداد المدير: الخطأ القديم يتمسح مع الكتابة والنص مقروء',
    (tester) async {
      final repo = _FakeAuthRepository();
      final bloc = AuthBloc(
        loginWithPinUseCase: LoginWithPinUseCase(repo),
        loginWithPasswordUseCase: LoginWithPasswordUseCase(repo),
        logoutUseCase: LogoutUseCase(repo),
        checkDefaultPasswordUseCase: CheckDefaultPasswordUseCase(repo),
        authRepository: repo,
      );
      addTearDown(bloc.close);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: const Color(0xFF1E293B),
            body: BlocProvider<AuthBloc>.value(
              value: bloc,
              child: const FirstAdminSetupWidget(
                errorMessage: 'اسم المستخدم مطلوب',
              ),
            ),
          ),
        ),
      );
      expect(find.text('اسم المستخدم مطلوب'), findsOneWidget);
      final fields = find.byType(TextField);
      // لون نص الإدخال فاتح مقروء على الخلفية الداكنة
      final firstField = tester.widget<TextField>(fields.first);
      expect(firstField.style?.color, Colors.white);
      await tester.enterText(fields.at(0), 'admin');
      await tester.pump();
      expect(
        find.text('اسم المستخدم مطلوب'),
        findsNothing,
        reason: 'الخطأ القديم لازم يتمسح أول ما المستخدم يصلح الحقل',
      );
      await tester.enterText(fields.at(2), 'short');
      await tester.enterText(fields.at(3), '12');
      await tester.tap(find.text('إنشاء حساب المدير'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('كلمة المرور يجب ألا تقل عن 8 أحرف'),
        findsOneWidget,
      );
      expect(
        find.textContaining('رمز PIN يجب أن يكون 4 أرقام'),
        findsOneWidget,
      );
    },
  );

  // A-D6/D7/D9/D10 (تذكرة يوم)
  testWidgets('A-D6/D7/D9/D10 تذكرة يوم: شيب يلغي الإجباري، هاتف، وقرش', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openDialog(tester, const DayPassDialog());
    final fields = find.byType(TextFormField);
    // الحقول: هاتف ثم سعر مخصص (الاسم TextField عادي)
    await tester.enterText(fields.last, 'abc');
    await tester.tap(find.text('تأكيد الدخول وتحصيل التذكرة'));
    await tester.pumpAndSettle();
    expect(find.text('أدخل سعرًا أكبر من صفر'), findsOneWidget);
    // اختيار شيب يمسح الخطأ ويلغي إجبارية المخصص
    await tester.tap(find.textContaining('70.00').first);
    await tester.pumpAndSettle();
    expect(find.text('أدخل سعرًا أكبر من صفر'), findsNothing);
    // هاتف قصير مرفوض
    await tester.enterText(fields.first, '123');
    await tester.tap(find.text('تأكيد الدخول وتحصيل التذكرة'));
    await tester.pumpAndSettle();
    expect(find.textContaining('من 10 إلى 15 رقمًا'), findsOneWidget);
    // مبلغ بالقرش يظهر كما هو بلا تقريب
    await tester.enterText(fields.first, '01000000001');
    await tester.enterText(fields.last, '65.50');
    await tester.pumpAndSettle();
    expect(find.textContaining('65.50'), findsWidgets);
    expect(find.textContaining('66'), findsNothing);
  });

  // A-D9 لوحة
  testWidgets('A-D9 إيراد اللوحة 60.50 يظهر بالقرش لا 61', (tester) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      wrap(
        const StatsRowWidget(
          stats: DashboardStats(
            newMembersThisMonth: 0,
            subscriptionsToFollowUp: 0,
            todaysRevenue: 60.50,
            todaysAttendance: 0,
            attendancePercentage: 0,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(find.textContaining('60.50'), findsOneWidget);
    expect(find.textContaining('61'), findsNothing);
  });

  // A-D10/D12/D16 إضافة عضو
  testWidgets(
    'A-D10/D12/D16 عضو: هاتف ومبلغ وقياسات، والمبلغ اليدوي لا يتبدل',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Member? added;
      await openDialog(tester, AddMemberDialog(onAdd: (m) => added = m));
      final fields = find.byType(TextFormField);
      // كود، اسم، هاتف، مبلغ، طول، وزن، برنامج، ملاحظات
      await tester.enterText(fields.at(1), 'عضو اختبار');
      await tester.enterText(fields.at(2), '123');
      await tester.enterText(fields.at(3), '0');
      await tester.enterText(fields.at(4), 'abc');
      await tester.enterText(fields.at(5), '9999');
      await tester.tap(find.text('حفظ وإضافة'));
      await tester.pumpAndSettle();
      expect(added, isNull);
      expect(find.textContaining('من 10 إلى 15 رقمًا'), findsOneWidget);
      expect(find.textContaining('أكبر من صفر'), findsOneWidget);
      expect(find.textContaining('الطول'), findsWidgets);
      expect(find.textContaining('الوزن'), findsWidgets);
      // مبلغ يدوي لا يتبدل عند تغيير النوع
      await tester.enterText(fields.at(2), '01000000022');
      await tester.enterText(fields.at(3), '900.50');
      await tester.enterText(fields.at(4), '175');
      await tester.enterText(fields.at(5), '70.5');
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('3 شهور').last);
      await tester.pumpAndSettle();
      final priceField = tester.widget<TextFormField>(
        find.byType(TextFormField).at(3),
      );
      expect(priceField.controller!.text, '900.50');
    },
  );

  // A-D12/D19 قياسات
  testWidgets('A-D19 قياسات مستحيلة مرفوضة برسائل عربية', (tester) async {
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    BodyMeasurement? saved;
    await openDialog(
      tester,
      AddMeasurementDialog(memberId: 1, onSave: (m) => saved = m),
    );
    final fields = find.byType(TextFormField);
    // تاريخ، وزن، طول، دهون، عضل، ماء، صدر، وسط، ذراع، فخذ، ملاحظات
    await tester.enterText(fields.at(1), '9999');
    await tester.enterText(fields.at(2), '175');
    await tester.enterText(fields.at(3), '150');
    await tester.enterText(fields.at(6), '5');
    await tester.tap(find.text('حفظ القياسات'));
    await tester.pumpAndSettle();
    expect(saved, isNull);
    expect(find.textContaining('الوزن'), findsWidgets);
    expect(find.textContaining('الدهون'), findsWidgets);
    expect(find.textContaining('الصدر'), findsWidgets);
  });

  // A-D11
  testWidgets('A-D11 زر عضو جديد السريع يطلب فتح ديالوج الإضافة', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    MorningBriefDialog.hasShownToday = true;
    DialogBus().consumeAddMemberRequest();
    int? navigatedTo;
    await tester.pumpWidget(
      wrap(
        DashboardPage(
          onNavigate: (i) async {
            navigatedTo = i;
            return true;
          },
        ),
      ),
    );
    // اللوحة فيها حركات مستمرة، فلا pumpAndSettle هنا.
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('عضو جديد'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(navigatedTo, 1);
    expect(
      DialogBus().consumeAddMemberRequest(),
      isTrue,
      reason: 'لازم طلب فتح ديالوج الإضافة يوصل لصفحة الأعضاء',
    );
    // فك الشجرة وتصريف مؤقّتات اللوحة حتى لا تبقى معلّقة بعد الاختبار.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pump(const Duration(seconds: 5));
  });

  // A-D13
  test('A-D13 رسالة تبويب الشركة تقول كود الشركة لا كود الاسترداد', () async {
    final db = await openDatabase(inMemoryDatabasePath);
    addTearDown(db.close);
    await db.execute(
      'CREATE TABLE users (id INTEGER PRIMARY KEY AUTOINCREMENT, username TEXT UNIQUE, displayName TEXT, passwordHash TEXT, salt TEXT, pin TEXT, role TEXT, isActive INTEGER DEFAULT 1, mustChangePassword INTEGER DEFAULT 0, createdAt TEXT, lastLoginAt TEXT)',
    );
    await db.execute(
      'CREATE TABLE login_attempts (identifier TEXT PRIMARY KEY, failCount INTEGER DEFAULT 0, lockLevel INTEGER DEFAULT 0, lockedUntil TEXT, updatedAt TEXT)',
    );
    await db.execute(
      'CREATE TABLE audit_log (id INTEGER PRIMARY KEY AUTOINCREMENT, createdAt TEXT, username TEXT, action TEXT, entityType TEXT, entityId TEXT, details TEXT, beforeValue TEXT, afterValue TEXT, prevHash TEXT, rowHash TEXT, hashVersion INTEGER)',
    );
    final auth = AuthService(database: db);
    await auth.createFirstAdmin(
      username: 'admin',
      displayName: 'مدير',
      password: 'Admin12345',
      pin: '1234',
    );
    auth.logout();
    final recovery = AdminRecoveryService(
      authService: auth,
      licensingService: _FakeLicensingService(database: db),
      auditLogService: AuditLogService(database: db),
      storage: InMemoryAdminRecoveryStorage(),
      failureDelay: Duration.zero,
    );
    await expectLater(
      recovery.recoverWithVendorCode(
        username: 'admin',
        vendorCode: 'INVALID-CODE',
        newPassword: 'NewPass123',
      ),
      throwsA(
        isA<AdminRecoveryException>().having(
          (e) => e.message,
          'message',
          allOf(contains('كود الشركة'), isNot(contains('كود الاسترداد'))),
        ),
      ),
    );
  }, timeout: const Timeout(Duration(minutes: 2)));

  group('قاعدة حقيقية', () {
    late Directory tempDir;
    late Database db;

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('gym_fix_a_');
      DatabaseHelper.pathOverride =
          '${tempDir.path}${Platform.pathSeparator}gym_database.db';
      db = await DatabaseHelper.instance.database;
      await db.delete('members');
      await db.delete('attendance');
      await db.delete('payments');
      await db.delete('subscriptions');
    });

    tearDown(() async {
      await DatabaseHelper.instance.close();
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    // A-D14 + A-D15
    test('A-D14/D15 عدّ اللوحة = المتابعات، والجديد ليس غائبًا', () async {
      final today = DateTime.now();
      final t = DateTime(today.year, today.month, today.day);
      Future<int> addMember({
        required String name,
        required String type,
        required DateTime start,
        required DateTime end,
        required String status,
      }) => db.insert('members', {
        'name': name,
        'subscriptionType': type,
        'startDate': _day(start),
        'endDate': _day(end),
        'status': status,
      });
      // 3 زوار تذاكر يوم منتهية — ليست اشتراكات
      for (var i = 0; i < 3; i++) {
        await addMember(
          name: 'زائر $i',
          type: 'دخول يومي',
          start: t.subtract(const Duration(days: 1)),
          end: t.subtract(const Duration(days: 1)),
          status: 'منتهي',
        );
      }
      await addMember(
        name: 'ينتهي قريبًا',
        type: 'شهر',
        start: t.subtract(const Duration(days: 27)),
        end: t.add(const Duration(days: 3)),
        status: 'نشط',
      );
      await addMember(
        name: 'منتهي فعلي',
        type: 'شهر',
        start: t.subtract(const Duration(days: 40)),
        end: t.subtract(const Duration(days: 10)),
        status: 'منتهي',
      );
      final newId = await addMember(
        name: 'عضو أمس',
        type: 'شهر',
        start: t.subtract(const Duration(days: 1)),
        end: t.add(const Duration(days: 29)),
        status: 'نشط',
      );
      final oldId = await addMember(
        name: 'غائب قديم',
        type: 'شهر',
        start: t.subtract(const Duration(days: 30)),
        end: t.add(const Duration(days: 60)),
        status: 'نشط',
      );

      final stats = await DashboardLocalDataSourceImpl(
        database: db,
      ).getDashboardStats();
      final follow = FollowUpAutomationService(database: db);
      final expiring = await follow.getExpiringMembers(days: 7);
      final expired = await follow.getExpiredMembers(limit: 100);
      expect(
        stats.subscriptionsToFollowUp,
        expiring.length + expired.length,
        reason: 'كارت اللوحة والمتابعات لازم يعدّوا نفس التعريف',
      );
      expect(stats.subscriptionsToFollowUp, 2);

      final inactive = await follow.getInactiveMembers(absentDays: 7);
      expect(
        inactive.map((m) => m['id']),
        isNot(contains(newId)),
        reason: 'عضو اتعمل أمس لا يظهر غائبًا منذ 7 أيام',
      );
      final old = inactive.firstWhere((m) => m['id'] == oldId);
      expect(
        old['absentDays'],
        30,
        reason: 'الغياب يُحسب من تاريخ الإنشاء عند غياب الحضور',
      );
    });

    // A-D20
    test('A-D20 التجميد لا يكتب في الملاحظات الطبية ويُسجل في السجل', () async {
      final t = DateTime.now();
      final id = await db.insert('members', {
        'name': 'عضو تجميد',
        'subscriptionType': 'شهر',
        'startDate': _day(t.subtract(const Duration(days: 5))),
        'endDate': _day(t.add(const Duration(days: 25))),
        'status': 'نشط',
        'notes': 'إصابة ركبة — ملاحظة طبية',
      });
      await db.insert('subscriptions', {
        'memberId': id,
        'type': 'شهر',
        'startDate': _day(t.subtract(const Duration(days: 5))),
        'endDate': _day(t.add(const Duration(days: 25))),
        'price': 300.0,
        'status': 'نشط',
      });
      final repo = SubscriptionsLocalDataSourceImpl(database: db);
      await repo.freezeSubscription(id, 7, 'سفر');
      var row = (await db.query(
        'members',
        where: 'id = ?',
        whereArgs: [id],
      )).first;
      expect(row['notes'], 'إصابة ركبة — ملاحظة طبية');
      expect(row['status'], 'مجمد');
      await repo.unfreezeSubscription(id);
      row = (await db.query('members', where: 'id = ?', whereArgs: [id])).first;
      expect(row['notes'], 'إصابة ركبة — ملاحظة طبية');
      final audit = await db.query(
        'audit_log',
        where: 'action LIKE ?',
        whereArgs: ['%تجميد%'],
      );
      expect(
        audit.length,
        greaterThanOrEqualTo(2),
        reason: 'معلومة التجميد مكانها سجل التدقيق المنفصل',
      );
    });
  });

  // A-D17 + A-D18
  testWidgets(
    'A-D17/D18 إيصال انستاباي يظهر انستاباي، وطباعة بلا طابعة صادقة',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // قاعدة نظيفة لخدمة الطابعة حتى لا تتأثر بأقفال اختبارات سابقة.
      final printerDb = await tester.runAsync(() async {
        final dir = Directory.systemTemp.createTempSync('gym_printer_');
        final db = await openDatabase(
          '${dir.path}${Platform.pathSeparator}printer.db',
        );
        await db.execute(
          'CREATE TABLE app_settings (key TEXT PRIMARY KEY, value TEXT)',
        );
        return db;
      });
      await sl.unregister<ThermalPrinterService>();
      sl.registerSingleton<ThermalPrinterService>(
        ThermalPrinterService(database: printerDb!),
      );
      await openDialog(
        tester,
        const PaymentReceiptDialog(
          payment: Payment(
            description: 'اشتراك 3 شهور - عضو',
            amount: 900.50,
            date: '2026-12-31',
            type: 'إيراد',
            paymentMethod: 'انستاباي',
          ),
          memberName: 'عضو',
        ),
      );
      expect(find.textContaining('طريقة الدفع: انستاباي'), findsOneWidget);
      expect(find.textContaining('900.50'), findsOneWidget);
      await tester.tap(find.text('طباعة'));
      // كشف الطابعات عملية حقيقية خارج إطار الاختبار الوهمي.
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(seconds: 1)),
        );
        await tester.pump();
        if (find.textContaining('لا توجد طابعة متصلة').evaluate().isNotEmpty) {
          break;
        }
      }
      expect(find.textContaining('لا توجد طابعة متصلة'), findsOneWidget);
      expect(find.textContaining('تمت الطباعة'), findsNothing);
    },
  );
}
