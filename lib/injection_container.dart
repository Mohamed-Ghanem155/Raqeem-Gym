import 'package:get_it/get_it.dart';
import 'package:sqflite/sqflite.dart';
import 'core/database/database_helper.dart';
import 'core/services/branch_scope_service.dart';
import 'core/services/external_scanner_service.dart';
import 'core/services/device_allowlist_service.dart';
import 'core/services/permission_service.dart';
import 'core/services/secure_settings_service.dart';
import 'core/services/secure_crypto_service.dart';

// Members Imports
import 'features/members/data/datasources/members_local_data_source.dart';
import 'features/members/data/repositories/members_repository_impl.dart';
import 'features/members/domain/repositories/members_repository.dart';
import 'features/members/domain/usecases/get_members.dart';
import 'features/members/domain/usecases/add_member.dart';
import 'features/members/domain/usecases/delete_member.dart';
import 'features/members/domain/usecases/update_member.dart';
import 'features/members/domain/usecases/search_members.dart';
import 'features/members/presentation/bloc/members_bloc.dart';

// Dashboard Imports
import 'features/dashboard/data/datasources/dashboard_local_data_source.dart';
import 'features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'features/dashboard/domain/repositories/dashboard_repository.dart';
import 'features/dashboard/domain/usecases/get_dashboard_stats.dart';
import 'features/dashboard/presentation/bloc/dashboard_bloc.dart';

// Attendance Imports
import 'features/attendance/data/datasources/attendance_local_data_source.dart';
import 'features/attendance/data/repositories/attendance_repository_impl.dart';
import 'features/attendance/domain/repositories/attendance_repository.dart';
import 'features/attendance/domain/usecases/get_today_attendance.dart';
import 'features/attendance/domain/usecases/register_attendance.dart';
import 'features/attendance/domain/usecases/delete_attendance.dart';
import 'features/attendance/presentation/bloc/attendance_bloc.dart';

// Subscriptions Imports
import 'features/subscriptions/data/datasources/subscriptions_local_data_source.dart';
import 'features/subscriptions/data/repositories/subscriptions_repository_impl.dart';
import 'features/subscriptions/domain/repositories/subscriptions_repository.dart';
import 'features/subscriptions/domain/usecases/get_subscriptions.dart';
import 'features/subscriptions/domain/usecases/renew_subscription.dart';
import 'features/subscriptions/domain/usecases/freeze_subscription.dart';
import 'features/subscriptions/domain/usecases/unfreeze_subscription.dart';
import 'features/subscriptions/presentation/bloc/subscriptions_bloc.dart';

// Payments Imports
import 'features/payments/data/datasources/payments_local_data_source.dart';
import 'features/payments/data/repositories/payments_repository_impl.dart';
import 'features/payments/domain/repositories/payments_repository.dart';
import 'features/payments/domain/usecases/get_payments.dart';
import 'features/payments/domain/usecases/add_payment.dart';
import 'features/payments/domain/usecases/delete_payment.dart';
import 'features/payments/presentation/bloc/payments_bloc.dart';

// Reports Imports
import 'features/reports/data/datasources/reports_local_data_source.dart';
import 'features/reports/data/repositories/reports_repository_impl.dart';
import 'features/reports/domain/repositories/reports_repository.dart';
import 'features/reports/domain/usecases/get_reports_summary.dart';
import 'features/reports/presentation/bloc/reports_bloc.dart';

// PT Imports
import 'features/pt/data/datasources/pt_local_data_source.dart';
import 'features/pt/data/repositories/pt_repository_impl.dart';
import 'features/pt/domain/repositories/pt_repository.dart';
import 'features/pt/domain/usecases/get_trainers.dart';
import 'features/pt/domain/usecases/add_trainer.dart';
import 'features/pt/domain/usecases/delete_trainer.dart';
import 'features/pt/domain/usecases/get_pt_subscriptions.dart';
import 'features/pt/domain/usecases/add_pt_subscription.dart';
import 'features/pt/domain/usecases/deduct_pt_session.dart';
import 'features/pt/domain/usecases/get_pt_sessions.dart';
import 'features/pt/presentation/bloc/pt_bloc.dart';

// BI Imports
import 'features/bi/data/datasources/bi_local_data_source.dart';
import 'features/bi/data/repositories/bi_repository_impl.dart';
import 'features/bi/domain/repositories/bi_repository.dart';
import 'features/bi/domain/usecases/get_bi_dashboard_data.dart';
import 'features/bi/presentation/bloc/bi_bloc.dart';

// POS Imports
import 'features/pos/data/datasources/pos_local_data_source.dart';
import 'features/pos/data/repositories/pos_repository_impl.dart';
import 'features/pos/domain/repositories/pos_repository.dart';
import 'features/pos/presentation/bloc/pos_bloc.dart';

// Auth Clean Architecture Imports
import 'features/auth/data/datasources/auth_local_data_source.dart';
import 'features/auth/data/repositories/auth_repository_impl.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/domain/usecases/login_with_pin.dart';
import 'features/auth/domain/usecases/login_with_password.dart';
import 'features/auth/domain/usecases/logout.dart';
import 'features/auth/domain/usecases/check_default_password.dart';
import 'features/auth/domain/usecases/get_current_user.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';

import 'core/services/subscription_status_service.dart';
import 'core/services/follow_up_automation_service.dart';
import 'core/services/day_pass_service.dart';
import 'core/services/backup_service.dart';
import 'core/services/usb_backup_service.dart';
import 'core/services/audit_log_service.dart';
import 'core/services/clock_integrity_service.dart';
import 'core/services/whatsapp_cloud_api_service.dart';
import 'core/services/gym_profile_service.dart';
import 'core/services/gym_branches_service.dart';
import 'core/services/licensing_service.dart';
import 'core/services/admin_recovery_service.dart';
import 'core/services/auth_service.dart';
import 'core/services/body_measurements_service.dart';
import 'core/services/shift_service.dart';
import 'core/services/locker_service.dart';
import 'core/services/fitness_class_service.dart';
import 'core/services/crm_service.dart';
import 'core/services/gym_erp_service.dart';
import 'core/services/thermal_printer_service.dart';

final sl = GetIt.instance;

Future<void> init() async {
  // إعادة محاولة بدء التشغيل بعد فشل لاحق لا تسجّل الخدمات مرتين.
  if (sl.isRegistered<Database>()) return;
  final database = await DatabaseHelper.instance.database;
  sl.registerLazySingleton<Database>(() => database);
  sl.registerLazySingleton<DatabaseHelper>(() => DatabaseHelper.instance);

  // Register SubscriptionStatusService
  sl.registerLazySingleton<SubscriptionStatusService>(
    () => SubscriptionStatusService(database: sl()),
  );

  // Register FollowUpAutomationService
  sl.registerLazySingleton<FollowUpAutomationService>(
    () => FollowUpAutomationService(database: sl()),
  );

  // Register DayPassService
  sl.registerLazySingleton<DayPassService>(
    () => DayPassService(database: sl(), gymProfileService: sl()),
  );

  // Register BackupService
  sl.registerLazySingleton<SecureSettingsService>(() => SecureSettingsService());
  sl.registerLazySingleton<SecureCryptoService>(() => SecureCryptoService());
  sl.registerLazySingleton<BackupService>(() => BackupService(
        database: sl(),
        crypto: sl<SecureCryptoService>(),
      ));

  // Register UsbBackupService (نسخ احتياطي بنقرة واحدة على فلاشة USB)
  sl.registerLazySingleton<UsbBackupService>(() => UsbBackupService());

  // Register AuditLogService
  sl.registerLazySingleton<AuditLogService>(() => AuditLogService(database: sl()));

  // Register GymErpService
  sl.registerLazySingleton<GymErpService>(() => GymErpService(database: sl()));

  // Register ThermalPrinterService (طابعة Xprinter USB + Kick درج الكاشير)
  sl.registerLazySingleton<ThermalPrinterService>(
    () => ThermalPrinterService(database: sl()),
  );

  // Register WhatsApp Cloud API (Meta)
  sl.registerLazySingleton<WhatsAppCloudApiService>(() => WhatsAppCloudApiService());

  // ExternalScannerService — ماسح Serial/ Bluetooth موحّد لكل المنصات
  sl.registerLazySingleton<DeviceAllowlistService>(
    () => DeviceAllowlistService(),
  );
  sl.registerLazySingleton<ExternalScannerService>(
    () => ExternalScannerService(allowlist: sl<DeviceAllowlistService>()),
  );

  // Register ClockIntegrityService (مراقبة سلامة ساعة النظام)
  final clockIntegrity = ClockIntegrityService(database: sl());
  await clockIntegrity.init();
  sl.registerSingleton<ClockIntegrityService>(clockIntegrity);

  // Register GymProfileService
  sl.registerLazySingleton<GymProfileService>(
    () => GymProfileService(database: sl()),
  );

  // Register GymBranchesService
  sl.registerLazySingleton<GymBranchesService>(
    () => GymBranchesService(database: sl()),
  );

  // Register BranchScopeService (العزل حسب الفرع النشط)
  sl.registerLazySingleton<BranchScopeService>(
    () => BranchScopeService(database: sl()),
  );

  // Register PermissionService (إنفاذ الصلاحيات فعلياً)
  sl.registerLazySingleton<PermissionService>(
    () => PermissionService(database: sl()),
  );

  // Register LicensingService
  sl.registerLazySingleton<LicensingService>(
    () => LicensingService(database: sl()),
  );

  // Register AuthService
  final authService = AuthService(database: sl());
  authService.clockIntegrity = sl<ClockIntegrityService>();
  sl.registerSingleton<AuthService>(authService);

  // Register AdminRecoveryService (كود الاسترداد + كود إعادة تعيين المورّد)
  sl.registerLazySingleton<AdminRecoveryService>(
    () => AdminRecoveryService(
      authService: sl(),
      licensingService: sl(),
      auditLogService: sl(),
    ),
  );

  // Register BodyMeasurementsService (InBody)
  sl.registerLazySingleton<BodyMeasurementsService>(
    () => BodyMeasurementsService(database: sl()),
  );

  // Register ShiftService (Cash Register & Z-Report)
  final shiftService = ShiftService(sl());
  await shiftService.init();
  sl.registerSingleton<ShiftService>(shiftService);

  // Register LockerService (Lockers & Keys Management)
  sl.registerLazySingleton<LockerService>(
    () => LockerService(database: sl()),
  );

  // Register FitnessClassService (Group Classes & Scheduling)
  sl.registerLazySingleton<FitnessClassService>(
    () => FitnessClassService(database: sl()),
  );

  // Register CrmService (WhatsApp Automation & CRM)
  final crmService = CrmService(database: sl());
  await crmService.init();
  sl.registerSingleton<CrmService>(crmService);
  // تشغيل الإرسال التلقائي للتذكيرات (إن كان مفعّلاً من الإعدادات) كل 15 دقيقة
  crmService.startAutoSendTimer();

  // Data Sources (keep all existing)
  sl.registerLazySingleton<MembersLocalDataSource>(
    () => MembersLocalDataSourceImpl(database: sl()),
  );
  sl.registerLazySingleton<DashboardLocalDataSource>(
    () => DashboardLocalDataSourceImpl(database: sl()),
  );
  sl.registerLazySingleton<AttendanceLocalDataSource>(
    () => AttendanceLocalDataSourceImpl(database: sl()),
  );
  sl.registerLazySingleton<SubscriptionsLocalDataSource>(
    () => SubscriptionsLocalDataSourceImpl(database: sl()),
  );
  sl.registerLazySingleton<PaymentsLocalDataSource>(
    () => PaymentsLocalDataSourceImpl(database: sl()),
  );
  sl.registerLazySingleton<ReportsLocalDataSource>(
    () => ReportsLocalDataSourceImpl(database: sl()),
  );
  sl.registerLazySingleton<PtLocalDataSource>(
    () => PtLocalDataSourceImpl(database: sl()),
  );
  sl.registerLazySingleton<BiLocalDataSource>(
    () => BiLocalDataSourceImpl(database: sl()),
  );
  sl.registerLazySingleton<PosLocalDataSource>(
    () => PosLocalDataSourceImpl(database: sl()),
  );
  
  // Auth Data Source
  sl.registerLazySingleton<AuthLocalDataSource>(
    () => AuthLocalDataSourceImpl(authService: sl()),
  );
  
  // Repositories (keep all existing)
  sl.registerLazySingleton<MembersRepository>(
    () => MembersRepositoryImpl(localDataSource: sl()),
  );
  sl.registerLazySingleton<DashboardRepository>(
    () => DashboardRepositoryImpl(localDataSource: sl()),
  );
  sl.registerLazySingleton<AttendanceRepository>(
    () => AttendanceRepositoryImpl(localDataSource: sl()),
  );
  sl.registerLazySingleton<SubscriptionsRepository>(
    () => SubscriptionsRepositoryImpl(localDataSource: sl()),
  );
  sl.registerLazySingleton<PaymentsRepository>(
    () => PaymentsRepositoryImpl(localDataSource: sl()),
  );
  sl.registerLazySingleton<ReportsRepository>(
    () => ReportsRepositoryImpl(localDataSource: sl()),
  );
  sl.registerLazySingleton<PtRepository>(
    () => PtRepositoryImpl(localDataSource: sl()),
  );
  sl.registerLazySingleton<BiRepository>(
    () => BiRepositoryImpl(localDataSource: sl()),
  );
  sl.registerLazySingleton<PosRepository>(
    () => PosRepositoryImpl(localDataSource: sl()),
  );
  
  // Auth Repository
  sl.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(localDataSource: sl()),
  );
  
  // UseCases
  sl.registerLazySingleton(() => GetMembers(sl()));
  sl.registerLazySingleton(() => AddMember(sl()));
  sl.registerLazySingleton(() => DeleteMember(sl()));
  sl.registerLazySingleton(() => UpdateMember(sl()));  // NEW
  sl.registerLazySingleton(() => SearchMembers(sl())); // NEW
  sl.registerLazySingleton(() => GetDashboardStats(sl()));
  sl.registerLazySingleton(() => GetTodayAttendance(sl()));
  sl.registerLazySingleton(() => RegisterAttendance(sl()));
  sl.registerLazySingleton(() => DeleteAttendance(sl()));
  sl.registerLazySingleton(() => GetSubscriptions(sl()));
  sl.registerLazySingleton(() => RenewSubscription(sl()));
  sl.registerLazySingleton(() => FreezeSubscription(sl()));
  sl.registerLazySingleton(() => UnfreezeSubscription(sl()));
  sl.registerLazySingleton(() => GetPayments(sl()));
  sl.registerLazySingleton(() => AddPayment(sl()));
  sl.registerLazySingleton(() => DeletePayment(sl())); // NEW
  sl.registerLazySingleton(() => GetReportsSummary(sl()));
  sl.registerLazySingleton(() => GetTrainers(sl()));
  sl.registerLazySingleton(() => AddTrainer(sl()));
  sl.registerLazySingleton(() => DeleteTrainer(sl()));
  sl.registerLazySingleton(() => GetPtSubscriptions(sl()));
  sl.registerLazySingleton(() => AddPtSubscription(sl()));
  sl.registerLazySingleton(() => DeductPtSession(sl()));
  sl.registerLazySingleton(() => GetPtSessions(sl()));
  sl.registerLazySingleton(() => GetBiDashboardData(sl()));
  
  // Auth UseCases
  sl.registerLazySingleton(() => LoginWithPinUseCase(sl()));
  sl.registerLazySingleton(() => LoginWithPasswordUseCase(sl()));
  sl.registerLazySingleton(() => LogoutUseCase(sl()));
  sl.registerLazySingleton(() => CheckDefaultPasswordUseCase(sl()));
  sl.registerLazySingleton(() => GetCurrentUserUseCase(sl()));
  
  // Blocs
  // MembersBloc كـ singleton مشترك: كل سارقات فتح نافذة الإضافة
  // (زر الإضافة، F2) تستخدمه والصفحة تستمع له — فتظهر النتيجة دائماً.
  sl.registerLazySingleton(() => MembersBloc(
        getMembers: sl(),
        addMember: sl(),
        deleteMember: sl(),
        updateMember: sl(),     // NEW
        searchMembers: sl(),    // NEW
      ));
  sl.registerFactory(() => DashboardBloc(getDashboardStats: sl()));
  sl.registerFactory(() => AttendanceBloc(
        getTodayAttendance: sl(),
        registerAttendance: sl(),
        deleteAttendance: sl(),
      ));
  sl.registerFactory(() => SubscriptionsBloc(
        getSubscriptions: sl(),
        renewSubscription: sl(),
        freezeSubscription: sl(),
        unfreezeSubscription: sl(),
      ));
  sl.registerFactory(() => PaymentsBloc(
        getPayments: sl(),
        addPayment: sl(),
        deletePayment: sl(), // NEW
      ));

  sl.registerFactory(() => ReportsBloc(
        getReportsSummary: sl(),
      ));

  sl.registerFactory(() => PtBloc(
        getTrainers: sl(),
        addTrainer: sl(),
        deleteTrainer: sl(),
        getPtSubscriptions: sl(),
        addPtSubscription: sl(),
        deductPtSession: sl(),
      ));

  sl.registerFactory(() => BiBloc(
        getBiDashboardData: sl(),
      ));

  sl.registerFactory(() => PosBloc(
        posRepository: sl(),
      ));

  sl.registerFactory(() => AuthBloc(
        loginWithPinUseCase: sl(),
        loginWithPasswordUseCase: sl(),
        logoutUseCase: sl(),
        checkDefaultPasswordUseCase: sl(),
        authRepository: sl(),
      ));
}
