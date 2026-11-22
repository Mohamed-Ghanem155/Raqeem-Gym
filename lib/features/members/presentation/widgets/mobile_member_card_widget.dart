import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/external_launcher.dart';
import '../../domain/entities/member.dart';

class MobileMemberCardWidget extends StatelessWidget {
  final Member member;
  final VoidCallback onViewProfile;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;

  const MobileMemberCardWidget({
    super.key,
    required this.member,
    required this.onViewProfile,
    required this.onEdit,
    this.onDelete,
  });

  Color _getStatusColor(String status) {
    switch (status.trim()) {
      case 'نشط':
        return Colors.green;
      case 'مجمد':
        return Colors.orange;
      case 'منتهي':
      default:
        return Colors.red;
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _getStatusColor(member.status);
    final code = member.code?.isNotEmpty == true
        ? member.code!
        : (member.id != null ? '#${member.id}' : '—');
    final hasPhone = member.phone != null && member.phone!.trim().isNotEmpty;
    final phone = member.phone?.trim() ?? '';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.15)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16.r),
        child: InkWell(
          onTap: onViewProfile,
          borderRadius: BorderRadius.circular(16.r),
          child: Padding(
            padding: EdgeInsets.all(12.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top row: Avatar + Name + Status Pill
                Row(
                  children: [
                    Stack(
                      children: [
                        CircleAvatar(
                          radius: 20.r,
                          backgroundColor: AppTheme.accentColor.withValues(alpha: 0.12),
                          child: Text(
                            member.name.isNotEmpty ? member.name[0] : 'U',
                            style: TextStyle(
                              color: AppTheme.accentColor,
                              fontSize: 15.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            width: 10.r,
                            height: 10.r,
                            decoration: BoxDecoration(
                              color: statusColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  member.name,
                                  style: TextStyle(
                                    fontSize: 14.5.sp,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryColor,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                decoration: BoxDecoration(
                                  color: AppTheme.backgroundColor,
                                  borderRadius: BorderRadius.circular(6.r),
                                ),
                                child: Text(
                                  code,
                                  style: TextStyle(
                                    fontSize: 10.5.sp,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 2.h),
                          Row(
                            children: [
                              Text(
                                member.subscriptionType,
                                style: TextStyle(
                                  fontSize: 11.5.sp,
                                  color: AppTheme.accentColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              SizedBox(width: 8.w),
                              Text(
                                'ينتهي: ${member.endDate}',
                                style: TextStyle(
                                  fontSize: 10.5.sp,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                SizedBox(height: 10.h),
                Divider(height: 1, color: Colors.grey.withValues(alpha: 0.12)),
                SizedBox(height: 8.h),

                // Bottom row: Phone / Call / WhatsApp + Profile / Edit / Delete
                Row(
                  children: [
                    if (hasPhone) ...[
                      InkWell(
                        onTap: () => ExternalLauncher.openUrl('tel:$phone'),
                        borderRadius: BorderRadius.circular(8.r),
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: Colors.blue.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.phone_rounded, color: Colors.blue, size: 14.r),
                              SizedBox(width: 4.w),
                              Text(
                                phone,
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  color: Colors.blue.shade900,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(width: 6.w),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: BoxConstraints.tight(Size(28.r, 28.r)),
                        icon: Icon(Icons.chat_bubble_outline_rounded,
                            color: Colors.green.shade700, size: 16.r),
                        tooltip: 'واتساب',
                        onPressed: () {
                          final cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
                          final waNumber = cleanPhone.startsWith('0')
                              ? '2$cleanPhone'
                              : cleanPhone;
                          ExternalLauncher.openUrl('https://wa.me/$waNumber');
                        },
                      ),
                    ] else
                      Text(
                        'لا يوجد هاتف',
                        style: TextStyle(fontSize: 11.sp, color: Colors.grey.shade500),
                      ),
                    const Spacer(),
                    // Actions
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: BoxConstraints.tight(Size(28.r, 28.r)),
                      icon: Icon(Icons.visibility_rounded, color: AppTheme.accentColor, size: 18.r),
                      tooltip: 'الملف الشخصي',
                      onPressed: onViewProfile,
                    ),
                    SizedBox(width: 4.w),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: BoxConstraints.tight(Size(28.r, 28.r)),
                      icon: Icon(Icons.edit_rounded, color: Colors.amber.shade800, size: 18.r),
                      tooltip: 'تعديل',
                      onPressed: onEdit,
                    ),
                    if (onDelete != null) ...[
                      SizedBox(width: 4.w),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: BoxConstraints.tight(Size(28.r, 28.r)),
                        icon: Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 18.r),
                        tooltip: 'حذف',
                        onPressed: onDelete,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
