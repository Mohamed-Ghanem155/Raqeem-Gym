import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class CustomCardWidget extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool enableHover;

  const CustomCardWidget({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24.0),
    this.enableHover = true,
  });

  @override
  State<CustomCardWidget> createState() => _CustomCardWidgetState();
}

class _CustomCardWidgetState extends State<CustomCardWidget> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final hovering = widget.enableHover && _hovering;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, hovering ? -2 : 0, 0),
        transformAlignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: hovering ? 0.08 : 0.04),
              blurRadius: hovering ? 30 : 24,
              offset: Offset(0, hovering ? 10 : 4),
            ),
          ],
        ),
        child: Material(
          color: AppTheme.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: widget.padding,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
