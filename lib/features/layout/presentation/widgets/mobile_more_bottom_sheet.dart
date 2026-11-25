import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../core/theme/app_theme.dart';

class _MorePage {
  final int index;
  final String label;
  final IconData icon;
  final bool pro;

  const _MorePage(this.index, this.label, this.icon, this.pro);
}

/// شبكة كل الصفحات التي لا تظهر في الشريط السفلي — موبايل فقط.
class MobileMoreBottomSheet extends StatelessWidget {
  final ValueChanged<int> onItemSelected;
  final bool isPremium;

  const MobileMoreBottomSheet({
    super.key,
    required this.onItemSelected,
    this.isPremium = false,
  });

  static const List<_MorePage> _pages = [
    _MorePage(3, 'الاشتراكات', Icons.card_membership_rounded, false),
    _MorePage(4, 'التدريب الخاص', Icons.fitness_center_rounded, true),
    _MorePage(6, 'الكاشير / البوفيه', Icons.point_of_sale_rounded, true),
    _MorePage(7, 'الحصص الجماعية', Icons.sports_gymnastics_rounded, true),
    _MorePage(8, 'الخزائن', Icons.lock_outline_rounded, true),
    _MorePage(9, 'التقارير', Icons.bar_chart_rounded, false),
    _MorePage(10, 'ذكاء الأعمال', Icons.analytics_outlined, true),
    _MorePage(11, 'الواتساب والـ CRM', Icons.chat_bubble_outline_rounded, true),
    _MorePage(12, 'الفروع', Icons.account_tree_outlined, false),
    _MorePage(13, 'الإعدادات', Icons.settings_outlined, false),
    _MorePage(14, 'ERP', Icons.account_balance_outlined, false),
    _MorePage(15, 'الورديات', Icons.schedule_rounded, false),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26.r)),
      ),
      padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 24.h),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 42.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(4.r),
              ),
            ),
          ),
          SizedBox(height: 14.h),
          Row(
            children: [
              Container(
                width: 4.w,
                height: 20.h,
                decoration: BoxDecoration(
                  gradient: AppTheme.accentGradient,
                  borderRadius: BorderRadius.circular(4.r),
                ),
              ),
              SizedBox(width: 10.w),
              Text(
                'كل الصفحات',
                style: TextStyle(
                  fontSize: 17.sp,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryColor,
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10.w,
              mainAxisSpacing: 12.h,
              childAspectRatio: 0.92,
            ),
            itemCount: _pages.length,
            itemBuilder: (context, i) {
              final page = _pages[i];
              final locked = page.pro && !isPremium;
              return InkWell(
                onTap: () {
                  Navigator.of(context).pop();
                  onItemSelected(page.index);
                },
                borderRadius: BorderRadius.circular(16.r),
                child: Container(
                  padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 6.w),
                  decoration: BoxDecoration(
                    color: AppTheme.backgroundColor,
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(color: Colors.black.withValues(alpha: 0.04)),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        page.icon,
                        size: 23.r,
                        color: locked ? Colors.grey.shade500 : AppTheme.accentColor,
                      ),
                      SizedBox(height: 7.h),
                      Text(
                        page.label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5.sp,
                          fontWeight: FontWeight.w600,
                          color: locked ? Colors.grey.shade600 : AppTheme.textColor,
                        ),
                      ),
                      if (locked)
                        Padding(
                          padding: EdgeInsets.only(top: 4.h),
                          child: Text(
                            'PRO',
                            style: TextStyle(
                              fontSize: 9.sp,
                              fontWeight: FontWeight.bold,
                              color: Colors.amber.shade800,
                            ),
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
    );
  }
}
