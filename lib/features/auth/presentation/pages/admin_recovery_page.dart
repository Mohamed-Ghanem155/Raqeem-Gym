import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routes/app_routes.dart';
import '../../../../core/services/admin_recovery_service.dart';
import '../../../../injection_container.dart' as di;
import '../widgets/admin_recovery_widgets.dart';

enum _RecoveryPath { recoveryCode, vendorCode }

/// شاشة استرداد حساب المدير دون تسجيل دخول.
///
/// تعرض الطريقتين ومعرّف الجهاز (لازم لكود الشركة). النجاح لا يسجّل
/// الدخول تلقائياً؛ يعرض كود استرداد جديداً مرة واحدة ثم يعود للدخول.
class AdminRecoveryPage extends StatefulWidget {
  static const String routePath = adminRecoveryRoutePath;

  const AdminRecoveryPage({super.key});

  @override
  State<AdminRecoveryPage> createState() => _AdminRecoveryPageState();
}

class _AdminRecoveryPageState extends State<AdminRecoveryPage> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  _RecoveryPath _path = _RecoveryPath.recoveryCode;
  bool _busy = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String? _error;
  String? _machineId;
  bool _machineIdLoadFailed = false;

  AdminRecoveryService get _recovery => di.sl<AdminRecoveryService>();

  @override
  void initState() {
    super.initState();
    _loadMachineId();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _loadMachineId() async {
    try {
      final machineId = await _recovery.machineId();
      if (mounted) setState(() => _machineId = machineId);
    } catch (_) {
      if (mounted) {
        setState(() {
          _machineId = null;
          _machineIdLoadFailed = true;
        });
      }
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final newCode = _path == _RecoveryPath.recoveryCode
          ? await _recovery.recoverWithRecoveryCode(
              username: _usernameController.text,
              recoveryCode: _codeController.text,
              newPassword: _passwordController.text,
            )
          : await _recovery.recoverWithVendorCode(
              username: _usernameController.text,
              vendorCode: _codeController.text,
              newPassword: _passwordController.text,
            );

      if (!mounted) return;
      await showAdminRecoveryCodeDialog(context, newCode);
      if (mounted) context.go(AppRoutes.login);
    } on AdminRecoveryException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = _path == _RecoveryPath.vendorCode
              ? AdminRecoveryService.vendorFailureMessage
              : AdminRecoveryService.genericFailureMessage;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVendor = _path == _RecoveryPath.vendorCode;

    return Scaffold(
      appBar: AppBar(
        title: const Text('استرداد كلمة مرور المدير'),
        leading: IconButton(
          tooltip: 'العودة لتسجيل الدخول',
          onPressed: _busy ? null : () => context.go(AppRoutes.login),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'اختر طريقة الاسترداد، ثم أدخل اسم مستخدم المدير '
                      'وكلمة مرور جديدة.',
                    ),
                    const SizedBox(height: 16),
                    SegmentedButton<_RecoveryPath>(
                      segments: const [
                        ButtonSegment(
                          value: _RecoveryPath.recoveryCode,
                          icon: Icon(Icons.key),
                          label: Text('كود الاسترداد'),
                        ),
                        ButtonSegment(
                          value: _RecoveryPath.vendorCode,
                          icon: Icon(Icons.support_agent),
                          label: Text('كود الشركة'),
                        ),
                      ],
                      selected: {_path},
                      onSelectionChanged: _busy
                          ? null
                          : (selection) {
                              setState(() {
                                _path = selection.first;
                                _codeController.clear();
                                _error = null;
                              });
                            },
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            const Icon(Icons.computer),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'معرّف هذا الجهاز',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  SelectableText(
                                    _machineId ??
                                        (_machineIdLoadFailed
                                            ? 'تعذّر تحميل معرّف الجهاز'
                                            : 'جارٍ التحميل…'),
                                    textDirection: TextDirection.ltr,
                                  ),
                                  const Text(
                                    'إذا ضاع كود الاسترداد أيضاً، اتصل بالشركة '
                                    'واقرأ لها هذا المعرّف لتحصل على كود '
                                    'إعادة تعيين خاص بهذا الجهاز.',
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'نسخ معرّف الجهاز',
                              onPressed: _machineId == null
                                  ? null
                                  : () async {
                                      await Clipboard.setData(
                                        ClipboardData(text: _machineId!),
                                      );
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'تم نسخ معرّف الجهاز',
                                            ),
                                          ),
                                        );
                                      }
                                    },
                              icon: const Icon(Icons.copy),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _usernameController,
                      enabled: !_busy,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'اسم مستخدم المدير',
                        prefixIcon: Icon(Icons.person),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'اسم المستخدم مطلوب';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _codeController,
                      enabled: !_busy,
                      minLines: isVendor ? 3 : 1,
                      maxLines: isVendor ? 5 : 1,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.left,
                      decoration: InputDecoration(
                        labelText: isVendor
                            ? 'كود إعادة التعيين من الشركة'
                            : 'كود الاسترداد',
                        hintText: isVendor ? null : 'XXXX-XXXX-XXXX-XXXX',
                        prefixIcon: const Icon(Icons.key),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return isVendor
                              ? 'كود الشركة مطلوب'
                              : 'كود الاسترداد مطلوب';
                        }
                        if (!isVendor &&
                            !AdminRecoveryService.isWellFormedRecoveryCode(
                              value,
                            )) {
                          return 'صيغة كود الاسترداد غير صحيحة';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _passwordController,
                      enabled: !_busy,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'كلمة المرور الجديدة',
                        helperText: '8 أحرف على الأقل',
                        prefixIcon: const Icon(Icons.lock),
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword ? 'إظهار' : 'إخفاء',
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility
                                : Icons.visibility_off,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().length < 8) {
                          return 'كلمة المرور يجب ألا تقل عن 8 أحرف';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _confirmController,
                      enabled: !_busy,
                      obscureText: _obscureConfirm,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: 'تأكيد كلمة المرور الجديدة',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip: _obscureConfirm ? 'إظهار' : 'إخفاء',
                          onPressed: () => setState(
                            () => _obscureConfirm = !_obscureConfirm,
                          ),
                          icon: Icon(
                            _obscureConfirm
                                ? Icons.visibility
                                : Icons.visibility_off,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value != _passwordController.text) {
                          return 'كلمتا المرور غير متطابقتين';
                        }
                        return null;
                      },
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Material(
                        color: Theme.of(context).colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            _error!,
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: _busy ? null : _submit,
                      icon: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.lock_reset),
                      label: const Text('تعيين كلمة المرور الجديدة'),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'كود الترخيص وحده لا يكفي لإعادة تعيين كلمة المرور. '
                      'إذا ضاعت كلمة المرور وكود الاسترداد ولم تحصل على كود '
                      'من الشركة، فإعادة ضبط المصنع مع فقد البيانات هي '
                      'الحل الوحيد.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
