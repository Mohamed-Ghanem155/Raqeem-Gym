import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routes/app_routes.dart';
import '../../../../core/services/licensing_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../injection_container.dart';

/// شاشة إلزامية تظهر قبل الدخول لأي شاشة أخرى عندما لا يوجد ترخيص ساري
/// ولا تجربة نشطة. لا يمكن تجاوزها بالرجوع أو بإغلاق حوار.
class LicenseGatePage extends StatefulWidget {
  const LicenseGatePage({super.key});

  @override
  State<LicenseGatePage> createState() => _LicenseGatePageState();
}

class _LicenseGatePageState extends State<LicenseGatePage> {
  final _service = sl<LicensingService>();
  final _tokenController = TextEditingController();
  bool _busy = false;
  bool _trialAvailable = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final available = await _service.isTrialAvailable();
    if (!mounted) return;
    setState(() => _trialAvailable = available);
  }

  Future<void> _activate() async {
    final token = _tokenController.text.trim();
    if (token.isEmpty) {
      setState(() => _error = 'الصق كود الترخيص أولاً');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final info = await _service.activateLicense(token);
      if (!mounted) return;
      setState(() => _busy = false);
      if (info.isValid) {
        context.go(AppRoutes.login);
      } else {
        setState(() => _error = info.errorMessage ?? 'كود الترخيص غير صالح');
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'تعذّر التحقق من كود الترخيص الآن — حاول مرة أخرى';
      });
    }
  }

  Future<void> _startTrial() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _service.startTrial();
      if (!mounted) return;
      setState(() => _busy = false);
      context.go(AppRoutes.login);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _copyMachineId(String machineId) async {
    await Clipboard.setData(ClipboardData(text: machineId));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم نسخ معرّف الجهاز')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final info = _service.current;
    final machineId = info.machineId;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0F1D),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF0A0F1D), Color(0xFF0F172A), Color(0xFF111C3A)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxWidth: 520),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.accentColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(Icons.verified_user_rounded,
                              color: AppTheme.accentColor, size: 26),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'تفعيل Raqeem Gym',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      info.statusArabic,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.72),
                        fontSize: 13,
                        height: 1.6,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'معرّف هذا الجهاز (ابعته للمطوّر للحصول على كود الترخيص)',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: SelectableText(
                              machineId,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                letterSpacing: 0.6,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'نسخ',
                            onPressed: () => _copyMachineId(machineId),
                            icon: const Icon(Icons.copy_rounded,
                                color: Colors.white70, size: 18),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _tokenController,
                      minLines: 3,
                      maxLines: 6,
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                      decoration: InputDecoration(
                        labelText: 'كود الترخيص',
                        hintText: 'الصق الكود هنا (يبدأ بـ eyJ...)',
                        labelStyle: const TextStyle(color: Colors.white70),
                        hintStyle:
                            const TextStyle(color: Colors.white38, fontSize: 12),
                        filled: true,
                        fillColor: Colors.black.withValues(alpha: 0.25),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        style: const TextStyle(color: Color(0xFFF87171), fontSize: 12.5),
                      ),
                    ],
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _busy ? null : _activate,
                      icon: _busy
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.key_rounded, size: 18),
                      label: const Text('تفعيل البرنامج'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accentColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    if (_trialAvailable) ...[
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _startTrial,
                        icon: const Icon(Icons.timer_outlined, size: 18),
                        label: const Text('ابدأ التجربة المجانية (15 يوماً)'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      'التجربة تُمنح مرة واحدة لكل جهاز. بعد انتهائها يتوقف '
                      'البرنامج على هذه الشاشة حتى يتم إدخال كود ترخيص ساري.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.45),
                        fontSize: 11,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
