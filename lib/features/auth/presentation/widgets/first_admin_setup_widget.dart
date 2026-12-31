import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_theme.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';

/// تظهر مرة واحدة فقط عندما تكون قاعدة المستخدمين فارغة.
class FirstAdminSetupWidget extends StatefulWidget {
  final String? errorMessage;

  const FirstAdminSetupWidget({super.key, this.errorMessage});

  @override
  State<FirstAdminSetupWidget> createState() => _FirstAdminSetupWidgetState();
}

class _FirstAdminSetupWidgetState extends State<FirstAdminSetupWidget> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _displayName = TextEditingController();
  final _password = TextEditingController();
  final _pin = TextEditingController();
  bool _obscure = true;

  /// آخر رسالة خطأ من الخادم أخفاها المستخدم ببدء التصحيح — لا تعود للظهور.
  String? _dismissedError;

  @override
  void dispose() {
    _username.dispose();
    _displayName.dispose();
    _password.dispose();
    _pin.dispose();
    super.dispose();
  }

  void _onFieldChanged(String _) {
    // أول ما المستخدم يصلح أي حقل، الرسالة القديمة تتمسح فورًا.
    if (widget.errorMessage != null && _dismissedError != widget.errorMessage) {
      setState(() => _dismissedError = widget.errorMessage);
    }
  }

  InputDecoration _decoration(String label, IconData icon) => InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(color: Colors.white70),
    hintStyle: const TextStyle(color: Colors.white38),
    prefixIcon: Icon(icon, color: Colors.white70),
    filled: true,
    fillColor: Colors.white.withValues(alpha: 0.05),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Colors.tealAccent),
    ),
    errorStyle: const TextStyle(color: Colors.redAccent),
    counterStyle: const TextStyle(color: Colors.white60),
  );

  static const _inputStyle = TextStyle(color: Colors.white);

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    context.read<AuthBloc>().add(
      CreateFirstAdminSubmitted(
        username: _username.text,
        displayName: _displayName.text,
        password: _password.text,
        pin: _pin.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<AuthBloc>().state is AuthLoading;
    final serverError =
        widget.errorMessage != null && widget.errorMessage != _dismissedError
        ? widget.errorMessage
        : null;

    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.admin_panel_settings,
            color: Colors.tealAccent,
            size: 38,
          ),
          const SizedBox(height: 12),
          const Text(
            'إعداد المنظومة لأول مرة',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'أنشئ حساب المدير الآن — لا توجد كلمة مرور أو PIN جاهزة.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white60, fontSize: 12),
          ),
          if (serverError != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                serverError,
                style: const TextStyle(color: Colors.redAccent, fontSize: 12),
              ),
            ),
          ],
          const SizedBox(height: 16),
          TextFormField(
            controller: _username,
            style: _inputStyle,
            onChanged: _onFieldChanged,
            decoration: _decoration('اسم المستخدم', Icons.person_outline),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'اسم المستخدم مطلوب' : null,
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _displayName,
            style: _inputStyle,
            onChanged: _onFieldChanged,
            decoration: _decoration('اسم المدير', Icons.badge_outlined),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _password,
            style: _inputStyle,
            obscureText: _obscure,
            onChanged: _onFieldChanged,
            decoration:
                _decoration(
                  'كلمة المرور (8 أحرف على الأقل)',
                  Icons.lock_outline,
                ).copyWith(
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscure ? Icons.visibility : Icons.visibility_off,
                      color: Colors.white70,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
            validator: (v) => (v == null || v.trim().length < 8)
                ? 'كلمة المرور يجب ألا تقل عن 8 أحرف'
                : null,
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _pin,
            style: _inputStyle,
            keyboardType: TextInputType.number,
            maxLength: 4,
            onChanged: _onFieldChanged,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: _decoration('رمز PIN (4 أرقام)', Icons.dialpad),
            validator: (v) => !RegExp(r'^\d{4}$').hasMatch(v?.trim() ?? '')
                ? 'رمز PIN يجب أن يكون 4 أرقام'
                : null,
          ),
          const SizedBox(height: 6),
          ElevatedButton.icon(
            onPressed: isLoading ? null : _submit,
            icon: const Icon(Icons.check_circle_outline),
            label: Text(isLoading ? 'جارٍ الإنشاء...' : 'إنشاء حساب المدير'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ],
      ),
    );
  }
}
