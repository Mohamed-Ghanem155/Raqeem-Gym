import 'package:flutter/material.dart';

import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';
import '../../../license/presentation/widgets/license_activation_dialog.dart';
import 'package:gym/core/utils/platform_utils.dart';
import 'package:gym/core/utils/external_launcher.dart';

class CrmUpgradeGate extends StatelessWidget {
  final VoidCallback onActivated;

  const CrmUpgradeGate({super.key, required this.onActivated});

  void _openWhatsAppForUpgrade(BuildContext context) async {
    final gymProfile = sl<GymProfileService>().profile;
    const supportPhone = '201000000000'; // خط المبيعات والدعم الفني
    final text = Uri.encodeComponent(
      'مرحباً، أود ترقية اشتراك برنامجي في صالة "${gymProfile.gymName}" إلى الباقة الاحترافية (MG-Raqeem PRO 👑) لتفعيل موديول الأتمتة و CRM.',
    );
    final urlStr = 'https://wa.me/$supportPhone?text=$text';

    try {
      await ExternalLauncher.openUrl(urlStr);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: SingleChildScrollView(
          child: Container(
            width: PlatformUtils.dialogWidth(context, 660),
            margin: const EdgeInsets.symmetric(vertical: 24),
            padding: const EdgeInsets.all(36),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Pro Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.stars_rounded, color: Color(0xFFD97706), size: 16),
                      SizedBox(width: 6),
                      Text(
                        'ميزة حصرية ضمن باقة MG-Raqeem PRO 👑',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Icon
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF25D366), Color(0xFF128C7E)],
                    ),
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF25D366).withValues(alpha: 0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.smart_toy_rounded,
                    color: Colors.white,
                    size: 46,
                  ),
                ),
                const SizedBox(height: 18),

                // Title
                const Text(
                  'موديول الأتمتة الذكي و CRM 🤖',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),

                // Subtitle explanation
                const Text(
                  'موديول الـ CRM مشمول بالكامل تلقائياً ضمن الباقة الاحترافية (PRO)، ولا يتطلب أي مفتاح ترخيص منفصل. بمجرد تفعيل باقة PRO، يتم تفعيل كافة أدوات واتساب والأتمتة فوراً.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.5, color: Color(0xFF64748B), height: 1.6),
                ),
                const SizedBox(height: 22),

                // Feature Highlights
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      _buildFeatureRow(
                        icon: Icons.chat_rounded,
                        color: const Color(0xFF25D366),
                        title: 'إرسال إيصالات الدفع ورسائل الترحيب عبر واتساب تلقائياً',
                      ),
                      const Divider(height: 18, color: Color(0xFFE2E8F0)),
                      _buildFeatureRow(
                        icon: Icons.notification_important_rounded,
                        color: const Color(0xFFF59E0B),
                        title: 'تنبيهات تلقائية بتجديد الاشتراك قبل الانتهاء بـ 3 أيام وتنبيه بالانتهاء',
                      ),
                      const Divider(height: 18, color: Color(0xFFE2E8F0)),
                      _buildFeatureRow(
                        icon: Icons.volunteer_activism_rounded,
                        color: const Color(0xFFEC4899),
                        title: 'حملات استعادة الغائبين ومشاركة تقارير قياسات InBody مع الأعضاء',
                      ),
                      const Divider(height: 18, color: Color(0xFFE2E8F0)),
                      _buildFeatureRow(
                        icon: Icons.analytics_rounded,
                        color: const Color(0xFF3B82F6),
                        title: 'تقرير إحصائي يومي لمالك الجيم عن الحضور والإيرادات والمصروفات',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 26),

                // Action buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ElevatedButton.icon(
                      icon: const Icon(Icons.workspace_premium_rounded, size: 20),
                      label: const Text('تفعيل الباقة الاحترافية (PRO 👑)'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF128C7E),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 2,
                      ),
                      onPressed: () async {
                        final activated = await LicenseActivationDialog.show(context);
                        if (activated == true) {
                          onActivated();
                        }
                      },
                    ),
                    const SizedBox(width: 14),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                      label: const Text('طلب ترقية عبر واتساب'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF128C7E),
                        side: const BorderSide(color: Color(0xFF128C7E)),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => _openWhatsAppForUpgrade(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureRow({
    required IconData icon,
    required Color color,
    required String title,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF334155),
            ),
          ),
        ),
      ],
    );
  }
}
