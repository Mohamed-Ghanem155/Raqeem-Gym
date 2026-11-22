import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

class LoginWindowCaptionBar extends StatelessWidget {
  final bool isMaximized;

  const LoginWindowCaptionBar({
    super.key,
    required this.isMaximized,
  });

  Widget _buildWindowButton(
    IconData icon,
    VoidCallback onPressed, {
    Color? hoverColor,
    required String tooltip,
  }) {
    return _WindowCaptionButton(
      icon: icon,
      onPressed: onPressed,
      hoverColor: hoverColor,
      tooltip: tooltip,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        height: 32,
        child: Row(
          children: [
            Expanded(child: DragToMoveArea(child: Container(color: Colors.transparent))),
            _buildWindowButton(
              Icons.remove_rounded,
              () => windowManager.minimize(),
              tooltip: 'تصغير',
            ),
            _buildWindowButton(
              isMaximized ? Icons.filter_none_rounded : Icons.crop_square_rounded,
              () async {
                if (await windowManager.isMaximized()) {
                  await windowManager.unmaximize();
                } else {
                  await windowManager.maximize();
                }
              },
              tooltip: isMaximized ? 'استعادة لأسفل' : 'تكبير',
            ),
            _buildWindowButton(
              Icons.close_rounded,
              () => windowManager.close(),
              hoverColor: Colors.red,
              tooltip: 'إغلاق',
            ),
          ],
        ),
      ),
    );
  }
}

class _WindowCaptionButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback onPressed;
  final Color? hoverColor;
  final String tooltip;

  const _WindowCaptionButton({
    required this.icon,
    required this.onPressed,
    this.hoverColor,
    required this.tooltip,
  });

  @override
  State<_WindowCaptionButton> createState() => _WindowCaptionButtonState();
}

class _WindowCaptionButtonState extends State<_WindowCaptionButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final defaultHover = Colors.white.withValues(alpha: 0.08);
    final bg = _isHovered ? (widget.hoverColor ?? defaultHover) : Colors.transparent;
    final fg = _isHovered && widget.hoverColor == Colors.red ? Colors.white : Colors.white70;

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: widget.onPressed,
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: 46,
            height: 32,
            color: bg,
            alignment: Alignment.center,
            child: Icon(widget.icon, size: 16, color: fg),
          ),
        ),
      ),
    );
  }
}
