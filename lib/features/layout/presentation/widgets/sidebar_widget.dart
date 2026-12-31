import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/animated_entrance.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/services/licensing_service.dart';
import '../../../auth/presentation/widgets/change_password_dialog.dart';
import '../../../../injection_container.dart';

class SidebarWidget extends StatelessWidget {
  final int selectedIndex;
  final Function(int) onItemSelected;
  final VoidCallback? onLogout;

  const SidebarWidget({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
    this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final authService = sl<AuthService>();
    final user = authService.currentUser;
    final isAdmin = user?.isAdmin ?? false;
    final displayName = user?.displayName ?? 'مدير النظام';
    final roleText = user?.roleText ?? 'مسؤول';

    return Container(
      width: 250,
      decoration: const BoxDecoration(gradient: AppTheme.sidebarGradient),
      child: Column(
        children: [
          _buildLogoArea(),
          Expanded(child: _buildMenu(context, isAdmin)),
          _buildUserProfile(context, displayName, roleText),
        ],
      ),
    );
  }

  Widget _buildLogoArea() {
    final gymProfileService = sl<GymProfileService>();
    return ValueListenableBuilder<GymProfile>(
      valueListenable: gymProfileService.profileNotifier,
      builder: (context, profile, _) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10.0, horizontal: 14.0),
          child: Column(
            children: [
              SizedBox(
                width: 190,
                height: 56,
                child: Image.asset(
                  'assets/images/logo_light.png',
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                profile.gymName,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  letterSpacing: 0.3,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
              if (profile.slogan.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  profile.slogan,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.65),
                    fontSize: 9.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildMenu(BuildContext context, bool isAdmin) {
    final licensingService = sl<LicensingService>();

    return ValueListenableBuilder<LicenseInfo>(
      valueListenable: licensingService.licenseNotifier,
      builder: (context, licenseInfo, _) {
        final isPro = licenseInfo.isPremium;
        var entranceIndex = 0;

        return Scrollbar(
          thumbVisibility: true,
          thickness: 4,
          radius: const Radius.circular(8),
          child: ListView(
            primary: true,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            children: [
              _buildMenuItem(
                0,
                Icons.dashboard_rounded,
                'لوحة التحكم',
                delay: Duration(milliseconds: 60 + entranceIndex++ * 35),
              ),
              const SizedBox(height: 3),
              _buildMenuItem(
                1,
                Icons.people_alt_rounded,
                'الأعضاء',
                delay: Duration(milliseconds: 60 + entranceIndex++ * 35),
              ),
              const SizedBox(height: 3),
              _buildMenuItem(
                2,
                Icons.how_to_reg_rounded,
                'الحضور',
                delay: Duration(milliseconds: 60 + entranceIndex++ * 35),
              ),
              const SizedBox(height: 3),
              _buildMenuItem(
                3,
                Icons.card_membership_rounded,
                'الاشتراكات',
                delay: Duration(milliseconds: 60 + entranceIndex++ * 35),
              ),
              const SizedBox(height: 3),
              _buildMenuItem(
                4,
                Icons.fitness_center_rounded,
                'التدريب الخاص PT',
                isPremiumFeature: true,
                isProUser: isPro,
                delay: Duration(milliseconds: 60 + entranceIndex++ * 35),
              ),
              const SizedBox(height: 3),
              _buildMenuItem(
                5,
                Icons.account_balance_wallet_rounded,
                'المدفوعات',
                delay: Duration(milliseconds: 60 + entranceIndex++ * 35),
              ),
              const SizedBox(height: 3),
              _buildMenuItem(
                6,
                Icons.point_of_sale_rounded,
                'البوفيه والمبيعات POS 🥤',
                isPremiumFeature: true,
                isProUser: isPro,
                delay: Duration(milliseconds: 60 + entranceIndex++ * 35),
              ),
              const SizedBox(height: 3),
              _buildMenuItem(
                7,
                Icons.group_work_rounded,
                'الحصص الجماعية 🏋️‍♂️',
                isPremiumFeature: true,
                isProUser: isPro,
                delay: Duration(milliseconds: 60 + entranceIndex++ * 35),
              ),
              const SizedBox(height: 3),
              _buildMenuItem(
                8,
                Icons.vpn_key_rounded,
                'الخزائن والدواليب 🔑',
                isPremiumFeature: true,
                isProUser: isPro,
                delay: Duration(milliseconds: 60 + entranceIndex++ * 35),
              ),
              if (isAdmin) ...[
                const SizedBox(height: 3),
                _buildMenuItem(
                  9,
                  Icons.analytics_rounded,
                  'التقارير',
                  delay: Duration(milliseconds: 60 + entranceIndex++ * 35),
                ),
                const SizedBox(height: 3),
                _buildMenuItem(
                  10,
                  Icons.auto_graph_rounded,
                  'ذكاء الأعمال BI 🚀',
                  isPremiumFeature: true,
                  isProUser: isPro,
                  delay: Duration(milliseconds: 60 + entranceIndex++ * 35),
                ),
                const SizedBox(height: 3),
                _buildMenuItem(
                  11,
                  Icons.smart_toy_rounded,
                  'الأتمتة و CRM 🤖',
                  isPremiumFeature: true,
                  isProUser: isPro,
                  delay: Duration(milliseconds: 60 + entranceIndex++ * 35),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12.0,
                    vertical: 4.0,
                  ),
                  child: Text(
                    'النظام',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.75),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                _buildMenuItem(
                  12,
                  Icons.apartment_rounded,
                  'الفروع والصالات 🏢',
                  delay: Duration(milliseconds: 60 + entranceIndex++ * 35),
                ),
                const SizedBox(height: 3),
                _buildMenuItem(
                  15,
                  Icons.schedule_rounded,
                  'الورديات والخزينة 🕒',
                  delay: Duration(milliseconds: 60 + entranceIndex++ * 35),
                ),
                const SizedBox(height: 3),
                _buildMenuItem(
                  14,
                  Icons.account_balance_wallet_rounded,
                  'الإدارة المالية والتشغيلية 💼',
                  delay: Duration(milliseconds: 60 + entranceIndex++ * 35),
                ),
                const SizedBox(height: 3),
                _buildMenuItem(
                  13,
                  Icons.settings_rounded,
                  'الإعدادات',
                  delay: Duration(milliseconds: 60 + entranceIndex++ * 35),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildMenuItem(
    int index,
    IconData icon,
    String title, {
    bool isPremiumFeature = false,
    bool isProUser = true,
    Duration delay = Duration.zero,
  }) {
    return AnimatedEntrance(
      delay: delay,
      duration: const Duration(milliseconds: 300),
      offset: const Offset(0, 10),
      beginScale: 0.98,
      child: _SidebarMenuItem(
        icon: icon,
        title: title,
        isSelected: selectedIndex == index,
        isPremiumFeature: isPremiumFeature,
        isProUser: isProUser,
        onTap: () => onItemSelected(index),
      ),
    );
  }

  Widget _buildUserProfile(BuildContext context, String name, String role) {
    // Clean out parentheses, punctuation, and non-letter symbols for pristine initials
    final cleanWords = name
        .replaceAll(RegExp(r'[^\u0600-\u06FFa-zA-Z\s]'), ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();

    String initials = cleanWords.isNotEmpty
        ? cleanWords.map((e) => e[0]).take(2).join('.')
        : 'م';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05)),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: AppTheme.accentColor,
            child: Text(
              initials,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  role,
                  style: TextStyle(color: Colors.grey[400], fontSize: 10.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(
              Icons.lock_reset_rounded,
              color: Colors.amberAccent,
              size: 20,
            ),
            onPressed: () {
              showDialog(
                context: context,
                builder: (_) => const ChangePasswordDialog(),
              );
            },
            tooltip: 'تغيير كلمة المرور',
            // منطقة دوس مريحة 40×40 — كانت 20×20 فتضيع الدوسات.
            padding: const EdgeInsets.all(10),
            constraints:
                const BoxConstraints(minWidth: 40, minHeight: 40),
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.redAccent, size: 20),
            onPressed: onLogout,
            tooltip: 'تسجيل خروج',
            padding: const EdgeInsets.all(10),
            constraints:
                const BoxConstraints(minWidth: 40, minHeight: 40),
          ),
        ],
      ),
    );
  }
}

class _SidebarMenuItem extends StatefulWidget {
  final IconData icon;
  final String title;
  final bool isSelected;
  final bool isPremiumFeature;
  final bool isProUser;
  final VoidCallback onTap;

  const _SidebarMenuItem({
    required this.icon,
    required this.title,
    required this.isSelected,
    required this.isPremiumFeature,
    required this.isProUser,
    required this.onTap,
  });

  @override
  State<_SidebarMenuItem> createState() => _SidebarMenuItemState();
}

class _SidebarMenuItemState extends State<_SidebarMenuItem> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final isSelected = widget.isSelected;
    final showProBadge = widget.isPremiumFeature && !widget.isProUser;
    final textColor = isSelected
        ? AppTheme.primaryColor
        : _hovering
        ? Colors.white
        : Colors.grey[300]!;
    final iconColor = isSelected
        ? AppTheme.accentColor
        : _hovering
        ? Colors.white
        : Colors.grey[400]!;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? AppTheme.backgroundColor
                : _hovering
                ? Colors.white.withValues(alpha: 0.10)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: isSelected
                ? Border.all(
                    color: AppTheme.accentColor.withValues(alpha: 0.25),
                  )
                : Border.all(color: Colors.transparent),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: AppTheme.accentColor.withValues(alpha: 0.28),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              TweenAnimationBuilder<double>(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                tween: Tween<double>(begin: 1, end: isSelected ? 1.08 : 1),
                builder: (context, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: Icon(widget.icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 200),
                  style: TextStyle(
                    color: textColor,
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  ),
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (showProBadge) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                    ),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'PRO 👑',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
