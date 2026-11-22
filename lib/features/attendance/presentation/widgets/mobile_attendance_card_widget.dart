import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/attendance_record.dart';

class MobileAttendanceCardWidget extends StatelessWidget {
  final AttendanceRecord record;
  final VoidCallback? onDelete;

  const MobileAttendanceCardWidget({
    super.key,
    required this.record,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDayPass = record.memberCode?.startsWith('PASS-') == true;
    final isExpired = !isDayPass && record.memberStatus == 'منتهي';

    Color statusBgColor;
    Color statusTextColor;
    String statusLabel;

    if (isDayPass) {
      statusBgColor = Colors.deepPurple.withValues(alpha: 0.12);
      statusTextColor = Colors.deepPurple.shade800;
      statusLabel = 'دخول يومي 🎟️';
    } else if (isExpired) {
      statusBgColor = Colors.red.withValues(alpha: 0.12);
      statusTextColor = Colors.red.shade800;
      statusLabel = 'منتهي ⚠️';
    } else {
      statusBgColor = Colors.green.withValues(alpha: 0.12);
      statusTextColor = Colors.green.shade800;
      statusLabel = 'نشط ✅';
    }

    final code = record.memberCode?.isNotEmpty == true
        ? record.memberCode!
        : '#${record.memberId}';

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.14)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Time badge
          Container(
            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 6.h),
            decoration: BoxDecoration(
              color: AppTheme.accentColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.access_time_rounded, size: 14.r, color: AppTheme.accentColor),
                SizedBox(height: 2.h),
                Text(
                  record.time,
                  style: TextStyle(
                    fontSize: 10.5.sp,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.accentColor,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 10.w),
          // Name + Code + Status
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.memberName,
                  style: TextStyle(
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: 3.h),
                Row(
                  children: [
                    Text(
                      code,
                      style: TextStyle(
                        fontSize: 11.sp,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 1.5.h),
                      decoration: BoxDecoration(
                        color: statusBgColor,
                        borderRadius: BorderRadius.circular(6.r),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: 9.5.sp,
                          color: statusTextColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (onDelete != null)
            IconButton(
              icon: Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 18.r),
              tooltip: 'حذف الحضور',
              visualDensity: VisualDensity.compact,
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}
