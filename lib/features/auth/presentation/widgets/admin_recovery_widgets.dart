import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/services/admin_recovery_service.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/licensing_service.dart';
import '../../../../injection_container.dart' as di;

const String adminRecoveryRoutePath = '/admin-recovery';

/// عرض كود الاسترداد مرة واحدة فقط.
///
/// الحوار غير قابل للإغلاق بالضغط خارجه أو زر الرجوع؛ لا يختفي إلا بعد
/// تأكيد المدير أنه حفظ الكود.
Future<void> showAdminRecoveryCodeDialog(
  BuildContext context,
  String code, {
  bool firstRun = false,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('احفظ كود الاسترداد'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  firstRun
                      ? 'تم إنشاء حساب المدير. هذا هو كود استرداد كلمة المرور، '
                          'وسيظهر مرة واحدة فقط ولن يظهر مرة أخرى.'
                      : 'هذا هو كود استرداد كلمة المرور الجديد، وسيظهر مرة '
                          'واحدة فقط. الكود السابق لم يعد صالحاً.',
                ),
                const SizedBox(height: 16),
                SelectableText(
                  code,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                  style: Theme.of(dialogContext).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'اكتبه على ورقة أو احفظه في مكان آمن خارج هذا الجهاز. '
                  'إذا نسيت كلمة المرور وضاع هذا الكود أيضاً، فلن تستطيع '
                  'الدخول إلا بكود إعادة تعيين من الشركة؛ وبدونهما تكون '
                  'إعادة ضبط المصنع مع فقد البيانات هي الحل الوحيد.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: code));
                if (dialogContext.mounted) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(content: Text('تم نسخ كود الاسترداد')),
                  );
                }
              },
              icon: const Icon(Icons.copy),
              label: const Text('نسخ الكود'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('لقد حفظت الكود'),
            ),
          ],
        ),
      );
    },
  );
}

Future<bool> showAdminRecoverySetupPrompt(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('كود استرداد كلمة المرور'),
      content: const Text(
        'لم يتم إعداد كود استرداد بعد. أنشئه الآن واحفظه خارج الجهاز حتى '
        'تستطيع استعادة حساب المدير إذا نسيت كلمة المرور.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('لاحقاً'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('إنشاء الكود الآن'),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// بوابة خفيفة حول التطبيق:
///
/// - تعرض رابط «نسيت كلمة المرور؟» على شاشة الدخول فقط.
/// - بعد إنشاء أول مدير تعرض كود الاسترداد مرة واحدة في حوار لا يُغلق
///   إلا بالتأكيد.
/// - في التثبيتات القديمة تطلب من المدير إنشاء الكود عند كل دخول حتى
///   يتم إعداده (قابل للتأجيل).
///
/// لا تغيّر هذه البوابة أي منطق دخول أو ترخيص قائم.
class AdminRecoveryGate extends StatefulWidget {
  final Widget child;
  final Listenable routeListenable;
  final String Function() currentPath;
  final String loginPath;
  final GlobalKey<NavigatorState> navigatorKey;
  final VoidCallback onForgotPassword;

  const AdminRecoveryGate({
    super.key,
    required this.child,
    required this.routeListenable,
    required this.currentPath,
    required this.loginPath,
    required this.navigatorKey,
    required this.onForgotPassword,
  });

  @override
  State<AdminRecoveryGate> createState() => _AdminRecoveryGateState();
}

class _AdminRecoveryGateState extends State<AdminRecoveryGate> {
  AuthService get _auth => di.sl<AuthService>();
  LicensingService get _licensing => di.sl<LicensingService>();
  AdminRecoveryService get _recovery => di.sl<AdminRecoveryService>();

  bool? _initialHasUsers;
  bool _checkingPrompt = false;
  bool _dialogOpen = false;
  int? _promptedAdminId;

  @override
  void initState() {
    super.initState();
    _auth.currentUserNotifier.addListener(_onAuthOrRouteChanged);
    _licensing.licenseNotifier.addListener(_onAuthOrRouteChanged);
    widget.routeListenable.addListener(_onAuthOrRouteChanged);
    _loadInitialState();
  }

  @override
  void dispose() {
    _auth.currentUserNotifier.removeListener(_onAuthOrRouteChanged);
    _licensing.licenseNotifier.removeListener(_onAuthOrRouteChanged);
    widget.routeListenable.removeListener(_onAuthOrRouteChanged);
    super.dispose();
  }

  Future<void> _loadInitialState() async {
    try {
      _initialHasUsers = await _auth.hasAnyUsers();
    } catch (_) {
      _initialHasUsers = true;
    }
    if (mounted) {
      setState(() {});
      _onAuthOrRouteChanged();
    }
  }

  void _onAuthOrRouteChanged() {
    if (!mounted) return;
    final user = _auth.currentUser;
    if (user == null) {
      _promptedAdminId = null;
    }
    if (WidgetsBinding.instance.schedulerPhase == SchedulerPhase.idle) {
      setState(() {});
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
    if (user != null && user.isAdmin) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _maybePromptForRecoveryCode();
      });
    }
  }

  Future<void> _maybePromptForRecoveryCode() async {
    final user = _auth.currentUser;
    if (user == null || !user.isAdmin) return;
    if (!_licensing.current.isUsable) return;
    if (_checkingPrompt || _dialogOpen) return;
    if (_promptedAdminId == user.id) return;
    if (_initialHasUsers == null) return;

    _promptedAdminId = user.id;
    _checkingPrompt = true;
    try {
      if (await _recovery.hasRecoveryCode()) return;
      if (!mounted || _auth.currentUser?.id != user.id) return;

      final firstRun =
          _initialHasUsers == false || _auth.firstAdminJustCreated;
      var shouldGenerate = firstRun;
      if (!firstRun) {
        _dialogOpen = true;
        try {
          final navigatorContext = widget.navigatorKey.currentContext;
          if (navigatorContext == null) return;
          shouldGenerate =
              await showAdminRecoverySetupPrompt(navigatorContext);
        } finally {
          _dialogOpen = false;
        }
      }
      if (!shouldGenerate || !mounted) return;
      if (_auth.currentUser?.id != user.id) return;

      final code = await _recovery.generateAndStoreCode(
        username: user.username,
        regenerated: false,
      );
      _initialHasUsers = true;
      _auth.firstAdminJustCreated = false;
      if (!mounted) return;
      _dialogOpen = true;
      try {
        final navigatorContext = widget.navigatorKey.currentContext;
        if (navigatorContext == null) return;
        await showAdminRecoveryCodeDialog(
          navigatorContext,
          code,
          firstRun: firstRun,
        );
      } finally {
        _dialogOpen = false;
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text(
              'تعذّر إعداد كود الاسترداد الآن. حاول من الإعدادات لاحقاً.',
            ),
          ),
        );
      }
      // اسمح بإعادة المحاولة في دخول لاحق، لا في حلقة داخل نفس الجلسة.
    } finally {
      _checkingPrompt = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final showForgotPassword = _auth.currentUser == null &&
        _licensing.current.isUsable &&
        _initialHasUsers == true &&
        widget.currentPath() == widget.loginPath;

    return Stack(
      children: [
        widget.child,
        if (showForgotPassword)
          PositionedDirectional(
            start: 16,
            bottom: 16,
            child: SafeArea(
              child: Material(
                color: Theme.of(context).colorScheme.surface,
                elevation: 2,
                borderRadius: BorderRadius.circular(24),
                child: TextButton.icon(
                  onPressed: widget.onForgotPassword,
                  icon: const Icon(Icons.lock_reset),
                  label: const Text('نسيت كلمة المرور؟'),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// قسم إدارة كود الاسترداد الذي يظهر أعلى شاشة الإعدادات للمدير فقط.
///
/// يُغلّف صفحة الإعدادات القائمة دون تعديل محتواها أو منطقها.
class AdminRecoverySettingsSection extends StatefulWidget {
  final Widget child;

  const AdminRecoverySettingsSection({super.key, required this.child});

  @override
  State<AdminRecoverySettingsSection> createState() =>
      _AdminRecoverySettingsSectionState();
}

class _AdminRecoverySettingsSectionState
    extends State<AdminRecoverySettingsSection> {
  bool _loading = true;
  bool _hasCode = false;
  DateTime? _setAt;
  bool _busy = false;

  AdminRecoveryService get _recovery => di.sl<AdminRecoveryService>();
  AuthService get _auth => di.sl<AuthService>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final hasCode = await _recovery.hasRecoveryCode();
      final setAt = await _recovery.recoveryCodeSetAt();
      if (!mounted) return;
      setState(() {
        _hasCode = hasCode;
        _setAt = setAt;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createOrRegenerate() async {
    final user = _auth.currentUser;
    if (user == null || !user.isAdmin || _busy) return;

    if (_hasCode) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('تجديد كود الاسترداد؟'),
          content: const Text(
            'سيتوقف الكود الحالي عن العمل فوراً، وسيظهر الكود الجديد مرة '
            'واحدة فقط.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('تجديد الكود'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _busy = true);
    try {
      final code = await _recovery.generateAndStoreCode(
        username: user.username,
        regenerated: _hasCode,
      );
      if (!mounted) return;
      await showAdminRecoveryCodeDialog(context, code);
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر إنشاء كود الاسترداد الآن')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_auth.isAdmin) return widget.child;

    final status = _loading
        ? 'جارٍ التحقق من كود الاسترداد…'
        : _hasCode
            ? (_setAt == null
                ? 'كود الاسترداد مُعدّ'
                : 'تم إعداد كود الاسترداد بتاريخ '
                    '${_setAt!.toLocal().toString().split(' ').first}')
            : 'لم يتم إعداد كود استرداد بعد';

    return Column(
      children: [
        Card(
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                const Icon(Icons.lock_reset),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'استرداد كلمة مرور المدير',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(status),
                    ],
                  ),
                ),
                FilledButton.tonal(
                  onPressed: _loading || _busy ? null : _createOrRegenerate,
                  child: Text(_hasCode ? 'تجديد الكود' : 'إنشاء الكود'),
                ),
              ],
            ),
          ),
        ),
        Expanded(child: widget.child),
      ],
    );
  }
}
