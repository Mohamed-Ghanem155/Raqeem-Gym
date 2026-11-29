import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/crm_service.dart';
import '../../../../core/services/licensing_service.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/crm_settings.dart';
import '../../domain/entities/crm_message_log.dart';
import '../widgets/edit_template_dialog.dart';
import '../widgets/crm_upgrade_gate.dart';
import '../widgets/crm_log_stat.dart';

class CrmPage extends StatefulWidget {
  const CrmPage({super.key});

  @override
  State<CrmPage> createState() => _CrmPageState();
}

class _CrmPageState extends State<CrmPage> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _testPhoneController = TextEditingController();
  final _testMsgController = TextEditingController(text: 'تجربة إرسال رسالة آلية عبر نظام MG-Raqeem CRM 🚀');
  final _ownerPhoneController = TextEditingController();
  final _whatsappPhoneController = TextEditingController();
  final _waPhoneIdController = TextEditingController();
  final _waTokenController = TextEditingController();
  final _waDailyLimitController = TextEditingController();
  String _waApiVersion = 'v21.0';
  bool _waTokenHidden = true;
  bool _isSavingWaLink = false;
  bool _isTestingWaLink = false;

  // Campaign controllers
  final _campaignMsgController = TextEditingController(text: 'عرض خاص ومحدود لكابتن {اسم_العضو}! 🔥 جدد اشتراكك هذا الأسبوع واحصل على أسبوع إضافي مجاناً!');
  String _campaignAudience = 'النشطين';

  List<CrmMessageLog> _logs = [];
  Map<String, dynamic> _stats = {'total': 0, 'today': 0};
  bool _isLoadingLogs = true;
  bool _isSendingTest = false;
  List<ManualReminderItem> _manualQueue = const [];
  bool _isLoadingQueue = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadLogs();
    _loadManualQueue();

    final s = sl<CrmService>().settings;
    if (s != null) {
      _ownerPhoneController.text = s.ownerPhoneNumber;
      _whatsappPhoneController.text = s.connectedPhoneNumber;
      _waPhoneIdController.text = s.waMetaPhoneNumberId;
      _waTokenController.text = s.waMetaAccessToken;
      _waDailyLimitController.text = s.waAutoSendDailyLimit.toString();
      _waApiVersion = s.waMetaApiVersion.isNotEmpty ? s.waMetaApiVersion : 'v21.0';
    }
  }

  Future<void> _loadManualQueue() async {
    setState(() => _isLoadingQueue = true);
    try {
      final items = await sl<CrmService>().previewPendingReminders();
      if (mounted) {
        setState(() {
          _manualQueue = items;
          _isLoadingQueue = false;
        });
      }
    } catch (e) {
      debugPrint('[CRM Queue] preview failed: $e');
      if (mounted) setState(() => _isLoadingQueue = false);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _testPhoneController.dispose();
    _testMsgController.dispose();
    _ownerPhoneController.dispose();
    _whatsappPhoneController.dispose();
    _waPhoneIdController.dispose();
    _waTokenController.dispose();
    _waDailyLimitController.dispose();
    _campaignMsgController.dispose();
    super.dispose();
  }

  Future<void> _loadLogs() async {
    final crm = sl<CrmService>();
    final logs = await crm.getMessageLogs();
    final stats = await crm.getStats();
    if (mounted) {
      setState(() {
        _logs = logs;
        _stats = stats;
        _isLoadingLogs = false;
      });
    }
  }

  Future<void> _sendTestMessage() async {
    final phone = _testPhoneController.text.trim();
    final msg = _testMsgController.text.trim();
    if (phone.isEmpty || msg.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى إدخال رقم الهاتف ونص الرسالة'), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _isSendingTest = true);
    final success = await sl<CrmService>().enqueueAndSendMessage(
      recipientName: 'تجربة إرسال',
      recipientPhone: phone,
      messageType: 'manual',
      messageText: msg,
    );
    setState(() => _isSendingTest = false);

    if (mounted) {
      _loadLogs();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success ? 'تم إرسال الرسالة التجريبية بنجاح! 🚀' : 'فشل الإرسال'),
          backgroundColor: success ? Colors.green : Colors.red,
        ),
      );
    }
  }

  Future<void> _saveWaLink(CrmSettings settings) async {
    final crm = sl<CrmService>();
    final phoneId = _waPhoneIdController.text.trim();
    final token = _waTokenController.text.trim();
    final limit = int.tryParse(_waDailyLimitController.text.trim()) ?? 100;

    if (settings.waProvider == 'meta_cloud') {
      if (phoneId.isEmpty || token.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('لإرسال حقيقي عبر Meta Cloud API أدخل Phone Number ID و Access Token'), backgroundColor: Colors.orange),
        );
        return;
      }
    }

    setState(() => _isSavingWaLink = true);
    await crm.updateSettings(settings.copyWith(
      waMetaPhoneNumberId: phoneId,
      waMetaAccessToken: token,
      waMetaApiVersion: _waApiVersion,
      waAutoSendDailyLimit: limit.clamp(1, 1000),
    ));
    if (!mounted) return;
    setState(() => _isSavingWaLink = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حفظ إعدادات ربط واتساب Cloud API ✅'), backgroundColor: Colors.green),
    );
  }

  Future<void> _testWaLink(CrmSettings settings) async {
    final crm = sl<CrmService>();
    // نحفظ أولاً للتأكد أن الاختبار يجري على القيم الحالية في الحقول
    await crm.updateSettings(settings.copyWith(
      waMetaPhoneNumberId: _waPhoneIdController.text.trim(),
      waMetaAccessToken: _waTokenController.text.trim(),
      waMetaApiVersion: _waApiVersion,
    ));
    if (!mounted) return;

    final testPhone = _testPhoneController.text.trim().isNotEmpty
        ? _testPhoneController.text.trim()
        : settings.connectedPhoneNumber.trim();
    if (testPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أدخل رقم هاتف للتجربة في حقل «رقم هاتف للتجربة» أولاً'), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _isTestingWaLink = true);
    final result = await crm.sendTestMessage(toPhone: testPhone);
    if (!mounted) return;
    setState(() => _isTestingWaLink = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.ok
            ? '✅ الربط شغال! تم استلام رقم مرجعي من Meta: ${result.messageId ?? '—'}'
            : '❌ فشل الإرسال عبر Meta: ${result.errorMessage ?? "خطأ غير معروف"}'),
        backgroundColor: result.ok ? Colors.green : Colors.red,
        duration: const Duration(seconds: 6),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final crm = sl<CrmService>();
    final licensing = sl<LicensingService>();

    return ListenableBuilder(
      listenable: Listenable.merge([crm.settingsNotifier, licensing.licenseNotifier]),
      builder: (context, _) {
        final settings = crm.settings;
        if (settings == null) {
          return const Center(child: CircularProgressIndicator());
        }

        // يُفتح الـ CRM تلقائياً مع تفعيل رخصة الـ PRO أو التجربة المجانية للبرنامج
        final isUnlocked = licensing.current.isPremium || crm.isCrmUnlocked;
        if (!isUnlocked) {
          return CrmUpgradeGate(onActivated: () => setState(() {}));
        }

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow = constraints.maxWidth < 900;
                    final titleWidget = Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF25D366), Color(0xFF128C7E)],
                            ),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF25D366).withValues(alpha: 0.3),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Icon(Icons.smart_toy_rounded, color: Colors.white, size: 28),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Flexible(
                                    child: Text(
                                      'إدارة علاقات العملاء والأتمتة الذكية (CRM) 🤖',
                                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.green.shade50,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(color: Colors.green.shade300),
                                    ),
                                    child: const Text(
                                      'نسخة المحترفين PRO',
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.green),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'محرك واتساب: ترحيب، تجديد، انتهاء الاشتراك، إيصالات، استرجاع الغائبين، وتقارير المالك',
                                style: TextStyle(fontSize: 12, color: AppTheme.textLightColor),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Builder(
                                builder: (context) {
                                  final isMetaMode = settings.waProvider == 'meta_cloud' && crm.isMetaCloudConfigured;
                                  return Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: isMetaMode ? Colors.green.shade50 : Colors.amber.shade50,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: isMetaMode ? Colors.green.shade200 : Colors.amber.shade200),
                                    ),
                                    child: Text(
                                      isMetaMode
                                          ? 'نمط «Meta Cloud API»: إرسال حقيقي من الخلفية — الرسائل تخرج تلقائياً عبر واجهة Meta الرسمية.'
                                          : 'نمط «فتح المحادثة» (Click-to-chat): تُفتح نافذة واتساب بالرسالة جاهزة، والموظف يضغط «إرسال» لإتمامها — ليس إرسالاً صامتاً من السيرفر.',
                                      style: TextStyle(fontSize: 10, color: isMetaMode ? Colors.green.shade900 : Colors.deepOrange, height: 1.3),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    );

                    final badgeWidget = ValueListenableBuilder<String>(
                      valueListenable: crm.gatewayStatusNotifier,
                      builder: (context, status, _) {
                        final isMetaMode = settings.waProvider == 'meta_cloud';
                        final isReady = crm.isMetaCloudConfigured;
                        final Color fg;
                        final Color bg, border;
                        final IconData icon;
                        final String label;
                        if (isMetaMode && isReady) {
                          fg = Colors.green.shade800; bg = Colors.green.shade50; border = Colors.green.shade300; icon = Icons.cloud_done_rounded;
                          label = 'Meta Cloud API متصل 🟢 — إرسال حقيقي';
                        } else if (isMetaMode) {
                          fg = Colors.orange.shade900; bg = Colors.orange.shade50; border = Colors.orange.shade300; icon = Icons.cloud_off_rounded;
                          label = 'Meta Cloud API غير مكتمل ⚠️ — أكمل بيانات الربط';
                        } else if (status == 'connected' || settings.whatsappConnected) {
                          fg = Colors.blueGrey.shade800; bg = Colors.blueGrey.shade50; border = Colors.blueGrey.shade300; icon = Icons.chat_rounded;
                          label = 'وضع يدوي (wa.me) ⚪ — ليس إرسالاً تلقائياً';
                        } else {
                          fg = Colors.red.shade800; bg = Colors.red.shade50; border = Colors.red.shade300; icon = Icons.wifi_off;
                          label = 'واتساب غير مفعّل 🔴';
                        }
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: bg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(icon, size: 16, color: fg),
                              const SizedBox(width: 8),
                              Text(
                                label,
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: fg),
                              ),
                            ],
                          ),
                        );
                      },
                    );

                    if (isNarrow) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          titleWidget,
                          const SizedBox(height: 12),
                          badgeWidget,
                        ],
                      );
                    }

                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(child: titleWidget),
                        const SizedBox(width: 16),
                        badgeWidget,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 20),
                // Tabs Navigation
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4)),
                    ],
                  ),
                  child: TabBar(
                    controller: _tabController,
                    // موبايل: تمرير أفقي بدل ضغط 4 تابات في العرض
                    isScrollable: MediaQuery.sizeOf(context).width < 900,
                    tabAlignment: MediaQuery.sizeOf(context).width < 900
                        ? TabAlignment.start
                        : null,
                    labelColor: const Color(0xFF128C7E),
                    unselectedLabelColor: Colors.grey,
                    indicatorColor: const Color(0xFF128C7E),
                    tabs: const [
                      Tab(text: 'ربط واتساب', icon: Icon(Icons.link_rounded)),
                      Tab(text: 'بوتات الأتمتة والقوالب', icon: Icon(Icons.auto_mode_rounded)),
                      Tab(text: 'سجل الرسائل الحية', icon: Icon(Icons.history_toggle_off)),
                      Tab(text: 'الحملات التسويقية', icon: Icon(Icons.campaign_rounded)),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Tab Views
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildGatewayTab(settings),
                      _buildBotsTab(settings),
                      _buildLogsTab(),
                      _buildCampaignTab(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // --- Tab 1: Gateway (manual number / Meta Cloud API) ---
  // --- Tab 1: Gateway & Connection ---
  Widget _buildGatewayTab(CrmSettings settings) {
    final crm = sl<CrmService>();

    return SingleChildScrollView(
      child: Column(
        children: [
          _buildWaCloudApiCard(settings),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: box.maxWidth < 700 ? 900 : box.maxWidth,
                child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left: Connection Card
          Expanded(
            flex: 3,
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('إعدادات الربط المباشر مع واتساب (WhatsApp Web & Desktop)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  const Text(
                    'اربط خط واتساب الجيم المعتمد لإرسال التنبيهات، الإيصالات، رسائل الترحيب وحملات الاسترجاع.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 24),

                  ValueListenableBuilder<String>(
                    valueListenable: crm.gatewayStatusNotifier,
                    builder: (context, status, _) {
                      final isConn = status == 'connected' || settings.whatsappConnected;
                      if (isConn) {
                        return Container(
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.green.shade200),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const Icon(Icons.check_circle_rounded, color: Colors.green, size: 58),
                              const SizedBox(height: 12),
                              Text(
                                'محرك الواتساب متصل ونشط 🟢',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green.shade900),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'الوضع اليدوي (wa.me) مفعّل على: ${settings.connectedPhoneNumber} — يفتح محادثة جاهزة والموظف يضغط «إرسال». للإرسال التلقائي الحقيقي فعّل Meta Cloud API من البطاقة بالأعلى.',
                                style: TextStyle(fontSize: 13, color: Colors.green.shade800, height: 1.6),
                              ),
                              const SizedBox(height: 20),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 12,
                                runSpacing: 8,
                                children: [
                                  ElevatedButton.icon(
                                    icon: const Icon(Icons.send_rounded, size: 16),
                                    label: const Text('اختبار الإرسال الآن'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF128C7E),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                    onPressed: () {
                                      _testPhoneController.text = settings.connectedPhoneNumber;
                                      _sendTestMessage();
                                    },
                                  ),
                                  OutlinedButton.icon(
                                    icon: const Icon(Icons.link_off, size: 16, color: Colors.red),
                                    label: const Text('فصل أو تغيير الخط', style: TextStyle(color: Colors.red)),
                                    style: OutlinedButton.styleFrom(
                                      side: BorderSide(color: Colors.red.shade300),
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                    onPressed: () => crm.disconnectGateway(),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }

                      return Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.phonelink_setup, size: 30, color: Color(0xFF128C7E)),
                                SizedBox(width: 10),
                                Text(
                                  'تحديد وتفعيل خط الواتساب المعتمد للجيم',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'أدخل رقم هاتف الجيم المخصص للتواصل مع المشتركين (واتساب للأعمال أو واتساب العادي):',
                              style: TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              controller: _whatsappPhoneController,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                labelText: 'رقم هاتف الواتساب',
                                hintText: 'مثال: 01012345678',
                                prefixIcon: Icon(Icons.phone_android),
                              ),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              icon: const Icon(Icons.check_circle_outline),
                              label: const Text('حفظ وتفعيل محرك الواتساب المباشر 🚀'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF128C7E),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: () async {
                                final phone = _whatsappPhoneController.text.trim();
                                if (phone.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('يرجى إدخال رقم هاتف الجيم'), backgroundColor: Colors.orange),
                                  );
                                  return;
                                }
                                await crm.connectWhatsAppNumber(phone);
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('تم تفعيل خط الواتساب بنجاح! 🟢'), backgroundColor: Colors.green),
                                );
                              },
                            ),
                            const SizedBox(height: 20),
                            const Divider(),
                            const SizedBox(height: 10),
                            const Text('مميزات الوضع اليدوي (wa.me):', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            const SizedBox(height: 8),
                            const Text('• يفتح محادثة واتساب (تطبيق سطح المكتب أو المتصفح) بالرسالة معبأة مسبقاً، والموظف يضغط «إرسال».', style: TextStyle(fontSize: 12, color: Colors.black87)),
                            const SizedBox(height: 4),
                            const Text('• مناسب للإرسال الفردي (إيصال، ترحيب، تذكير) بدون أي إعدادات خارجية وبدون مخاطر حظر تلقائي.', style: TextStyle(fontSize: 12, color: Colors.black87)),
                            const SizedBox(height: 4),
                            const Text('• لا يرسل تلقائياً أبداً — الإرسال الحقيقي من الخلفية يتطلب Meta Cloud API من البطاقة العلوية.', style: TextStyle(fontSize: 12, color: Colors.black87)),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 20),
          // Right: Anti-Ban & Test Sending
          Expanded(
            flex: 2,
            child: Column(
              children: [
                // Anti-Ban Card
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4)),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.shield_rounded, color: Colors.blue, size: 24),
                          SizedBox(width: 10),
                          Text('نظام الحماية من الحظر (Anti-Ban) 🛡️', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'النظام يطبق فاصلاً زمنياً عشوائياً (من 3 إلى 6 ثوانٍ) بين كل رسالة وأخرى لمحاكاة السلوك البشري الطبيعي، مع تشفير محلي 100% بدون أي سيرفر وسيط.',
                        style: TextStyle(fontSize: 12, color: Colors.grey, height: 1.5),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          const Text('الفاصل الزمني التلقائي:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          Text('${settings.antiBanDelaySeconds} ثوانٍ / رسالة', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Test Message Box
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4)),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.send_rounded, color: Color(0xFF128C7E), size: 22),
                          SizedBox(width: 10),
                          Text('اختبار الإرسال الحي', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _testPhoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'رقم هاتف للتجربة (مثال: 010...)',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _testMsgController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'نص الرسالة',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton.icon(
                        icon: _isSendingTest
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                            : const Icon(Icons.send, size: 16),
                        label: const Text('إرسال تجربة الآن'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF128C7E),
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(42),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: _isSendingTest ? null : _sendTestMessage,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  ),
),
],
),
);
  }

  Widget _buildWaCloudApiCard(CrmSettings settings) {
    final crm = sl<CrmService>();
    final isMeta = settings.waProvider == 'meta_cloud';
    final ready = crm.isMetaCloudConfigured;

    Future<void> save() => _saveWaLink(settings);

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isMeta ? const [Color(0xFF075E54), Color(0xFF128C7E)] : const [Color(0xFF37474F), Color(0xFF546E7A)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 16, offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.cloud_sync_rounded, color: Colors.white, size: 30),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ربط Meta WhatsApp Cloud API (إرسال حقيقي)',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17),
                    ),
                    Text(
                      'السبيل الرسمي الوحيد لإرسال رسائل واتساب تلقائياً بدون فتح النوافذ — عبر واجهة Meta الرسمية.',
                      style: TextStyle(color: Colors.white70, fontSize: 11, height: 1.5),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: ready ? Colors.green.shade400 : Colors.orange.shade300,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  ready ? 'مُعدّ وجاهز ✅' : 'غير مكتمل',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: ready ? Colors.green.shade900 : Colors.orange.shade900),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // اختيار طريقة الإرسال
          const Text('طريقة الإرسال:', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildProviderOption(
                  selected: !isMeta,
                  icon: Icons.chat_bubble_outline_rounded,
                  title: 'فتح محادثة (wa.me)',
                  subtitle: 'لا إعداد مطلوب — يفتح محادثة واتساب بالرسالة جاهزة والموظف يضغط إرسال يدوياً',
                  onTap: () async {
                    await crm.updateSettings(settings.copyWith(waProvider: 'wa_me'));
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildProviderOption(
                  selected: isMeta,
                  icon: Icons.cloud_rounded,
                  title: 'Meta Cloud API (حقيقي)',
                  subtitle: 'إرسال تلقائي حقيقي من الخلفية — رسائل «انتهى اشتراكك» التلقائية تعمل فقط بهذه الطريقة',
                  onTap: () async {
                    await crm.updateSettings(settings.copyWith(waProvider: 'meta_cloud'));
                  },
                ),
              ),
            ],
          ),

          // حقول الربط (تظهر فقط عند اختيار Meta)
          if (isMeta) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _waPhoneIdController,
                    decoration: InputDecoration(
                      labelText: 'Phone Number ID',
                      hintText: 'مثال: 123456789012345',
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    initialValue: _waApiVersion,
                    decoration: InputDecoration(
                      labelText: 'إصدار API',
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    items: const ['v21.0', 'v22.0', 'v23.0']
                        .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                        .toList(),
                    onChanged: (v) => setState(() => _waApiVersion = v ?? 'v21.0'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _waTokenController,
              obscureText: _waTokenHidden,
              maxLines: 1,
              decoration: InputDecoration(
                labelText: 'Access Token (رمز وصول دائم للتطبيق)',
                hintText: 'ضع هنا الـ Permanent Access Token من Meta for Developers',
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                suffixIcon: IconButton(
                  icon: Icon(_waTokenHidden ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                  tooltip: _waTokenHidden ? 'إظهار الرمز' : 'إخفاء الرمز',
                  onPressed: () => setState(() => _waTokenHidden = !_waTokenHidden),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // الإرسال التلقائي + الحد اليومي
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'تفعيل الإرسال التلقائي للتذكيرات (تنبيهات ما قبل الانتهاء + «انتهى اشتراكك»)',
                        style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'اختياري ويعمل فقط بموافقة العميل على استلام الرسائل — وإلا يظل الإرسال يدوياً.',
                        style: TextStyle(color: Colors.white70, fontSize: 10, height: 1.4),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: settings.waAutoSendEnabled,
                  activeThumbColor: Colors.greenAccent,
                  onChanged: (v) => crm.updateSettings(settings.copyWith(waAutoSendEnabled: v)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('الحد اليومي للرسائل التلقائية:', style: TextStyle(color: Colors.white, fontSize: 12)),
                SizedBox(
                  width: 80,
                  child: TextField(
                    controller: _waDailyLimitController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      suffixText: 'رسالة',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                const SizedBox(
                  width: 250,
                  child: Text(
                    'حماية من الحظر: تجاوز الحد يوقف التنبيهات لباقي اليوم.',
                    style: TextStyle(color: Colors.white70, fontSize: 10, height: 1.4),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],

          // أزرار الحفظ والاختبار
          Row(
            children: [
              if (isMeta) ...[
                ElevatedButton.icon(
                  icon: _isSavingWaLink
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.save_rounded, size: 16),
                  label: const Text('حفظ الربط'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orangeAccent,
                    foregroundColor: Colors.black87,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _isSavingWaLink ? null : save,
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  icon: _isTestingWaLink
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.verified_rounded, size: 16),
                  label: const Text('اختبار الإرسال الحقيقي'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF075E54),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _isTestingWaLink ? null : () => _testWaLink(settings),
                ),
              ],
              if (!isMeta)
                const Text(
                  'الوضع اليدوي مفعّل: زر «إرسال» بجانب كل عضو يفتح محادثة واتساب جاهزة — لن يتم أي إرسال حقيقي تلقائي.',
                  style: TextStyle(color: Colors.white70, fontSize: 11),
                ),
            ],
          ),
          const SizedBox(height: 16),

          // توضيح صادق عن طريقة العمل
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white24),
            ),
            child: const Text(
              'كيف أحصل على بيانات الربط؟\n'
              '1) سجّل في Meta for Developers (developers.facebook.com) وأنشئ تطبيقاً (App) جديداً.\n'
              '2) أضف منتج WhatsApp واربط رقم الجيم كرقم أعمال (ويمكن البدء برقم تجريبي).\n'
              '3) من قسم API Setup انسخ: Phone Number ID و Access Token دائم (Permanent) للتطبيق.\n'
              '4) الرسائل النصية تخرج داخل نافذة 24 ساعة بعد تفاعل العميل، أو خارجها عبر قوالب (Templates) معتمدة من Meta.\n\n'
              'ملاحظة صادقة: بدون هذه البيانات لا يستطيع التطبيق إرسال أي رسالة فعلياً؛ في وضع wa.me يفتح فقط محادثة جاهزة يضغط فيها الموظف «إرسال» — ولن يفتح التطبيق عشرات النوافذ تلقائياً أبداً.',
              style: TextStyle(color: Colors.white, fontSize: 10.5, height: 1.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProviderOption({
    required bool selected,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? Colors.orangeAccent : Colors.white24, width: selected ? 2 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: selected ? const Color(0xFF075E54) : Colors.white, size: 22),
            const SizedBox(height: 6),
            Text(
              title,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: selected ? const Color(0xFF075E54) : Colors.white),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(fontSize: 9.5, color: selected ? Colors.black87 : Colors.white70, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }

  // --- Tab 2: Automation Bots & Templates ---
  Widget _buildBotsTab(CrmSettings settings) {
    final crm = sl<CrmService>();

    return ListView(
      children: [
        // Immediate Automation Scan Trigger
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF128C7E), Color(0xFF075E54)],
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF128C7E).withValues(alpha: 0.3),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              final scanTitle = Row(
                children: [
                  const Icon(Icons.radar, color: Colors.white, size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'دورة الفحص والأتمتة الفورية ⚡',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        Text(
                          'فحص وتنبيه المشتركين: ما قبل الانتهاء + انتهى اشتراكهم + استرجاع الغائبين',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              );
              final scanButton = ElevatedButton.icon(
                icon: const Icon(Icons.play_arrow_rounded, color: Color(0xFF075E54)),
                label: const Text('تشغيل دورة الفحص الآن', style: TextStyle(color: Color(0xFF075E54), fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final svc = sl<CrmService>();
                  if (!svc.isBatchSendReady) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text('دورة الفحص التلقائي تتطلب Meta Cloud API (غير مفعل). لكن كل التذكيرات جاهزة في «معالج التذكيرات اليدوية» بالأعلى — ضغطة واحدة لكل مشترك وتُفتح المحادثة ✅'),
                        backgroundColor: Colors.orange,
                        duration: Duration(seconds: 6),
                      ),
                    );
                    return;
                  }
                  final sent = await svc.runDailyAutomationScan();
                  _loadLogs();
                  if (!mounted) return;
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(sent > 0
                          ? 'اكتملت دورة الفحص! تم إرسال $sent رسائل بنجاح 🚀'
                          : 'اكتملت دورة الفحص — لا توجد رسائل جديدة مؤهلة الآن (أو لا يوجد مستحقون).'),
                      backgroundColor: Colors.green,
                      duration: const Duration(seconds: 5),
                    ),
                  );
                },
              );
              if (box.maxWidth < 700) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [scanTitle, const SizedBox(height: 12), scanButton],
                );
              }
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [Expanded(child: scanTitle), scanButton],
              );
            },
          ),
        ),
        const SizedBox(height: 18),

        // معالج التذكيرات اليدوية (wa.me — مجاني 100%)
        _buildManualQueueCard(),
        const SizedBox(height: 18),

        // 1. Welcome Bot
        _buildBotCard(
          title: 'بوت الترحيب بالأعضاء الجدد (Welcome Bot) 🏋️',
          description: 'يتم تشغيله تلقائياً فور تسجيل عضو جديد بالاستقبال، ويرسل له كود عضويته وترحيباً رسمياً.',
          isEnabled: settings.autoWelcomeEnabled,
          previewText: settings.welcomeMessageTemplate,
          onToggle: (val) => crm.updateSettings(settings.copyWith(autoWelcomeEnabled: val)),
          onEdit: () {
            showDialog(
              context: context,
              builder: (_) => EditTemplateDialog(
                title: 'تعديل رسالة الترحيب بالعضو الجديد',
                description: 'سيتم إرسال هذا النص تلقائياً للعضو الجديد فور إضافته',
                initialTemplate: settings.welcomeMessageTemplate,
                availablePlaceholders: const ['اسم_العضو', 'كود_العضو', 'اسم_الجيم', 'هاتف_الجيم'],
                onSave: (newT) => crm.updateSettings(settings.copyWith(welcomeMessageTemplate: newT)),
              ),
            );
          },
        ),
        const SizedBox(height: 14),

        // 2. Receipt Bot
        _buildBotCard(
          title: 'بوت إيصالات الدفع والتجديد الفوري (Receipt Bot) 🧾',
          description: 'يتم تشغيله تلقائياً فور سداد أي اشتراك أو تجديد بالخزينة لتوثيق المبلغ وتفاصيل المعاملة.',
          isEnabled: settings.autoReceiptEnabled,
          previewText: settings.receiptMessageTemplate,
          onToggle: (val) => crm.updateSettings(settings.copyWith(autoReceiptEnabled: val)),
          onEdit: () {
            showDialog(
              context: context,
              builder: (_) => EditTemplateDialog(
                title: 'تعديل رسالة إيصال الدفع الرقمي',
                description: 'يرسل للمشترك فور دفع أو تجديد أي مبلغ',
                initialTemplate: settings.receiptMessageTemplate,
                availablePlaceholders: const ['اسم_العضو', 'المبلغ', 'العملة', 'نوع_المعاملة', 'اسم_الجيم'],
                onSave: (newT) => crm.updateSettings(settings.copyWith(receiptMessageTemplate: newT)),
              ),
            );
          },
        ),
        const SizedBox(height: 14),

        // 3. Renewal Reminder Bot
        _buildBotCard(
          title: 'بوت تنبيهات تجديد الاشتراك الذكي (Renewal Bot) ⏳',
          description: 'يفحص الاشتراكات تلقائياً ويرسل تنبيهاً ودياً قبل انتهاء الاشتراك بـ 3 أيام لحث العضو على التجديد.',
          isEnabled: settings.autoRenewalReminderEnabled,
          previewText: settings.renewalMessageTemplate,
          onToggle: (val) => crm.updateSettings(settings.copyWith(autoRenewalReminderEnabled: val)),
          onEdit: () {
            showDialog(
              context: context,
              builder: (_) => EditTemplateDialog(
                title: 'تعديل رسالة تذكير التجديد',
                description: 'يرسل للأعضاء الذين اقترب موعد انتهاء اشتراكهم',
                initialTemplate: settings.renewalMessageTemplate,
                availablePlaceholders: const ['اسم_العضو', 'الأيام_المتبقية', 'تاريخ_الانتهاء', 'اسم_الجيم'],
                onSave: (newT) => crm.updateSettings(settings.copyWith(renewalMessageTemplate: newT)),
              ),
            );
          },
        ),
        const SizedBox(height: 14),

        // 3b. Expired Subscription Bot — رسالة «انتهى اشتراكك»
        _buildBotCard(
          title: 'بوت انتهاء الاشتراك (Expired Bot) ⏰',
          description: 'يرسل رسالة «انتهى اشتراكك» مرة واحدة فقط لكل مشترك بعد نهاية اشتراكه — ولن تتكرر لنفس الفترة.',
          isEnabled: settings.autoExpiredEnabled,
          previewText: settings.expiredMessageTemplate,
          onToggle: (val) => crm.updateSettings(settings.copyWith(autoExpiredEnabled: val)),
          onEdit: () {
            showDialog(
              context: context,
              builder: (_) => EditTemplateDialog(
                title: 'تعديل رسالة «انتهى اشتراكك»',
                description: 'تُرسل تلقائياً بعد انتهاء الاشتراك مباشرة — للأعضاء بحالة «منتهي» فقط',
                initialTemplate: settings.expiredMessageTemplate,
                availablePlaceholders: const ['اسم_العضو', 'تاريخ_الانتهاء', 'اسم_الجيم', 'هاتف_الجيم'],
                onSave: (newT) => crm.updateSettings(settings.copyWith(expiredMessageTemplate: newT)),
              ),
            );
          },
        ),
        const SizedBox(height: 14),

        // 4. InBody Bot
        _buildBotCard(
          title: 'بوت تقارير InBody والتحول البدني (InBody Bot) 📊',
          description: 'يرسل تقرير قياسات الجسم ومؤشر كتلة الجسم ومعدل الحرق فور تسجيل فحص جديد في ملف المشترك.',
          isEnabled: settings.autoInBodyEnabled,
          previewText: settings.inBodyMessageTemplate,
          onToggle: (val) => crm.updateSettings(settings.copyWith(autoInBodyEnabled: val)),
          onEdit: () {
            showDialog(
              context: context,
              builder: (_) => EditTemplateDialog(
                title: 'تعديل رسالة تقرير InBody',
                description: 'يرسل للمشترك فور حفظ قياساته البدنية',
                initialTemplate: settings.inBodyMessageTemplate,
                availablePlaceholders: const ['اسم_العضو', 'الوزن', 'مؤشر_BMI', 'معدل_الحرق', 'اسم_الجيم'],
                onSave: (newT) => crm.updateSettings(settings.copyWith(inBodyMessageTemplate: newT)),
              ),
            );
          },
        ),
        const SizedBox(height: 14),

        // 5. Win-Back Churn Bot
        _buildBotCard(
          title: 'رادار استعادة المشتركين الغائبين (Win-Back Bot) 🎯',
          description: 'يكتشف الأعضاء الذين انقطعوا عن الحضور لأكثر من 7 أيام ويرسل لهم رسالة تشجيعية للعودة.',
          isEnabled: settings.autoWinBackEnabled,
          previewText: settings.winBackMessageTemplate,
          onToggle: (val) => crm.updateSettings(settings.copyWith(autoWinBackEnabled: val)),
          onEdit: () {
            showDialog(
              context: context,
              builder: (_) => EditTemplateDialog(
                title: 'تعديل رسالة استعادة الغائبين',
                description: 'يرسل تلقائياً للأعضاء المنقطعين عن التمرين',
                initialTemplate: settings.winBackMessageTemplate,
                availablePlaceholders: const ['اسم_العضو', 'أيام_الغياب', 'اسم_الجيم'],
                onSave: (newT) => crm.updateSettings(settings.copyWith(winBackMessageTemplate: newT)),
              ),
            );
          },
        ),
        const SizedBox(height: 14),

        // 6. Owner Nightly Brief Bot
        _buildBotCard(
          title: 'بوت تقرير المالك اليومي المسائي Z-Report 💼',
          description: 'يرسل ملخص إيرادات اليوم وصافي الخزينة وإجمالي الحضور لرقم هاتف صاحب الجيم تلقائياً كل ليلة.',
          isEnabled: settings.ownerDailyReportEnabled,
          previewText: '💼 تقرير الإدارة وخلاصة الخزينة اليومية...',
          extraWidget: Padding(
            padding: const EdgeInsets.only(top: 10.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ownerPhoneController,
                    decoration: const InputDecoration(
                      labelText: 'رقم هاتف صاحب الجيم المستلم للتقرير (واتساب)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  onPressed: () {
                    crm.updateSettings(settings.copyWith(ownerPhoneNumber: _ownerPhoneController.text.trim()));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('تم حفظ رقم هاتف المالك بنجاح!'), backgroundColor: Colors.green),
                    );
                  },
                  child: const Text('حفظ الرقم'),
                ),
              ],
            ),
          ),
          onToggle: (val) => crm.updateSettings(settings.copyWith(ownerDailyReportEnabled: val)),
        ),
      ],
    );
  }

  Future<void> _handleManualSend(ManualReminderItem item) async {
    final crm = sl<CrmService>();
    final ok = await crm.enqueueAndSendMessage(
      recipientName: item.recipientName,
      recipientPhone: item.recipientPhone,
      messageType: item.messageType,
      messageText: item.messageText,
    );
    if (!mounted) return;
    _loadLogs();
    await _loadManualQueue();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? 'تم فتح واتساب لـ ${item.recipientName} — اضغط «إرسال» داخل المحادثة لإتمام الإرسال ✅'
            : 'تعذر فتح واتساب لـ ${item.recipientName} — تأكد أن واتساب مثبت على هذا الجهاز أو أن الرابط لم يُحظر'),
        backgroundColor: ok ? Colors.green : Colors.red,
        duration: const Duration(seconds: 5),
      ),
    );
  }

  Widget _buildManualQueueCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF128C7E).withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.checklist_rounded, color: Color(0xFF128C7E), size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('معالج التذكيرات اليدوية (wa.me — مجاني) 📋', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 2),
                    const Text('كل التذكيرات المستحقة معبأة وجاهزة — ضغطة واحدة لكل مشترك تفتح المحادثة بالرسالة كاملة، وأنت تضغط «إرسال». مجاني 100% بدون ربط أي حسابات.', style: TextStyle(fontSize: 11, color: Colors.grey, height: 1.5)),
                  ],
                ),
              ),
              if (_manualQueue.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: const Color(0xFF128C7E).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                  child: Text('${_manualQueue.length} مستحق ⚡', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF075E54))),
                ),
              IconButton(
                icon: _isLoadingQueue
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.refresh_rounded),
                tooltip: 'تحديث القائمة',
                onPressed: _isLoadingQueue ? null : _loadManualQueue,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_isLoadingQueue)
            const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
          else if (_manualQueue.isEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.green.shade200)),
              child: const Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.green, size: 22),
                  SizedBox(width: 10),
                  Expanded(child: Text('لا توجد تذكيرات مستحقة الآن 🎉 — كل الأعضاء محدّثون.', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold))),
                ],
              ),
            )
          else
            ..._manualQueue.map((item) => _buildQueueItem(item)),
        ],
      ),
    );
  }

  Widget _buildQueueItem(ManualReminderItem item) {
    final MaterialColor chipColor;
    switch (item.messageType) {
      case 'expired': chipColor = Colors.red; break;
      case 'renewal': chipColor = Colors.orange; break;
      default: chipColor = Colors.purple;
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(child: Text(item.recipientName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13), overflow: TextOverflow.ellipsis)),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: chipColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
                          child: Text(item.typeArabic, style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: chipColor.shade800)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text('${item.recipientPhone} • ${item.detail ?? ''}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                  ],
                ),
              ),
              ElevatedButton.icon(
                icon: const Icon(Icons.send_rounded, size: 15),
                label: const Text('افتح في واتساب'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF128C7E),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () => _handleManualSend(item),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.grey.shade200)),
            child: Text(
              item.messageText,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Colors.black87, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBotCard({
    required String title,
    required String description,
    required bool isEnabled,
    required String previewText,
    required Function(bool) onToggle,
    VoidCallback? onEdit,
    Widget? extraWidget,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: isEnabled ? const Color(0xFF128C7E).withValues(alpha: 0.3) : Colors.grey.shade200),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(description, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ),
              Switch(
                value: isEnabled,
                activeThumbColor: const Color(0xFF128C7E),
                activeTrackColor: const Color(0xFF128C7E).withValues(alpha: 0.5),
                onChanged: onToggle,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Text(
              previewText.replaceAll(r'\n', '\n'),
              style: const TextStyle(fontSize: 12, color: Colors.black87, height: 1.4),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (extraWidget != null) extraWidget,
          if (onEdit != null) ...[
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                icon: const Icon(Icons.edit, size: 14),
                label: const Text('تخصيص نص ورسالة البوت'),
                onPressed: onEdit,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // --- Tab 3: Logs ---
  Widget _buildLogsTab() {
    final crm = sl<CrmService>();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  CrmLogStat(label: 'إجمالي الرسائل المؤتمتة:', value: '${_stats['total']} رسالة', color: Colors.blue),
                  const SizedBox(width: 16),
                  CrmLogStat(label: 'رسائل اليوم:', value: '${_stats['today']} رسالة', color: Colors.green),
                ],
              ),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    tooltip: 'تحديث السجل',
                    onPressed: _loadLogs,
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.delete_outline, size: 16),
                    label: const Text('مسح السجل'),
                    onPressed: () async {
                      await sl<CrmService>().clearLogs();
                      _loadLogs();
                    },
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          Expanded(
            child: _isLoadingLogs
                ? const Center(child: CircularProgressIndicator())
                : _logs.isEmpty
                    ? const Center(
                        child: Text('لا توجد رسائل مؤتمتة مسجلة بعد في السجل', style: TextStyle(color: Colors.grey)),
                      )
                    : ListView.separated(
                        itemCount: _logs.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final log = _logs[index];
                          final time = log.sentAt.length > 16 ? log.sentAt.substring(0, 16).replaceAll('T', ' ') : log.sentAt;
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: log.isSent ? Colors.green.shade50 : Colors.red.shade50,
                              child: Icon(
                                log.isSent ? Icons.check_circle : Icons.error,
                                color: log.isSent ? Colors.green : Colors.red,
                                size: 20,
                              ),
                            ),
                            title: Row(
                              children: [
                                Text(log.recipientName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(log.typeArabic, style: const TextStyle(fontSize: 10, color: Colors.blueGrey)),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: log.sendMethod == 'meta_cloud' ? Colors.green.shade50 : Colors.blueGrey.shade50,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: log.sendMethod == 'meta_cloud' ? Colors.green.shade200 : Colors.blueGrey.shade200),
                                  ),
                                  child: Text(
                                    log.methodArabic,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: log.sendMethod == 'meta_cloud' ? Colors.green.shade800 : Colors.blueGrey.shade800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  log.messageText,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                                if (log.errorMessage != null && log.errorMessage!.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      'خطأ: ${log.errorMessage}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 10, color: Colors.red.shade700),
                                    ),
                                  ),
                                if (log.providerMessageId != null && log.providerMessageId!.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      'Meta ID: ${log.providerMessageId}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 9, color: Colors.blueGrey.shade400),
                                    ),
                                  ),
                              ],
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(log.recipientPhone, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                                    Text(time, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                                  ],
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  icon: const Icon(Icons.chat_bubble_outline_rounded, color: Color(0xFF128C7E), size: 20),
                                  tooltip: 'فتح المحادثة في واتساب',
                                  onPressed: () {
                                    crm.sendDirectWhatsApp(
                                      phone: log.recipientPhone,
                                      message: log.messageText,
                                    );
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  // --- Tab 4: Broadcast Campaign ---
  Widget _buildCampaignTab() {
    return SingleChildScrollView(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.campaign, color: Color(0xFF128C7E), size: 28),
                SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('إطلاق حملة تسويقية وعروض جماعية 🚀', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    Text('إرسال عروض وتخفيضات لمجموعة محددة من الأعضاء بالفاصل الزمني الآمن', style: TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),

            const Text('الجمهور المستهدف بالحملة:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: ['الكل', 'النشطين', 'المنتهين', 'الغائبين أكثر من أسبوع'].map((aud) {
                final isSel = _campaignAudience == aud;
                return ChoiceChip(
                  label: Text(aud),
                  selected: isSel,
                  selectedColor: const Color(0xFF128C7E),
                  labelStyle: TextStyle(color: isSel ? Colors.white : Colors.black87, fontWeight: FontWeight.bold),
                  onSelected: (val) {
                    if (val) setState(() => _campaignAudience = aud);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 20),

            TextFormField(
              controller: _campaignMsgController,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'نص الرسالة الترويجية *',
                helperText: 'يمكنك استخدام {اسم_العضو} لإدراج اسم كل مشترك في رسالته',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),

            ListenableBuilder(
              listenable: sl<CrmService>().settingsNotifier,
              builder: (context, _) {
                final ready = sl<CrmService>().isBatchSendReady;
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: ready ? Colors.green.shade50 : Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: ready ? Colors.green.shade200 : Colors.amber.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(ready ? Icons.verified : Icons.info_outline, color: ready ? Colors.green.shade800 : Colors.amber, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          ready
                              ? 'الحملة ستُرسل عبر Meta Cloud API بضغطة «إطلاق» بعد تأكيد عدد المستهدفين، مع فاصل زمني (4 ثوانٍ) بين كل رسالة.'
                              : 'الحملات المجمّعة تتطلب ربط Meta Cloud API من تبويب «محرك الواتساب» — وضع wa.me يفتح محادثة جاهزة لكل عضو يدوياً ولا يصلح لإرسال جماعي.',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: ready ? Colors.green.shade900 : Colors.black87),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 24),

            ElevatedButton.icon(
              icon: const Icon(Icons.rocket_launch),
              label: const Text('إطلاق الحملة التسويقية الآن'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF128C7E),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                final template = _campaignMsgController.text.trim();
                if (template.isEmpty) return;
                final svc = sl<CrmService>();
                if (!svc.isBatchSendReady) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('لا يمكن إطلاق حملة جماعية الآن — الحملات تتطلب ربط Meta Cloud API مكتملاً (تبويب «محرك الواتساب»).'),
                      backgroundColor: Colors.orange,
                      duration: Duration(seconds: 6),
                    ),
                  );
                  return;
                }

                final targetCount = await svc.countCampaignAudience(_campaignAudience);
                if (!mounted) return;

                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('تأكيد إطلاق الحملة 🚀'),
                    content: Text(
                      'سيتم إرسال الرسالة إلى $targetCount مشترك ($_campaignAudience) عبر Meta Cloud API.\n\nالجمهور: $_campaignAudience\nعدد المستهدفين: $targetCount',
                    ),
                    actions: [
                      TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('إلغاء')),
                      FilledButton(
                        onPressed: targetCount == 0 ? null : () => Navigator.of(ctx).pop(true),
                        child: const Text('إطلاق الحملة'),
                      ),
                    ],
                  ),
                );
                if (confirmed != true || !context.mounted) return;

                final sent = await svc.sendBroadcastCampaign(
                  audience: _campaignAudience,
                  template: template,
                );
                _loadLogs();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(sent > 0 ? 'بدأت الحملة! تم إرسال $sent رسائل للمشتركين ($_campaignAudience) 🚀' : 'لم يتم إرسال أي رسالة (راجع السجل للتفاصيل).'),
                    backgroundColor: Colors.green,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

}
