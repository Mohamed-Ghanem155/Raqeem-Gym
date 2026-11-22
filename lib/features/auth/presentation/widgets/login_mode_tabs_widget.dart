import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/platform_utils.dart';

class LoginModeTabsWidget extends StatelessWidget {
  final bool usePinMode;
  final ValueChanged<bool> onModeChanged;

  const LoginModeTabsWidget({
    super.key,
    required this.usePinMode,
    required this.onModeChanged,
  });

  Widget _buildModeTab({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isMobile,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: EdgeInsets.symmetric(
          vertical: isMobile ? 11.h : 10,
        ),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.accentColor : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.grey.shade400,
              fontSize: isMobile ? 12.sp : 12,
              fontWeight:
                  isSelected ? FontWeight.bold : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = PlatformUtils.isMobile;

    return Container(
      padding: EdgeInsets.all(isMobile ? 4.r : 4),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildModeTab(
              label: 'رمز PIN السريع ⚡',
              isSelected: usePinMode,
              onTap: () => onModeChanged(true),
              isMobile: isMobile,
            ),
          ),
          Expanded(
            child: _buildModeTab(
              label: 'اسم المستخدم 🔐',
              isSelected: !usePinMode,
              onTap: () => onModeChanged(false),
              isMobile: isMobile,
            ),
          ),
        ],
      ),
    );
  }
}
