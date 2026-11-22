import 'package:go_router/go_router.dart';
import '../../features/layout/presentation/pages/main_layout_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../services/auth_service.dart';
import '../../injection_container.dart' as di;
import 'app_routes.dart';

class AppRouter {
  static final GoRouter router = GoRouter(
    initialLocation: AppRoutes.login,
    refreshListenable: di.sl<AuthService>().currentUserNotifier,
    redirect: (context, state) {
      final authService = di.sl<AuthService>();
      final isLoggingIn = state.matchedLocation == AppRoutes.login;
      if (!authService.isAuthenticated && !isLoggingIn) {
        return AppRoutes.login;
      }
      if (authService.isAuthenticated && isLoggingIn) {
        return AppRoutes.mainLayout;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: AppRoutes.mainLayout,
        builder: (context, state) => const MainLayoutPage(),
      ),
    ],
  );
}
