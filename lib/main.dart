import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/theme/app_theme.dart';
import 'core/routes/app_router.dart';
import 'core/routes/app_routes.dart';
import 'features/auth/presentation/widgets/admin_recovery_widgets.dart';
import 'dart:io';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:window_manager/window_manager.dart';
import 'injection_container.dart' as di;
import 'core/services/subscription_status_service.dart';
import 'core/services/backup_service.dart';
import 'core/services/thermal_printer_service.dart';
import 'core/services/external_scanner_service.dart';
import 'core/services/licensing_service.dart';
import 'core/services/audit_log_service.dart';
import 'core/services/auth_service.dart';
import 'core/services/device_allowlist_service.dart';
import 'core/utils/platform_utils.dart';

Future<void> initializeApp() async {
  WidgetsFlutterBinding.ensureInitialized();
  // تحميل بيانات تنسيق اللغة العربية (ar_AE) — مطلوبة لطباعة التواريخ والساعات بصيغة عربية
  await initializeDateFormatting('ar_AE', null);
  await initializeDateFormatting('ar', null);

  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    await windowManager.ensureInitialized();

    const windowOptions = WindowOptions(
      size: Size(1280, 800),
      minimumSize: Size(1000, 600),
      center: true,
      backgroundColor: Colors.transparent,
      skipTaskbar: false,
      titleBarStyle: TitleBarStyle.hidden,
      title: 'Raqeem Gym',
    );

    await windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();

      // ملء «مساحة العمل» الفعلية (الشاشة ناقص شريط المهام) بدلاً من مقاس ثابت،
      // حتى لا تختفي أطراف التطبيق على أي دقة شاشة أو شريط مهام بأي حجم.
      try {
        final display = await screenRetriever.getPrimaryDisplay();
        final visibleSize = display.visibleSize ?? display.size;
        final visiblePosition = display.visiblePosition ?? Offset.zero;
        await windowManager.setBounds(
          Rect.fromLTWH(
            visiblePosition.dx,
            visiblePosition.dy,
            visibleSize.width,
            visibleSize.height,
          ),
        );
      } catch (e) {
        debugPrint('[Main] Could not size window to work area: $e');
        await windowManager.maximize();
      }
    });
  }

  await di.init();

  // الترخيص يُفحص قبل رسم أي شاشة: الشاشة الأولى إما تفعيل أو دخول.
  try {
    await di.sl<LicensingService>().validateLicense();
  } catch (e) {
    debugPrint('[Main] License validation failed: $e');
  }

  // فحص سلسلة سجل التدقيق — أي عبث يُسجَّل ويظهر في شاشة التدقيق.
  try {
    final audit = di.sl<AuditLogService>();
    final intact = await audit.verifyChain();
    if (!intact) {
      debugPrint('[Main] AUDIT CHAIN BROKEN — sensitive log may be tampered.');
      await audit.log(
        action: 'كسر سلسلة سجل التدقيق',
        entityType: 'audit_log',
        details: 'فشل التحقق من سلسلة الهاش عند بدء التشغيل',
      );
    }
  } catch (e) {
    debugPrint('[Main] Audit chain verification failed: $e');
  }

  // الأجهزة الخارجية: التثبيتات الجديدة تبدأ بقائمة سماح مغلقة، والقديمة
  // تحتفظ بالسلوك المرن حتى يضبط المدير قائمته من شاشة التشخيص.
  try {
    final hasUsers = await di.sl<AuthService>().hasAnyUsers();
    await di
        .sl<DeviceAllowlistService>()
        .configureDefaults(existingInstallation: hasUsers);
  } catch (e) {
    debugPrint('[Main] Device allowlist defaults failed: $e');
  }

  // External scanner/scale bridge: Windows COM / Android Bluetooth SPP.
  // غير حرج لبدء التشغيل: فشله أو بطؤه لا يمنع فتح البرنامج.
  try {
    await di
        .sl<ExternalScannerService>()
        .start()
        .timeout(const Duration(seconds: 5));
  } catch (e) {
    debugPrint('[Main] External scanner start failed: $e');
  }

  // كشف الطابعة الحرارية تلقائيًا — فشل صامت لو مفيش طابعة متصلة.
  try {
    await di.sl<ThermalPrinterService>().detectPrinter();
    await di.sl<ThermalPrinterService>().retryPendingJobs();
  } catch (_) {}

  // Auto-update expired subscriptions and start periodic background check
  try {
    await di
        .sl<SubscriptionStatusService>()
        .updateExpiredSubscriptions()
        .timeout(const Duration(seconds: 10));
    di.sl<SubscriptionStatusService>().startPeriodicStatusCheck();
  } catch (e) {
    debugPrint('[Main] Subscription status update failed: $e');
  }

  // Auto-backup database on launch with 14-day retention rotation.
  // الموبايل: نؤجّلها بعد أول frame عشان الواجهة تظهر بسرعة.
  // الديسكتوب: نفس السلوك القديم بالضبط.
  if (PlatformUtils.isMobile) {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final backupPath = await di.sl<BackupService>().performAutoBackup();
      if (backupPath == null) {
        debugPrint(
          '[Main] Automatic backup was not created (check folder permissions).',
        );
      }
    });
  } else {
    try {
      final backupPath = await di
          .sl<BackupService>()
          .performAutoBackup()
          .timeout(const Duration(seconds: 20));
      if (backupPath == null) {
        debugPrint(
          '[Main] Automatic backup was not created (check folder permissions).',
        );
      }
    } catch (e) {
      debugPrint('[Main] Automatic backup failed: $e');
    }
  }
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // نرسم شاشة فورًا قبل أي تهيئة: لا شاشة سوداء صامتة أبدًا. أي فشل في
  // التهيئة (قاعدة بيانات/مفتاح تشفير/ترخيص) يظهر برسالة عربية واضحة
  // مع إعادة محاولة أو خروج، بدل نافذة سوداء لا تقفل.
  runApp(const BootstrapApp());
}

/// بوابة بدء التشغيل: تحميل → التطبيق، أو خطأ مفهوم قابل لإعادة المحاولة.
class BootstrapApp extends StatefulWidget {
  const BootstrapApp({super.key});

  @override
  State<BootstrapApp> createState() => _BootstrapAppState();
}

class _BootstrapAppState extends State<BootstrapApp> {
  bool _ready = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() {
      _ready = false;
      _error = null;
    });
    try {
      await initializeApp();
      if (!mounted) return;
      setState(() => _ready = true);
    } catch (e, stack) {
      debugPrint('[Bootstrap] Startup failed: $e\n$stack');
      if (!mounted) return;
      setState(() => _error = _friendlyStartupError(e));
    }
  }

  String _friendlyStartupError(Object error) {
    final text = error.toString();
    // رسائلنا العربية الجاهزة (مفتاح التشفير مثلًا) تظهر كما هي.
    if (RegExp(r'[\u0600-\u06FF]').hasMatch(text)) return text;
    return 'تعذّر بدء البرنامج. لم يتم حذف أي بيانات. '
        'أعد المحاولة، وإن تكرر الخطأ أعد تشغيل الجهاز وتواصل مع الدعم.';
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) return const GymApp();
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: _error == null
                  ? const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 20),
                        Text(
                          'جاري تجهيز Raqeem Gym…',
                          style: TextStyle(fontSize: 18),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 56,
                          color: Colors.red,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 17),
                        ),
                        const SizedBox(height: 24),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FilledButton(
                              onPressed: _start,
                              child: const Text('إعادة المحاولة'),
                            ),
                            const SizedBox(width: 12),
                            OutlinedButton(
                              onPressed: () => exit(0),
                              child: const Text('خروج'),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// مفتاح RepaintBoundary حوالين التطبيق كله — يُستخدم لالتقاط كل ما يرسمه
/// Flutter (الشريط الجانبي، شريط العنوان، الشاشات) في صورة واحدة.
final GlobalKey appRepaintKey = GlobalKey();

class GymApp extends StatelessWidget {
  const GymApp({super.key});

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      key: appRepaintKey,
      // ScreenUtilInit يغلّف التطبيق كله:
      // — designSize: 390×844 (iPhone 14 مرجع الموبايل)
      // — على الديسكتوب: minTextAdapt=false → الخطوط لا تتمدد مع الشاشة الكبيرة
      // — splitScreenMode: true → يعيد الحساب لو اتغير حجم النافذة
      child: ScreenUtilInit(
        designSize: const Size(390, 844),
        minTextAdapt: false,
        splitScreenMode: true,
        ensureScreenSize: !PlatformUtils.isDesktop,
        child: MaterialApp.router(
          title: 'Raqeem Gym — نظام إدارة الصالة الرياضية',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('ar', 'AE'),
          ],
          locale: const Locale('ar', 'AE'),
          routerConfig: AppRouter.router,
          builder: (context, child) => AdminRecoveryGate(
            routeListenable: AppRouter.router.routeInformationProvider,
            currentPath: () =>
                AppRouter.router.routeInformationProvider.value.uri.path,
            loginPath: AppRoutes.login,
            navigatorKey: AppRouter.router.routerDelegate.navigatorKey,
            onForgotPassword: () =>
                AppRouter.router.go(adminRecoveryRoutePath),
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}
