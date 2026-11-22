import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart' as di;
import 'license_activation_dialog.dart';
import 'package:gym/core/utils/external_launcher.dart';

class PremiumUpsellDialog extends StatelessWidget {
  final int? featureIndex;
  final String? featureName;
  final String? featureDescription;

  const PremiumUpsellDialog({
    super.key,
    this.featureIndex,
    this.featureName,
    this.featureDescription,
  });

  static Future<void> show(
    BuildContext context, {
    int? featureIndex,
    String? featureName,
    String? featureDescription,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => PremiumUpsellDialog(
        featureIndex: featureIndex,
        featureName: featureName,
        featureDescription: featureDescription,
      ),
    );
  }

  Map<String, String> _getFeatureDetails() {
    if (featureName != null && featureDescription != null) {
      return {'title': featureName!, 'desc': featureDescription!, 'icon': '⭐'};
    }

    switch (featureIndex) {
      case 4:
        return {
          'title': 'التدريب الخاص (PT) وإدارة الكباتن',
          'desc': 'إدارة باقات التدريب الخاص، توزيع الحصص، حظر التجاوز، وتوثيق سجل التمارين لكل كابتن.',
          'icon': '🏋️‍♂️',
        };
      case 6:
        return {
          'title': 'البوفيه ونقاط البيع السريعة (POS & Buffet)',
          'desc': 'كاشير مبيعات كامل بالباركود، جرد فوري للمخزون، وتنبيهات نواقص المكملات والمشروبات وربط الأرباح بالخزينة.',
          'icon': '🥤',
        };
      case 7:
        return {
          'title': 'الحصص والتمارين الجماعية (Group Classes)',
          'desc': 'جدولة حصص الكروس فيت، الزومبا، الساونا، وتحديد الطاقة الاستيعابية لكل صالة ومدرب.',
          'icon': '🤸',
        };
      case 8:
        return {
          'title': 'الخزائن والدواليب (Lockers & Keys)',
          'desc': 'تأجير الدواليب، تسجيل فترات الحجز، متابعة المفاتيح، ورد مبالغ التأمين تلقائياً.',
          'icon': '🔑',
        };
      case 10:
        return {
          'title': 'مركز ذكاء الأعمال (BI & Analytics)',
          'desc': 'تحليلات بيانية متطورة، كشف أوقات الذروة، نسب التجديد والغياب، وتقارير نمو الإيرادات مقارنة بالشهور السابقة.',
          'icon': '🚀',
        };
      case 11:
        return {
          'title': 'الأتمتة ورسائل واتساب الذكية (WhatsApp CRM)',
          'desc': 'إرسال إيصالات الدفع الرقمية، تذكير الأعضاء قبل انتهاء الاشتراك بـ 3 أيام أوتوماتيكياً، وحملات استرجاع الغائبين.',
          'icon': '🤖',
        };
      default:
        return {
          'title': 'ميزة احترافية حصرية',
          'desc': 'هذه الميزة متاحة حصرياً لأصحاب باقة MG-Raqeem PRO لمساعدتك على تعظيم أرباح صالتك وأتمتة العمل بالكامل.',
          'icon': '👑',
        };
    }
  }

  void _openWhatsAppForUpgrade(BuildContext context) async {
    final gymProfile = di.sl<GymProfileService>().profile;
    const supportPhone = '201000000000'; // Replace with official sales line
    final text = Uri.encodeComponent(
      'مرحباً، أود ترقية اشتراك برنامجي في صالة "${gymProfile.gymName}" إلى الباقة الاحترافية (MG-Raqeem PRO 👑) لتفعيل كافة الميزات المتقدمة.',
    );
    final urlStr = 'https://wa.me/$supportPhone?text=$text';

    try {
      await ExternalLauncher.openUrl(urlStr);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final feat = _getFeatureDetails();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: Colors.white,
      elevation: 12,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(28.0),
            child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Badge
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                    ),
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.amber.withValues(alpha: 0.35),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'ميزة حصرية للباقة الاحترافية PRO 👑',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Feature Name Box
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.1)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(feat['icon']!, style: const TextStyle(fontSize: 28)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            feat['title']!,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            feat['desc']!,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Colors.grey.shade700,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Included PRO Features Bullets
              const Text(
                'تشمل باقة MG-Raqeem PRO المتطورة أيضاً:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87),
              ),
              const SizedBox(height: 8),
              _buildBullet('🤖 روبوت واتساب المباشر لإيصالات الدفع وتذكير التجديد التلقائي.'),
              _buildBullet('🥤 كاشير وجرد بوفيه الجيم بالباركود وحساب أرباح المكملات.'),
              _buildBullet('🔒 نظام الورديات وتسليم الشيفتات وكشف العجز والزيادة بالملّي.'),
              _buildBullet('🏋️ إدارة التدريب الشخصي PT وحصص الكباتن والاشتراكات الخاصة.'),
              _buildBullet('📊 تقارير ذكاء الأعمال المتقدمة BI ومتابعة نمو الصالة.'),
              const SizedBox(height: 24),

              // Action Buttons
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.key_rounded, size: 18),
                      label: const Text(
                        'إدخال كود التفعيل للترقية 🚀',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD97706),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 2,
                      ),
                      onPressed: () {
                        Navigator.of(context).pop();
                        LicenseActivationDialog.show(context);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.chat_outlined, size: 16, color: Color(0xFF059669)),
                      label: const Text(
                        'طلب الترقية 💬',
                        style: TextStyle(color: Color(0xFF059669), fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF059669)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => _openWhatsAppForUpgrade(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('إغلاق والمتابعة في الباقة العادية', style: TextStyle(color: Colors.grey, fontSize: 12)),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildBullet(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('• ', style: TextStyle(color: Color(0xFFD97706), fontWeight: FontWeight.bold, fontSize: 14)),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 11.5, color: Colors.black87),
            ),
          ),
        ],
      ),
    );
  }
}
