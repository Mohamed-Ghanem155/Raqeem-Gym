import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gym/core/theme/app_theme.dart';
import 'package:gym/core/utils/platform_utils.dart';
import 'package:gym/core/widgets/custom_card_widget.dart';

class QuickActionsWidget extends StatelessWidget {
  final VoidCallback onNewMember;
  final VoidCallback onRegisterAttendance;
  final VoidCallback onPaySubscription;
  final VoidCallback onDayPass;
  final VoidCallback? onMorningBrief;
  final VoidCallback? onCampaigns;

  const QuickActionsWidget({
    super.key,
    required this.onNewMember,
    required this.onRegisterAttendance,
    required this.onPaySubscription,
    required this.onDayPass,
    this.onMorningBrief,
    this.onCampaigns,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = PlatformUtils.isMobile;

    return CustomCardWidget(
      padding: EdgeInsets.all(isMobile ? 12.w : 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final title = Text(
                'إجراءات سريعة',
                style: TextStyle(
                  fontSize: isMobile ? 14.5.sp : 16,
                  fontWeight: FontWeight.bold,
                ),
              );

              final extras = <Widget>[
                if (onCampaigns != null)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.indigo.shade800,
                      backgroundColor: Colors.indigo.shade50,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.campaign_rounded, size: 16, color: Colors.indigo),
                    label: const Text('حملة ذكية 📢', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    onPressed: onCampaigns,
                  ),
                if (onMorningBrief != null)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.amber.shade900,
                      backgroundColor: Colors.amber.shade50,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.wb_sunny_rounded, size: 16, color: Colors.amber),
                    label: const Text('الملخص الصباحي ☀️', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    onPressed: onMorningBrief,
                  ),
              ];

              // موبايل: العنوان فوق والأزرار تحته بدل ما يتزاحموا
              if (constraints.maxWidth < 560) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    title,
                    if (extras.isNotEmpty) const SizedBox(height: 6),
                    if (extras.isNotEmpty)
                      Wrap(spacing: 8, runSpacing: 6, children: extras),
                  ],
                );
              }

              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  title,
                  Row(children: extras),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final buttons = [
                _buildActionBtn(
                  context,
                  icon: Icons.person_add_rounded,
                  label: 'عضو جديد',
                  color: AppTheme.accentColor,
                  onTap: onNewMember,
                ),
                _buildActionBtn(
                  context,
                  icon: Icons.fingerprint_rounded,
                  label: 'تسجيل حضور',
                  color: AppTheme.secondaryColor,
                  onTap: onRegisterAttendance,
                ),
                _buildActionBtn(
                  context,
                  icon: Icons.confirmation_number_rounded,
                  label: 'دخول يومي',
                  color: Colors.deepPurple,
                  onTap: onDayPass,
                ),
                _buildActionBtn(
                  context,
                  icon: Icons.payment_rounded,
                  label: 'دفع اشتراك',
                  color: Colors.amber.shade700,
                  onTap: onPaySubscription,
                ),
              ];

              // موبايل: كارتين في الصف
              if (constraints.maxWidth < 560) {
                final buttonWidth = (constraints.maxWidth - 10) / 2;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final b in buttons) SizedBox(width: buttonWidth, child: b),
                  ],
                );
              }

              return Row(
                children: [
                  for (var i = 0; i < buttons.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(child: buttons[i]),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildActionBtn(BuildContext context, {required IconData icon, required String label, required Color color, required VoidCallback onTap}) {
    return _QuickActionButton(icon: icon, label: label, color: color, onTap: onTap);
  }
}

class _QuickActionButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  State<_QuickActionButton> createState() => _QuickActionButtonState();
}

class _QuickActionButtonState extends State<_QuickActionButton> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final isMobile = PlatformUtils.isMobile;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(isMobile ? 14.r : 16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(0, _hovering ? -3 : 0, 0),
          transformAlignment: Alignment.center,
          padding: EdgeInsets.symmetric(vertical: isMobile ? 12.h : 16),
          decoration: BoxDecoration(
            border: Border.all(
              color: widget.color.withValues(alpha: _hovering ? 0.65 : 0.3),
              width: 1.5,
            ),
            borderRadius: BorderRadius.circular(isMobile ? 14.r : 16),
            color: widget.color.withValues(alpha: _hovering ? 0.12 : 0.05),
            boxShadow: _hovering
                ? [
                    BoxShadow(
                      color: widget.color.withValues(alpha: 0.18),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: Column(
            children: [
              TweenAnimationBuilder<double>(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                tween: Tween<double>(begin: 1, end: _hovering ? 1.12 : 1),
                builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
                child: Icon(widget.icon, color: widget.color, size: isMobile ? 24.r : 28),
              ),
              SizedBox(height: isMobile ? 6.h : 8),
              Text(
                widget.label,
                style: TextStyle(
                  color: widget.color,
                  fontWeight: FontWeight.bold,
                  fontSize: isMobile ? 12.sp : 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

