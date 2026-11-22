import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../theme/app_theme.dart';
import '../utils/platform_utils.dart';

class CustomHeaderWidget extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget>? actions;

  const CustomHeaderWidget({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.actions,
  });

  List<Widget> _resolveActions() {
    if (actions != null && actions!.isNotEmpty) {
      return actions!;
    }
    if (trailing == null) return [];
    if (trailing is Row) {
      final row = trailing as Row;
      return row.children
          .where((w) => !(w is SizedBox && w.child == null))
          .toList();
    }
    return [trailing!];
  }

  @override
  Widget build(BuildContext context) {
    final actionList = _resolveActions();

    return LayoutBuilder(
      builder: (context, constraints) {
        final hasActions = actionList.isNotEmpty;

        if (!hasActions) {
          return _buildTitleColumn();
        }

        // On screen widths < 980px (laptops, scaled displays, or windowed mode):
        // Stack the title and action buttons vertically with Wrap.
        // This guarantees: ZERO horizontal scrolling, ZERO clipping, and 100% visibility of all buttons!
        final isCompact = constraints.maxWidth < 980;

        if (isCompact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildTitleColumn(),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.start,
                children: actionList,
              ),
            ],
          );
        }

        // On wide screens (>= 980px):
        // Display Title on right (RTL), Action buttons on left with Wrap.
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: _buildTitleColumn(),
            ),
            const SizedBox(width: 16),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.65),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.end,
                children: actionList,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTitleColumn() {
    final isMobile = PlatformUtils.isMobile;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: isMobile ? 18.sp : 22,
            fontWeight: FontWeight.bold,
            color: AppTheme.primaryColor,
          ),
        ),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          SizedBox(height: isMobile ? 2.h : 4),
          Text(
            subtitle!,
            style: TextStyle(
              fontSize: isMobile ? 11.5.sp : 13,
              color: Colors.grey,
              height: 1.3,
            ),
          ),
        ],
      ],
    );
  }
}
