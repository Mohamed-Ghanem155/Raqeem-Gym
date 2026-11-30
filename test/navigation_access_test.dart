import 'package:flutter_test/flutter_test.dart';

import 'package:gym/core/services/navigation_access_service.dart';

/// التقرير لقى صفحة الورديات (index 15) مفتوحة من غير PRO ولا صلاحية.
/// هنا نتأكد إن القاعدة مطبّقة لكل الواجهات من مصدر واحد.
void main() {
  test('صفحة الورديات تتطلب PRO وصلاحية المدفوعات', () {
    expect(NavigationAccessService.isLockedByPlan(15, isPremium: false), isTrue);
    expect(NavigationAccessService.isLockedByPlan(15, isPremium: true), isFalse);
    expect(NavigationAccessService.permissionForIndex(15), 'payments');
  });

  test('قواعد الصفحات الحساسة الأخرى ما اتغيرتش', () {
    for (final index in [4, 6, 7, 8, 10, 11]) {
      expect(
        NavigationAccessService.isLockedByPlan(index, isPremium: false),
        isTrue,
        reason: 'index $index',
      );
      expect(
        NavigationAccessService.isLockedByPlan(index, isPremium: true),
        isFalse,
        reason: 'index $index',
      );
    }
    expect(NavigationAccessService.permissionForIndex(6), 'pos');
    expect(NavigationAccessService.permissionForIndex(14), 'erp');
    expect(NavigationAccessService.permissionForIndex(0), isNull);
  });
}
