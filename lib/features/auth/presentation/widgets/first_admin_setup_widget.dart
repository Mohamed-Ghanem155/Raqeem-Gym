import 'package:flutter/material.dart';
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
  final _username = TextEditingController();
  final _displayName = TextEditingController();
  final _password = TextEditingController();
  final _pin = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _username.dispose();
    _displayName.dispose();
    _password.dispose();
    _pin.dispose();
    super.dispose();
  }

  InputDecoration _decoration(String label, IconData icon) => InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: AppTheme.textLightColor),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<AuthBloc>().state is AuthLoading;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.admin_panel_settings, color: Colors.tealAccent, size: 38),
        const SizedBox(height: 12),
        const Text(
          'إعداد المنظومة لأول مرة',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        const Text(
          'أنشئ حساب المدير الآن — لا توجد كلمة مرور أو PIN جاهزة.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white60, fontSize: 12),
        ),
        if (widget.errorMessage != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              widget.errorMessage!,
              style: const TextStyle(color: Colors.redAccent, fontSize: 12),
            ),
          ),
        ],
        const SizedBox(height: 16),
        TextField(
          controller: _username,
          decoration: _decoration('اسم المستخدم', Icons.person_outline),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _displayName,
          decoration: _decoration('اسم المدير', Icons.badge_outlined),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _password,
          obscureText: _obscure,
          decoration: _decoration('كلمة المرور (8 أحرف على الأقل)', Icons.lock_outline).copyWith(
            suffixIcon: IconButton(
              icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _pin,
          keyboardType: TextInputType.number,
          maxLength: 4,
          decoration: _decoration('رمز PIN (4 أرقام)', Icons.dialpad),
        ),
        const SizedBox(height: 6),
        ElevatedButton.icon(
          onPressed: isLoading
              ? null
              : () => context.read<AuthBloc>().add(CreateFirstAdminSubmitted(
                    username: _username.text,
                    displayName: _displayName.text,
                    password: _password.text,
                    pin: _pin.text,
                  )),
          icon: const Icon(Icons.check_circle_outline),
          label: Text(isLoading ? 'جارٍ الإنشاء...' : 'إنشاء حساب المدير'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primaryColor,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ],
    );
  }
}
