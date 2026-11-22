import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/platform_utils.dart';

class PasswordFormWidget extends StatefulWidget {
  final TextEditingController usernameController;
  final TextEditingController passwordController;
  final VoidCallback onSubmit;
  final bool isLoading;

  const PasswordFormWidget({
    super.key,
    required this.usernameController,
    required this.passwordController,
    required this.onSubmit,
    required this.isLoading,
  });

  @override
  State<PasswordFormWidget> createState() => _PasswordFormWidgetState();
}

class _PasswordFormWidgetState extends State<PasswordFormWidget> {
  bool _obscurePassword = true;

  @override
  Widget build(BuildContext context) {
    final isMobile = PlatformUtils.isMobile;

    final inputStyle = TextStyle(
      color: Colors.white,
      fontSize: isMobile ? 14.sp : 14,
    );
    final labelStyle = TextStyle(
      color: Colors.grey.shade400,
      fontSize: isMobile ? 13.sp : 13,
    );
    final gap = isMobile ? 14.h : 14.0;

    return Column(
      children: [
        TextField(
          controller: widget.usernameController,
          style: inputStyle,
          decoration: InputDecoration(
            labelText: 'اسم المستخدم',
            labelStyle: labelStyle,
            prefixIcon: const Icon(Icons.person_outline_rounded, color: Colors.grey),
            fillColor: const Color(0xFF0F172A),
            filled: true,
          ),
          textInputAction: TextInputAction.next,
        ),
        SizedBox(height: gap),
        TextField(
          controller: widget.passwordController,
          obscureText: _obscurePassword,
          style: inputStyle,
          decoration: InputDecoration(
            labelText: 'كلمة المرور',
            labelStyle: labelStyle,
            prefixIcon: const Icon(Icons.lock_outline_rounded, color: Colors.grey),
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: Colors.grey,
              ),
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
            ),
            fillColor: const Color(0xFF0F172A),
            filled: true,
          ),
          onSubmitted: (_) => widget.onSubmit(),
        ),
        SizedBox(height: isMobile ? 20.h : 20),
        SizedBox(
          width: double.infinity,
          height: isMobile ? 50.h : 48,
          child: ElevatedButton(
            onPressed: widget.isLoading ? null : widget.onSubmit,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(isMobile ? 14.r : 12),
              ),
            ),
            child: widget.isLoading
                ? SizedBox(
                    width: isMobile ? 22.r : 20,
                    height: isMobile ? 22.r : 20,
                    child: const CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : Text(
                    'تسجيل الدخول',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: isMobile ? 15.sp : 15,
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}
