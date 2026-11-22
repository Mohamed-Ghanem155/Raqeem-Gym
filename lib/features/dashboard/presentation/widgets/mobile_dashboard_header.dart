import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/shift_service.dart';
import '../../../../injection_container.dart';
import '../../../shifts/domain/entities/shift.dart';
import '../../../shifts/presentation/widgets/open_shift_dialog.dart';
import '../../../shifts/presentation/widgets/close_shift_dialog.dart';

class MobileDashboardHeader extends StatelessWidget {
  const MobileDashboardHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final user = sl<AuthService>().currentUser;
    final displayName = user?.displayName ?? 'كابتن';
    final shiftService = sl<ShiftService>();

    final now = DateTime.now();
    final dateStr = DateFormat('EEEE، d MMMM', 'ar').format(now);

    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'مرحباً، $displayName 👋',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    dateStr,
                    style: TextStyle(
                      fontSize: 11.5.sp,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
              // Shift Action Pill
              ValueListenableBuilder<Shift?>(
                valueListenable: shiftService.activeShiftNotifier,
                builder: (context, shift, _) {
                  final isOpen = shift != null;
                  return InkWell(
                    onTap: () {
                      if (isOpen) {
                        showDialog(
                          context: context,
                          builder: (_) => CloseShiftDialog(activeShift: shift),
                        );
                      } else {
                        showDialog(
                          context: context,
                          builder: (_) => const OpenShiftDialog(),
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(12.r),
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                      decoration: BoxDecoration(
                        color: isOpen ? Colors.green.shade50 : Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(
                          color: isOpen ? Colors.green.shade300 : Colors.amber.shade300,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isOpen ? Icons.check_circle_rounded : Icons.lock_clock_rounded,
                            size: 14.r,
                            color: isOpen ? Colors.green.shade700 : Colors.amber.shade900,
                          ),
                          SizedBox(width: 5.w),
                          Text(
                            isOpen ? 'الوردية نشطة' : 'فتح وردية',
                            style: TextStyle(
                              fontSize: 11.sp,
                              fontWeight: FontWeight.bold,
                              color: isOpen ? Colors.green.shade900 : Colors.amber.shade900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
