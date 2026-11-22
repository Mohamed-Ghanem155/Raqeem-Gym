import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../core/utils/platform_utils.dart';

class LoginHeaderWidget extends StatelessWidget {
  final String gymName;
  final String slogan;

  const LoginHeaderWidget({
    super.key,
    required this.gymName,
    required this.slogan,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = PlatformUtils.isMobile;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Brand Logo
        SizedBox(
          width: isMobile ? 180.w : 220,
          height: isMobile ? 54.h : 60,
          child: Image.asset(
            'assets/images/logo_light.png',
            fit: BoxFit.contain,
          ),
        ),
        SizedBox(height: isMobile ? 10.h : 12),
        Text(
          gymName,
          style: TextStyle(
            fontSize: isMobile ? 18.sp : 19,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            letterSpacing: 0.5,
          ),
          textAlign: TextAlign.center,
        ),
        SizedBox(height: isMobile ? 3.h : 4),
        Text(
          slogan.isNotEmpty ? slogan : 'نظام الإدارة الرياضية الذكي',
          style: TextStyle(
            fontSize: isMobile ? 11.sp : 12,
            color: Colors.grey.shade400,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
