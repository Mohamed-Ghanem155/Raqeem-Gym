import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/services/licensing_service.dart';
import '../../../../core/services/audio_feedback_service.dart';
import '../../../../injection_container.dart' as di;

class LicenseActivationDialog extends StatefulWidget {
  const LicenseActivationDialog({super.key});

  /// يُفتح من داخل التطبيق فقط (تفعيل أثناء التجربة / تجديد / ترقية)؛
  /// الدخول بدون ترخيص ساري أو تجربة نشطة محظور أصلاً ببوابة الترخيص
  /// في الراوتر، فلا توجد «متابعة بدون ترخيص».
  static Future<bool?> show(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (_) => const LicenseActivationDialog(),
    );
  }

  @override
  State<LicenseActivationDialog> createState() => _LicenseActivationDialogState();
}

class _LicenseActivationDialogState extends State<LicenseActivationDialog> {
  final LicensingService _licensingService = di.sl<LicensingService>();
  final TextEditingController _tokenController = TextEditingController();

  String _machineId = 'جارٍ الاستخراج...';
  bool _isLoading = false;
  String? _errorMessage;
  bool _isSuccess = false;
  bool _isTrialAvailable = true;
  bool _copied = false;
  String _activatedTierText = '🎉 تم تفعيل رخصة البرنامج بنجاح! جاري الدخول...';

  @override
  void initState() {
    super.initState();
    _loadMachineId();
  }

  @override
  void dispose() {
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _loadMachineId() async {
    try {
      final mid = await _licensingService.getMachineId();
      final available = await _licensingService.isTrialAvailable();
      if (mounted) {
        setState(() {
          _machineId = mid;
          _isTrialAvailable = available;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _machineId = 'GYM-DEVICE';
        });
      }
    }
  }

  void _copyMachineId() {
    Clipboard.setData(ClipboardData(text: _machineId));
    // تأكيد ظاهر داخل الديالوج نفسه — SnackBar يختفي خلف حاجزه (C-D10).
    setState(() => _copied = true);
  }

  /// رسالة عربية بسيطة بلا نص تقني خام من مكتبة التوقيع.
  String _plainLicenseError(LicenseInfo result) {
    final raw = result.errorMessage ?? '';
    if (raw.contains('مخصص لجهاز') ||
        raw.contains('انتهت صلاحية') ||
        raw.contains('مخصص لتطبيق') ||
        raw.contains('ليس كود ترخيص')) {
      return raw;
    }
    return 'كود الترخيص غير صحيح — تأكد أنك نسخته كاملًا كما استلمته، '
        'وأن هذا الكود صادر لكود هذا الجهاز الظاهر أعلاه.';
  }

  Future<void> _activate() async {
    final token = _tokenController.text.trim();
    if (token.isEmpty) {
      setState(() {
        _errorMessage = 'الصق كود الترخيص المستلم أولًا ثم اضغط تفعيل.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    LicenseInfo result;
    try {
      result = await _licensingService.activateLicense(token);
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'تعذّر التحقق من كود الترخيص الآن — حاول مرة أخرى';
        });
      }
      return;
    }

    if (mounted) {
      setState(() => _isLoading = false);

      if (result.isValid) {
        AudioFeedbackService.playSuccess();
        setState(() {
          _isSuccess = true;
          _activatedTierText = '🎉 تم تفعيل ${result.tierArabic} بنجاح! جاري الدخول...';
        });

        await Future.delayed(const Duration(milliseconds: 1200));
        if (mounted) {
          Navigator.of(context).pop(true);
        }
      } else {
        AudioFeedbackService.playWarning();
        setState(() {
          _errorMessage = _plainLicenseError(result);
        });
      }
    }
  }

  /// تشغيل النسخة التجريبية المجانية (15 يوماً) مرة واحدة قطعية لكل جهاز.
  Future<void> _startTrial() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final info = await _licensingService.startTrial();
      if (!mounted) return;
      if (!info.isTrialMode) {
        setState(() {
          _isLoading = false;
          _isTrialAvailable = false;
          _errorMessage = info.errorMessage ?? 'تم استهلاك النسخة التجريبية على هذا الجهاز سابقاً.';
        });
        return;
      }
      AudioFeedbackService.playSuccess();
      setState(() {
        _isLoading = false;
        _isSuccess = true;
        _activatedTierText =
            '🎉 تم تشغيل النسخة التجريبية المجانية (${info.daysRemaining} يوم) بكل المميزات! جاري الدخول...';
      });

      await Future.delayed(const Duration(milliseconds: 1200));
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isTrialAvailable = false;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Platform.isAndroid || Platform.isIOS;
    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 40,
        vertical: 24,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      elevation: 16,
      backgroundColor: Colors.white,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Gradient
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [const Color(0xFF1E293B), Colors.black87],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.verified_user_rounded, color: Colors.amber, size: 28),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'تفعيل ترخيص برنامج MG-Raqeem Gym 🔐',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'نظام الحماية الرقمية والربط بعتاد الجهاز (RSA-2048)',
                            style: TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context, false),
                      icon: const Icon(Icons.close, color: Colors.white70),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Machine ID Box
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Text(
                                  'كود تعريف هذا الجهاز (Machine ID) 💻',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.blue),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue.shade700,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  visualDensity: VisualDensity.compact,
                                ),
                                icon: Icon(
                                    _copied
                                        ? Icons.check_circle_rounded
                                        : Icons.copy_rounded,
                                    size: 14),
                                label: Text(_copied ? 'تم النسخ ✓' : 'نسخ الكود',
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                onPressed: _copyMachineId,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          if (_copied) ...[
                            const Text(
                              '✅ تم نسخ كود الجهاز — الصقه الآن في رسالتك للمطوّر لإصدار الترخيص.',
                              style: TextStyle(
                                  color: Colors.teal,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 6),
                          ],
                          SelectableText(
                            _machineId,
                            style: const TextStyle(
                              fontFamily: 'Consolas',
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              letterSpacing: 0.8,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Instruction steps
                    const Text(
                      'خطوات تفعيل البرنامج:',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '1. اضغط "نسخ الكود" أعلاه وأرسله إلى المطور أو إدارة المبيعات.\n'
                      '2. بعد سداد الاشتراك السنوي، ستستلم كود الترخيص الرقمي الخاص بهذا الجهاز.\n'
                      '3. الصق كود الترخيص في الخانة أدناه واضغط "تفعيل البرنامج".',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700, height: 1.5),
                    ),

                    const SizedBox(height: 16),

                    // License Token Input
                    const Text(
                      'الصق كود الترخيص هنا (License Token) * :',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _tokenController,
                      maxLines: 4,
                      onChanged: (_) {
                        if (_errorMessage != null) {
                          setState(() => _errorMessage = null);
                        }
                      },
                      style: const TextStyle(fontFamily: 'Consolas', fontSize: 11),
                      decoration: InputDecoration(
                        hintText: 'eyJhbGciOiJSUzI1NiIsInR5cCI6IkpXVCJ9...',
                        hintStyle: TextStyle(color: Colors.grey.shade400),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        contentPadding: const EdgeInsets.all(12),
                      ),
                    ),

                    // Error Message
                    if (_errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline, color: Colors.red, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: const TextStyle(color: Colors.red, fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Success Feedback
                    if (_isSuccess) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.check_circle, color: Colors.green, size: 22),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _activatedTierText,
                                style: const TextStyle(color: Colors.green, fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),

                    // Action Buttons
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.blueGrey,
                            side: const BorderSide(color: Colors.blueGrey),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                          icon: const Icon(Icons.arrow_back, size: 18),
                          label: const Text('إغلاق'),
                          onPressed: () => Navigator.pop(context, false),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _isTrialAvailable ? Colors.amber.shade900 : Colors.grey,
                            side: BorderSide(color: _isTrialAvailable ? Colors.amber.shade700 : Colors.grey.shade400),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                          icon: Icon(_isTrialAvailable ? Icons.timer_outlined : Icons.lock_outline, size: 18),
                          label: Text(_isTrialAvailable ? 'نسخة تجريبية 15 يوماً' : 'التجربة استُهلكت سابقاً 🔒'),
                          onPressed: (_isLoading || _isSuccess || !_isTrialAvailable) ? null : _startTrial,
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal.shade700,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: _isLoading
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                              : const Icon(Icons.check_circle_outline, size: 18),
                          label: Text(
                            _isLoading ? 'جارٍ التحقق...' : 'تفعيل البرنامج الآن 🚀',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          onPressed: _isLoading || _isSuccess ? null : _activate,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
