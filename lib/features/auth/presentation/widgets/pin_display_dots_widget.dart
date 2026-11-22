import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/platform_utils.dart';

class PinDisplayDotsWidget extends StatelessWidget {
  final int pinLength;
  final int totalDigits;

  const PinDisplayDotsWidget({
    super.key,
    required this.pinLength,
    this.totalDigits = 4,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = PlatformUtils.isMobile;
    final dotSize   = isMobile ? 20.r : 18.0;
    final dotMargin = isMobile ? 12.w : 10.0;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(totalDigits, (index) {
        final isFilled = index < pinLength;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          margin: EdgeInsets.symmetric(horizontal: dotMargin),
          width: dotSize,
          height: dotSize,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isFilled ? AppTheme.accentColor : Colors.transparent,
            border: Border.all(
              color: isFilled
                  ? AppTheme.accentColor
                  : Colors.white.withValues(alpha: 0.3),
              width: 2,
            ),
            boxShadow: isFilled
                ? [
                    BoxShadow(
                      color: AppTheme.accentColor.withValues(alpha: 0.6),
                      blurRadius: 10,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
        );
      }),
    );
  }
}
