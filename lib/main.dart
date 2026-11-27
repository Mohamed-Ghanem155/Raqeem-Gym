import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/theme/app_theme.dart';
import 'core/routes/app_router.dart';
import 'dart:io';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:window_manager/window_manager.dart';
import 'injection_container.dart' as di;
import 'core/services/subscription_status_service.dart';
import 'core/services/backup_service.dart';
import 'core/services/thermal_printer_service.dart';
import 'core/services/auth_service.dart';
import 'core/services/external_scanner_service.dart';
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

  // External scanner/scale bridge: Windows COM / Android Bluetooth SPP.
  await di.sl<ExternalScannerService>().start();

  // كشف الطابعة الحرارية تلقائيًا — فشل صامت لو مفيش طابعة متصلة.
  try {
    await di.sl<ThermalPrinterService>().detectPrinter();
  } catch (_) {}

  // Auto-update expired subscriptions and start periodic background check
  await di.sl<SubscriptionStatusService>().updateExpiredSubscriptions();
  di.sl<SubscriptionStatusService>().startPeriodicStatusCheck();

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
    final backupPath = await di.sl<BackupService>().performAutoBackup();
    if (backupPath == null) {
      debugPrint(
        '[Main] Automatic backup was not created (check folder permissions).',
      );
    }
  }

  // Initialize default users if empty
  await di.sl<AuthService>().initializeDefaultUsersIfEmpty();
}

void main() async {
  await initializeApp();

  runApp(const GymApp());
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
        ),
      ),
    );
  }
}
