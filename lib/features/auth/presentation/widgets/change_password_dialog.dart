import 'package:flutter/material.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';

/// حوار تغيير كلمة المرور (يُستخدم إجبارياً عند أول دخول للحسابات الافتراضية).
class ChangePasswordDialog extends StatefulWidget {
  final bool forceChange;
  const ChangePasswordDialog({super.key, this.forceChange = false});

  @override
  State<ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<ChangePasswordDialog> {
  final _authService = sl<AuthService>();
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _pinController = TextEditingController();

  bool _isLoading = false;
  bool _obscure = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    // الـ PIN مخزّن كـ hash — ما نعرضهوش. اترك الحقل فارغًا للإبقاء عليه.
    _pinController.clear();
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final user = _authService.currentUser;
    if (user == null || user.id == null) {
      setState(() => _error = 'انتهت الجلسة، يرجى تسجيل الدخول مرة أخرى');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final pin = _pinController.text.trim();
      if (pin.isNotEmpty) {
        if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
          throw Exception('رمز PIN يجب أن يكون 4 أرقام');
        }
        final available = await _authService.isPinAvailable(pin, excludeUserId: user.id);
        if (!available) {
          throw Exception('رمز PIN مستخدم بالفعل في حساب آخر');
        }
      }

      await _authService.changeOwnPassword(user.id!, _passwordController.text.trim(), newPin: pin);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop(true);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('✅ تم تغيير كلمة المرور بنجاح'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Row(
        children: [
          const Icon(Icons.lock_reset_rounded, color: Colors.teal, size: 26),
          const SizedBox(width: 8),
          Text(widget.forceChange ? 'تغيير كلمة المرور (إلزامي)' : 'تغيير كلمة المرور'),
        ],
      ),
      content: SizedBox(
        width: PlatformUtils.dialogWidth(context, 420),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.forceChange) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.amber.shade200),
                    ),
                    child: const Text(
                      'أنت تستخدم كلمة المرور الافتراضية. لأمان بيانات الجيم يجب تعيين كلمة مرور جديدة قبل المتابعة.',
                      style: TextStyle(fontSize: 12, color: Colors.deepOrange, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscure,
                  decoration: InputDecoration(
                    labelText: 'كلمة المرور الجديدة *',
                    prefixIcon: const Icon(Icons.lock_outline),
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().length < 8) {
                      return 'كلمة المرور يجب أن تكون 8 أحرف على الأقل';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirmController,
                  obscureText: _obscure,
                  decoration: const InputDecoration(
                    labelText: 'تأكيد كلمة المرور *',
                    prefixIcon: Icon(Icons.lock_reset_rounded),
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    if (v == null || v.trim() != _passwordController.text.trim()) {
                      return 'كلمتا المرور غير متطابقتين';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _pinController,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  decoration: const InputDecoration(
                    labelText: 'رمز PIN السريع (4 أرقام)',
                    prefixIcon: Icon(Icons.pin_outlined),
                    border: OutlineInputBorder(),
                    helperText: 'يجب أن يكون فريداً بين كل الحسابات',
                  ),
                  validator: (v) {
                    if (v != null && v.trim().isNotEmpty && !RegExp(r'^\d{4}$').hasMatch(v.trim())) {
                      return 'الـ PIN يجب أن يكون 4 أرقام';
                    }
                    return null;
                  },
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        if (!widget.forceChange)
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('إلغاء'),
          ),
        ElevatedButton.icon(
          onPressed: _isLoading ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.teal.shade700,
            foregroundColor: Colors.white,
          ),
          icon: _isLoading
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.check_circle_outline),
          label: const Text('حفظ كلمة المرور'),
        ),
      ],
    );
  }
}
