import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:window_manager/window_manager.dart';

import '../../../../core/routes/app_routes.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/platform_utils.dart';
import '../../../../core/widgets/animated_entrance.dart';
import '../../../../injection_container.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';
import '../widgets/change_password_dialog.dart';
import '../widgets/first_admin_setup_widget.dart';
import '../widgets/login_background_glow_widget.dart';
import '../widgets/login_error_banner_widget.dart';
import '../widgets/login_header_widget.dart';
import '../widgets/login_mode_tabs_widget.dart';
import '../widgets/login_window_caption_bar.dart';
import '../widgets/password_form_widget.dart';
import '../widgets/pin_display_dots_widget.dart';
import '../widgets/pin_keypad_widget.dart';

/// زر «دخول» اليدوي يُفعَّل فقط مع PIN قديم أقصر من 6 أرقام (4 أو 5):
/// الـ PIN الجديد 6 أرقام ويُرسَل تلقائياً عند إدخال الرقم السادس، أما
/// القديم فلا يصل لشرط الإرسال التلقائي أبداً، وبدون هذا الزر لا توجد
/// أي وسيلة لإرساله.
bool isPinManualSubmitEnabled(int pinLength) =>
    pinLength >= 4 && pinLength < 6;

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<AuthBloc>()..add(const AuthCheckRequested()),
      child: const _LoginPageView(),
    );
  }
}

class _LoginPageView extends StatefulWidget {
  const _LoginPageView();

  @override
  State<_LoginPageView> createState() => _LoginPageViewState();
}

class _LoginPageViewState extends State<_LoginPageView> with WindowListener {
  bool _usePinMode = true;
  String _enteredPin = '';
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isMaximized = false;
  String? _localError;

  @override
  void initState() {
    super.initState();
    if (PlatformUtils.isDesktop) {
      windowManager.addListener(this);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!PlatformUtils.isDesktop) return;
      try {
        final max = await windowManager.isMaximized();
        if (mounted) setState(() => _isMaximized = max);
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    if (PlatformUtils.isDesktop) {
      windowManager.removeListener(this);
    }
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  void onWindowMaximize() {
    if (mounted) setState(() => _isMaximized = true);
  }

  @override
  void onWindowUnmaximize() {
    if (mounted) setState(() => _isMaximized = false);
  }

  @override
  void onWindowRestore() {
    if (mounted) setState(() => _isMaximized = false);
  }

  void _onPinDigit(String digit) {
    if (_enteredPin.length < 6) {
      setState(() {
        _enteredPin += digit;
        _localError = null;
      });
      if (_enteredPin.length == 6) {
        context.read<AuthBloc>().add(LoginWithPinSubmitted(_enteredPin));
      }
    }
  }

  void _onPinBackspace() {
    if (_enteredPin.isNotEmpty) {
      setState(() {
        _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
        _localError = null;
      });
    }
  }

  void _onPinClear() {
    setState(() {
      _enteredPin = '';
      _localError = null;
    });
  }

  /// إرسال يدوي للـ PIN القديم (4 أو 5 أرقام) عبر زر «دخول».
  void _onPinSubmit() {
    if (!isPinManualSubmitEnabled(_enteredPin.length)) return;
    setState(() => _localError = null);
    context.read<AuthBloc>().add(LoginWithPinSubmitted(_enteredPin));
  }

  void _onPasswordSubmit() {
    final user = _usernameController.text.trim();
    final pass = _passwordController.text.trim();
    if (user.isEmpty || pass.isEmpty) {
      setState(() => _localError = 'يرجى إدخال اسم المستخدم وكلمة المرور');
      return;
    }
    setState(() => _localError = null);
    context.read<AuthBloc>().add(
          LoginWithPasswordSubmitted(username: user, password: pass),
        );
  }

  Future<void> _handlePostLogin(bool mustChangePassword) async {
    if (mustChangePassword) {
      final changed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const ChangePasswordDialog(forceChange: true),
      );
      if (changed != true) return;
    }
    if (!mounted) return;
    context.go(AppRoutes.mainLayout);
  }

  @override
  Widget build(BuildContext context) {
    final gymProfile = sl<GymProfileService>().profile;
    final isMobile = PlatformUtils.isMobile;

    // ─── القيم الـ responsive ────────────────────────────────────────────────
    // على الموبايل → ScreenUtil (.w / .h / .sp / .r)
    // على الديسكتوب → قيم ثابتة (const) كما كانت بالضبط
    final hPadding = isMobile ? 16.w : 24.0;
    final vPadding = isMobile ? 12.h : 16.0;
    final cardPadding = isMobile ? 20.r : 20.0;
    final cardRadius = isMobile ? 24.r : 28.0;
    final gap14 = isMobile ? 12.h : 14.0;
    final gap12 = isMobile ? 10.h : 12.0;
    final gap16 = isMobile ? 12.h : 16.0;
    final gap20 = isMobile ? 16.h : 20.0;
    final gap24 = isMobile ? 18.h : 24.0;
    final gap10 = isMobile ? 8.h : 10.0;
    final shieldSize = isMobile ? 13.r : 14.0;
    final shieldGap = isMobile ? 5.w : 6.0;
    final footerFontSize = isMobile ? 10.sp : 11.0;

    // Ambient glow sizes — ثابتة على الديسكتوب، نسبية على الموبايل
    final glowTopSize = isMobile ? 300.r : 420.0;
    final glowBottomSize = isMobile ? 320.r : 460.0;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0F1D),
      body: Stack(
        children: [
          // ─── Background Gradient ────────────────────────────────────────
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [
                    Color(0xFF0A0F1D),
                    Color(0xFF0F172A),
                    Color(0xFF111C3A),
                  ],
                ),
              ),
            ),
          ),

          // ─── Ambient Glows ──────────────────────────────────────────────
          Positioned(
            top: isMobile ? -100 : -140,
            right: isMobile ? -60 : -100,
            child: LoginBackgroundGlowWidget(
              size: glowTopSize,
              color: AppTheme.accentColor.withValues(alpha: 0.20),
            ),
          ),
          Positioned(
            bottom: isMobile ? -120 : -180,
            left: isMobile ? -80 : -120,
            child: LoginBackgroundGlowWidget(
              size: glowBottomSize,
              color: AppTheme.secondaryColor.withValues(alpha: 0.10),
            ),
          ),

          // ─── Main Column ────────────────────────────────────────────────
          Column(
            children: [
              // Title Bar — سطح المكتب فقط
              if (PlatformUtils.isDesktop)
                LoginWindowCaptionBar(isMaximized: _isMaximized),

              // ─── Login Card ─────────────────────────────────────────────
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: hPadding,
                      vertical: vPadding,
                    ),
                    child: AnimatedEntrance(
                      delay: const Duration(milliseconds: 100),
                      duration: const Duration(milliseconds: 520),
                      offset: const Offset(0, 24),
                      beginScale: 0.96,
                      child: Container(
                        width: double.infinity,
                        constraints: BoxConstraints(
                          maxWidth: isMobile ? double.infinity : 440,
                        ),
                        padding: EdgeInsets.all(cardPadding),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E293B),
                          borderRadius: BorderRadius.circular(cardRadius),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.4),
                              blurRadius: 32,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: BlocConsumer<AuthBloc, AuthState>(
                          listener: (context, state) {
                            if (state is AuthAuthenticated) {
                              _handlePostLogin(state.mustChangePassword);
                            } else if (state is AuthUnauthenticated &&
                                state.errorMessage != null) {
                              setState(() => _enteredPin = '');
                            }
                          },
                          builder: (context, state) {
                            if (state is AuthSetupRequired) {
                              return FirstAdminSetupWidget(
                                errorMessage: state.errorMessage,
                              );
                            }
                            final isLoading = state is AuthLoading;
                            final activeError = _localError ??
                                (state is AuthUnauthenticated
                                    ? state.errorMessage
                                    : null);

                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Brand Header
                                LoginHeaderWidget(
                                  gymName: gymProfile.gymName,
                                  slogan: gymProfile.slogan,
                                ),

                                SizedBox(height: gap14),

                                // Mode Switcher
                                LoginModeTabsWidget(
                                  usePinMode: _usePinMode,
                                  onModeChanged: (pinMode) {
                                    setState(() {
                                      _usePinMode = pinMode;
                                      _localError = null;
                                      context
                                          .read<AuthBloc>()
                                          .add(const ClearAuthError());
                                    });
                                  },
                                ),

                                SizedBox(height: gap12),

                                // Error Banner
                                if (activeError != null) ...[
                                  LoginErrorBannerWidget(
                                      errorMessage: activeError),
                                  SizedBox(height: gap16),
                                ],

                                // PIN mode
                                if (_usePinMode) ...[
                                  PinDisplayDotsWidget(
                                    pinLength: _enteredPin.length,
                                    // الـ PIN الحالي 6 أرقام؛ الافتراضي في
                                    // الويدجت 4 خانات فقط، فكانت الخانات
                                    // تمتلئ عند الرقم الرابع ويبدو الإدخال
                                    // مكتملاً رغم أن الإرسال عند السادس.
                                    totalDigits: 6,
                                  ),
                                  SizedBox(height: gap20),
                                  PinKeypadWidget(
                                    isEnabled: !isLoading,
                                    onDigit: _onPinDigit,
                                    onClear: _onPinClear,
                                    onBackspace: _onPinBackspace,
                                  ),
                                  SizedBox(height: gap16),
                                  // زر إرسال يدوي للـ PIN القديم (4 أو 5
                                  // أرقام)؛ الـ PIN الجديد (6) يُرسَل
                                  // تلقائياً ولا يحتاج الزر.
                                  SizedBox(
                                    width: double.infinity,
                                    height: isMobile ? 50.h : 48,
                                    child: ElevatedButton(
                                      onPressed: !isLoading &&
                                              isPinManualSubmitEnabled(
                                                  _enteredPin.length)
                                          ? _onPinSubmit
                                          : null,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            AppTheme.accentColor,
                                        foregroundColor: Colors.white,
                                        disabledBackgroundColor: Colors.white
                                            .withValues(alpha: 0.08),
                                        disabledForegroundColor:
                                            Colors.white38,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                              isMobile ? 14.r : 12),
                                        ),
                                      ),
                                      child: Text(
                                        'دخول',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: isMobile ? 15.sp : 15,
                                        ),
                                      ),
                                    ),
                                  ),
                                ] else ...[
                                  // Password mode
                                  PasswordFormWidget(
                                    usernameController: _usernameController,
                                    passwordController: _passwordController,
                                    isLoading: isLoading,
                                    onSubmit: _onPasswordSubmit,
                                  ),
                                ],

                                SizedBox(height: gap24),
                                Divider(
                                    color: Colors.white.withValues(alpha: 0.08)),
                                SizedBox(height: gap10),

                                // Footer
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.shield_outlined,
                                      size: shieldSize,
                                      color: Colors.white38,
                                    ),
                                    SizedBox(width: shieldGap),
                                    Flexible(
                                      child: Text(
                                        'تسجيل دخول آمن — يتم توثيق كل عملية الدخول بالحساب',
                                        style: TextStyle(
                                          fontSize: footerFontSize,
                                          color: Colors.white38,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
