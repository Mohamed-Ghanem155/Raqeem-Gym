/// قاعدة واحدة لبوابة الصفحات الحساسة، يستخدمها تخطيط الديسكتوب والموبايل
/// حتى ما تختلفش القواعد بين الواجهتين (مثال: صفحة الورديات كانت مفتوحة للكل).
class NavigationAccessService {
  NavigationAccessService._();

  /// فهارس الشاشات التي تتطلب باقة PRO.
  static const Set<int> proFeatures = {4, 6, 7, 8, 10, 11, 15};

  /// صلاحية الدور المطلوبة لكل شاشة حساسة (null = لا صلاحية إضافية).
  static String? permissionForIndex(int index) {
    switch (index) {
      case 1:
      case 2:
      case 3:
        return 'members';
      case 4:
        return 'pt';
      case 5:
      case 15:
        return 'payments';
      case 6:
        return 'pos';
      case 7:
        return 'classes';
      case 8:
        return 'lockers';
      case 9:
      case 10:
        return 'reports';
      case 11:
        return 'crm';
      case 12:
        return 'branches';
      case 13:
        return 'settings';
      case 14:
        return 'erp';
      default:
        return null;
    }
  }

  static bool isLockedByPlan(int index, {required bool isPremium}) =>
      !isPremium && proFeatures.contains(index);
}
