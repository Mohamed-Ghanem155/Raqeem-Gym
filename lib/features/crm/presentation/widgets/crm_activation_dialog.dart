import 'package:flutter/material.dart';
import '../../../../core/services/crm_service.dart';
import '../../../../injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';

class CrmActivationDialog extends StatefulWidget {
  final VoidCallback? onActivated;

  const CrmActivationDialog({super.key, this.onActivated});

  @override
  State<CrmActivationDialog> createState() => _CrmActivationDialogState();
}

class _CrmActivationDialogState extends State<CrmActivationDialog> {
  final _keyController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  Future<void> _activate() async {
    final key = _keyController.text.trim();
    if (key.isEmpty) return;

    setState(() => _isLoading = true);
    final success = await sl<CrmService>().activateCrmLicense(key);
    setState(() => _isLoading = false);

    if (mounted) {
      if (success) {
        Navigator.pop(context);
        widget.onActivated?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تهانينا! تم تفعيل موديول الـ CRM الذكي وربط واتساب بنجاح مدى الحياة! 🚀'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('كود الترخيص غير صالح (صيغة أو رقم تحقق خاطئ). يرجى التأكد من كود الشراء.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 540),
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF25D366), Color(0xFF128C7E)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(Icons.smart_toy_rounded, color: Colors.white, size: 30),
                ),
                const SizedBox(width: 16),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ترقية موديول MG-Raqeem CRM 🤖',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'أتمتة ذكية كاملة مع واتساب لزيادة المبيعات والاحتفاظ بالمشتركين',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 22),

            // Benefits cards
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.green.shade50.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.green.shade200),
              ),
              child: Column(
                children: [
                  _buildBenefit('🚀 أتمتة كاملة 100% بالخلفية بدون أي تدخل يدوي من الموظف.'),
                  const SizedBox(height: 8),
                  _buildBenefit('💬 إرسال إيصالات الدفع، وتقارير InBody، وتذكيرات التجديد تلقائياً.'),
                  const SizedBox(height: 8),
                  _buildBenefit('🎯 رادار استرجاع الغائبين التلقائي لرفع معدل تجديد الاشتراكات.'),
                  const SizedBox(height: 8),
                  _buildBenefit('💼 تقرير الـ Z-Report اليومي يصل لرقم صاحب الجيم كل ليلة على واتسابه.'),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Key input
            TextFormField(
              controller: _keyController,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'أدخل كود تفعيل موديول الـ CRM الإضافي *',
                hintText: 'CRM-XXXX-XXXX-XXXC',
                helperText: 'صيغة الكود: 3 مجموعات من 4 خانات، آخر خانة رقم تحقق تلقائي',
                prefixIcon: Icon(Icons.vpn_key),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('إلغاء'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _activate,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF128C7E),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: _isLoading
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Text('تفعيل الموديول الآن'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBenefit(String text) {
    return Row(
      children: [
        const Icon(Icons.check_circle_rounded, color: Color(0xFF128C7E), size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}
