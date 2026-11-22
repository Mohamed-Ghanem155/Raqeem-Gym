import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/services/follow_up_automation_service.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart' as di;

enum CampaignSegment {
  churnRisk,
  expired,
  dayPass,
  absent,
}

class SmartCampaignsDialog extends StatefulWidget {
  final CampaignSegment initialSegment;

  const SmartCampaignsDialog({
    super.key,
    this.initialSegment = CampaignSegment.churnRisk,
  });

  static Future<void> show(BuildContext context, {CampaignSegment initialSegment = CampaignSegment.churnRisk}) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => SmartCampaignsDialog(initialSegment: initialSegment),
    );
  }

  @override
  State<SmartCampaignsDialog> createState() => _SmartCampaignsDialogState();
}

class _SmartCampaignsDialogState extends State<SmartCampaignsDialog> {
  final FollowUpAutomationService _followUpService = di.sl<FollowUpAutomationService>();
  final GymProfileService _profileService = di.sl<GymProfileService>();

  late CampaignSegment _selectedSegment;
  bool _isLoading = true;
  List<Map<String, dynamic>> _audience = [];
  final Set<int> _contactedIds = {};

  late TextEditingController _templateController;

  @override
  void initState() {
    super.initState();
    _selectedSegment = widget.initialSegment;
    _templateController = TextEditingController(text: _getDefaultTemplate(_selectedSegment));
    _loadAudience();
  }

  @override
  void dispose() {
    _templateController.dispose();
    super.dispose();
  }

  String _getDefaultTemplate(CampaignSegment segment) {
    final gym = _profileService.current.gymName;
    switch (segment) {
      case CampaignSegment.churnRisk:
        return 'مرحباً كابتن {الاسم} 🏋️‍♂️\nلاحظنا غيابك الأيام الأخيرة في $gym، وحشتنا وعايزين نطمن عليك! مكانك وتمرينك محفوظ ومستنيينك تنورنا ونكسر أوزان سوا! 💪🔥\n\nتحياتنا، إدارة $gym';
      case CampaignSegment.expired:
        return 'كابتن {الاسم} البطل 🌟\nنود إعلامك بتوفر عرض تجديد حصري خاص بك هذا الأسبوع في $gym! جدد اشتراكك واحصل على استشارة تدريبية مجانية وفحص InBody 💪\n\nتواصل معنا للتجديد، إدارة $gym';
      case CampaignSegment.dayPass:
        return 'أهلاً بك كابتن {الاسم} في $gym 🎟️\nسعدنا بزيارتك السابقة بالتذكرة اليومية! يسعدنا تقديم عرض خاص: اشترك في الباقة الشهرية واخصم قيمة التذكرة اليومية بالكامل من اشتراكك! 🚀🔥\n\nإدارة $gym';
      case CampaignSegment.absent:
        return 'عاش يا كابتن {الاسم} 💪\nوحشتنا فورمتك وتمرينك في $gym! الجيم مستنيك، يلا ترجع وتكمل تحديك الرياضي قبل ما تكسل! 🔥\n\nتحياتنا، فريق $gym';
    }
  }

  Future<void> _loadAudience() async {
    setState(() => _isLoading = true);
    try {
      List<Map<String, dynamic>> results = [];
      switch (_selectedSegment) {
        case CampaignSegment.churnRisk:
        case CampaignSegment.absent:
          results = await _followUpService.getInactiveMembers(absentDays: 7);
          break;
        case CampaignSegment.expired:
          results = await _followUpService.getExpiredMembers(limit: 50);
          break;
        case CampaignSegment.dayPass:
          results = await _followUpService.getDayPassLeads(limit: 50);
          break;
      }
      if (mounted) {
        setState(() {
          _audience = results;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _onSegmentChanged(CampaignSegment segment) {
    setState(() {
      _selectedSegment = segment;
      _templateController.text = _getDefaultTemplate(segment);
    });
    _loadAudience();
  }

  String _buildPersonalizedMessage(Map<String, dynamic> member) {
    final name = (member['name'] as String? ?? 'كابتن').trim();
    final code = (member['code'] as String? ?? '').trim();
    final gym = _profileService.current.gymName;

    return _templateController.text
        .replaceAll('{الاسم}', name)
        .replaceAll('{الكود}', code)
        .replaceAll('{الجيم}', gym);
  }

  Future<void> _sendToMember(Map<String, dynamic> member) async {
    final memberId = member['id'] as int? ?? 0;
    final phone = member['phone'] as String? ?? '';
    final personalizedMsg = _buildPersonalizedMessage(member);

    await _followUpService.sendWhatsApp(rawPhone: phone, message: personalizedMsg);

    setState(() {
      _contactedIds.add(memberId);
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ تم فتح واتساب ونسخ الرسالة المخصصة لـ ${member['name']}'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _copyAllPhonesCsv() {
    final phones = _audience
        .map((m) => (m['phone'] as String? ?? '').trim())
        .where((p) => p.isNotEmpty)
        .toList();

    if (phones.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لا توجد أرقام هواتف مسجلة في هذه الشريحة')),
      );
      return;
    }

    final csv = phones.join('\n');
    Clipboard.setData(ClipboardData(text: csv));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('✅ تم نسخ ${phones.length} رقم هاتف للحافظة بنجاح'),
        backgroundColor: Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      elevation: 12,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780, maxHeight: 720),
        child: Column(
          children: [
            // Gradient Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.indigo.shade800, Colors.deepPurple.shade900],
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
                      color: Colors.white.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.campaign_rounded, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'منصة الحملات التسويقية والاحتفاظ الذكية 📢',
                          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'إطلاق حملات واتساب مخصصة لشرائح العملاء لتعزيز التجديد والمبيعات',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Colors.white70),
                  ),
                ],
              ),
            ),

            // Segment Tabs Row
            Container(
              color: Colors.grey.shade100,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  _buildSegmentChip(CampaignSegment.churnRisk, '🛡️ المعرضون للتسرب'),
                  const SizedBox(width: 8),
                  _buildSegmentChip(CampaignSegment.expired, '⏰ المنتهون هذا الشهر'),
                  const SizedBox(width: 8),
                  _buildSegmentChip(CampaignSegment.dayPass, '🎟️ زوار تذاكر اليومي'),
                  const SizedBox(width: 8),
                  _buildSegmentChip(CampaignSegment.absent, '🏃 المنقطعون عن التمرين'),
                ],
              ),
            ),

            // Content Area
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Template Editor Box
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.indigo.shade100),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Row(
                                children: [
                                  Icon(Icons.edit_note_rounded, color: Colors.indigo, size: 20),
                                  SizedBox(width: 6),
                                  Text(
                                    'نص رسالة الحملة (قابل للتعديل)',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                ],
                              ),
                              Row(
                                children: [
                                  _buildTagButton('{الاسم}'),
                                  const SizedBox(width: 4),
                                  _buildTagButton('{الكود}'),
                                  const SizedBox(width: 4),
                                  _buildTagButton('{الجيم}'),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _templateController,
                            maxLines: 3,
                            style: const TextStyle(fontSize: 12),
                            decoration: InputDecoration(
                              isDense: true,
                              contentPadding: const EdgeInsets.all(10),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(color: Colors.grey.shade300),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Audience Summary Bar
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'الجمهور المستهدف: ${_audience.length} عميل (${_contactedIds.length} تم التواصل)',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        TextButton.icon(
                          onPressed: _audience.isEmpty ? null : _copyAllPhonesCsv,
                          icon: const Icon(Icons.copy_all_rounded, size: 16),
                          label: const Text('نسخ كل الأرقام (CSV)'),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    // Audience List
                    Expanded(
                      child: _isLoading
                          ? const Center(child: CircularProgressIndicator())
                          : _audience.isEmpty
                              ? Container(
                                  padding: const EdgeInsets.all(24),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade50,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Center(
                                    child: Text('لا يوجد أعضاء في هذه الشريحة حالياً.'),
                                  ),
                                )
                              : ListView.separated(
                                  itemCount: _audience.length,
                                  separatorBuilder: (_, __) => const Divider(height: 1),
                                  itemBuilder: (context, index) {
                                    final member = _audience[index];
                                    final id = member['id'] as int? ?? 0;
                                    final name = member['name'] as String? ?? 'عضو';
                                    final phone = member['phone'] as String? ?? '';
                                    final isContacted = _contactedIds.contains(id);

                                    return ListTile(
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      leading: CircleAvatar(
                                        backgroundColor: isContacted ? Colors.green.shade100 : Colors.indigo.shade50,
                                        child: Icon(
                                          isContacted ? Icons.check_rounded : Icons.person_rounded,
                                          color: isContacted ? Colors.green.shade800 : Colors.indigo.shade700,
                                        ),
                                      ),
                                      title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                      subtitle: Text(
                                        phone.isEmpty ? 'لا يوجد رقم هاتف' : phone,
                                        style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
                                      ),
                                      trailing: ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: isContacted ? Colors.grey.shade200 : Colors.green.shade600,
                                          foregroundColor: isContacted ? Colors.black87 : Colors.white,
                                          elevation: isContacted ? 0 : 2,
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        ),
                                        icon: Icon(
                                          isContacted ? Icons.done_all_rounded : Icons.send_rounded,
                                          size: 14,
                                          color: isContacted ? Colors.green : Colors.white,
                                        ),
                                        label: Text(
                                          isContacted ? 'تم الإرسال' : 'إرسال وتجهيز',
                                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                        ),
                                        onPressed: phone.isEmpty ? null : () => _sendToMember(member),
                                      ),
                                    );
                                  },
                                ),
                    ),
                  ],
                ),
              ),
            ),

            // Dialog Footer
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('إغلاق'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSegmentChip(CampaignSegment segment, String label) {
    final isSelected = _selectedSegment == segment;
    return ChoiceChip(
      label: Text(label, style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) _onSegmentChanged(segment);
      },
      selectedColor: Colors.indigo.shade100,
      backgroundColor: Colors.white,
      side: BorderSide(color: isSelected ? Colors.indigo : Colors.grey.shade300),
    );
  }

  Widget _buildTagButton(String tag) {
    return InkWell(
      onTap: () {
        final current = _templateController.text;
        _templateController.text = '$current $tag';
      },
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.indigo.shade50,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: Colors.indigo.shade200),
        ),
        child: Text(
          tag,
          style: TextStyle(color: Colors.indigo.shade800, fontSize: 10, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
