import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/pages/admin_recovery_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/layout/presentation/pages/main_layout_page.dart';
import '../../features/licensing/presentation/pages/license_gate_page.dart';
import '../services/auth_service.dart';
import '../services/licensing_service.dart';
import '../../injection_container.dart' as di;
import 'app_routes.dart';

class AppRouter {
  static final GoRouter router = GoRouter(
    initialLocation: AppRoutes.login,
    refreshListenable: Listenable.merge([
      di.sl<AuthService>().currentUserNotifier,
      di.sl<LicensingService>().licenseNotifier,
    ]),
    redirect: (context, state) {
      final authService = di.sl<AuthService>();
      final licensing = di.sl<LicensingService>();
      final location = state.matchedLocation;
      final isLicenseScreen = location == AppRoutes.license;
      final isLoggingIn = location == AppRoutes.login;
      final isRecovering = location == AdminRecoveryPage.routePath;

      // 1) لا عمل بدون ترخيص ساري / تجربة / مهلة انتقالية.
      if (!licensing.current.isUsable) {
        return isLicenseScreen ? null : AppRoutes.license;
      }

      // 2) الترخيص صار ساريًا → اخرج من شاشة التفعيل.
      if (isLicenseScreen) {
        return authService.isAuthenticated
            ? AppRoutes.mainLayout
            : AppRoutes.login;
      }

      // 3) قواعد الدخول المعتادة. الاسترداد متاح دون جلسة فقط، وبعد
      // اجتياز بوابة الترخيص أعلاه؛ لا يتجاوز الترخيص أبداً.
      if (!authService.isAuthenticated && !isLoggingIn && !isRecovering) {
        return AppRoutes.login;
      }
      if (authService.isAuthenticated && (isLoggingIn || isRecovering)) {
        return AppRoutes.mainLayout;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.license,
        builder: (context, state) => const LicenseGatePage(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: AdminRecoveryPage.routePath,
        builder: (context, state) => const AdminRecoveryPage(),
      ),
      GoRoute(
        path: AppRoutes.mainLayout,
        builder: (context, state) => const MainLayoutPage(),
      ),
    ],
  );
}
