import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// مخزن أسرار نظام التشغيل بإعدادات آمنة وقابلة للحفظ فعليًا على macOS.
///
/// توزيع Raqeem Gym الحالي على macOS موقّع ad-hoc بلا Developer ID/Team ID.
/// الإعداد الافتراضي في flutter_secure_storage يستخدم Data Protection
/// Keychain، وهو يتطلب entitlement باسم keychain-access-groups مرتبطًا
/// بـTeam ID؛ بلا ذلك تفشل الكتابة على macOS (الخطأ -34018) ولا يُحفظ شيء.
///
/// لذلك نستخدم Login Keychain صراحة:
/// - usesDataProtectionKeychain: false — يعمل مع التوقيع ad-hoc.
/// - accessibility: first_unlock_this_device — المفتاح لا يهاجر لجهاز آخر
///   ولا يُقرأ قبل أول فتح لقفل الجهاز بعد إعادة التشغيل.
/// - synchronizable: false — لا مزامنة iCloud للمفاتيح.
///
/// عند الحصول على Developer ID مستقبلًا يمكن العودة إلى Data Protection
/// Keychain مع keychain-access-groups، مع ترحيل المفاتيح القديمة أولًا.
FlutterSecureStorage createSecureStorage() {
  return const FlutterSecureStorage(
    mOptions: MacOsOptions(
      usesDataProtectionKeychain: false,
      accessibility: KeychainAccessibility.first_unlock_this_device,
      synchronizable: false,
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
      synchronizable: false,
    ),
  );
}
