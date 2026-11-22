import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../core/utils/platform_utils.dart';

class PinKeypadWidget extends StatelessWidget {
  final ValueChanged<String> onDigit;
  final VoidCallback onClear;
  final VoidCallback onBackspace;
  final bool isEnabled;

  const PinKeypadWidget({
    super.key,
    required this.onDigit,
    required this.onClear,
    required this.onBackspace,
    this.isEnabled = true,
  });

  Widget _buildKeypadButton(String digit, {bool isMobile = false}) {
    return _KeypadCell(
      label: digit,
      textColor: Colors.white,
      onTap: isEnabled ? () => onDigit(digit) : null,
      isMobile: isMobile,
    );
  }

  Widget _buildActionButton(
    String label,
    VoidCallback? onTap, {
    required Color color,
    bool isMobile = false,
  }) {
    return _KeypadCell(
      label: label,
      textColor: color,
      onTap: isEnabled ? onTap : null,
      isMobile: isMobile,
    );
  }

  Widget _buildKeypadRow(List<String> digits, {bool isMobile = false}) {
    if (isMobile) {
      return Row(
        children: [
          for (int i = 0; i < digits.length; i++) ...[
            if (i > 0) SizedBox(width: 8.w),
            Expanded(child: _buildKeypadButton(digits[i], isMobile: true)),
          ],
        ],
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: digits
          .map((d) => _buildKeypadButton(d, isMobile: false))
          .toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = PlatformUtils.isMobile;
    // على الموبايل: الكيبورد يتمدد مع الشاشة، الديسكتوب حجم ثابت
    final keypadWidth = isMobile ? double.infinity : 226.0;
    final rowGap = isMobile ? 10.h : 10.0;

    return SizedBox(
      width: keypadWidth,
      child: Column(
        children: [
          _buildKeypadRow(['1', '2', '3'], isMobile: isMobile),
          SizedBox(height: rowGap),
          _buildKeypadRow(['4', '5', '6'], isMobile: isMobile),
          SizedBox(height: rowGap),
          _buildKeypadRow(['7', '8', '9'], isMobile: isMobile),
          SizedBox(height: isMobile ? 8.h : 8),
          isMobile
              ? Row(
                  children: [
                    Expanded(
                      child: _buildActionButton(
                        'C',
                        onClear,
                        color: Colors.redAccent,
                        isMobile: true,
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Expanded(child: _buildKeypadButton('0', isMobile: true)),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: _buildActionButton(
                        '⌫',
                        onBackspace,
                        color: Colors.amberAccent,
                        isMobile: true,
                      ),
                    ),
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildActionButton(
                      'C',
                      onClear,
                      color: Colors.redAccent,
                      isMobile: false,
                    ),
                    _buildKeypadButton('0', isMobile: false),
                    _buildActionButton(
                      '⌫',
                      onBackspace,
                      color: Colors.amberAccent,
                      isMobile: false,
                    ),
                  ],
                ),
        ],
      ),
    );
  }
}

class _KeypadCell extends StatefulWidget {
  final String label;
  final Color textColor;
  final VoidCallback? onTap;
  final bool isMobile;

  const _KeypadCell({
    required this.label,
    required this.textColor,
    this.onTap,
    this.isMobile = false,
  });

  @override
  State<_KeypadCell> createState() => _KeypadCellState();
}

class _KeypadCellState extends State<_KeypadCell> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    // على الموبايل: الخلية تأخذ عرض الـ Expanded المتاح، على الديسكتوب عرض ثابت 62
    final cellWidth  = widget.isMobile ? null : 62.0;
    final cellHeight = widget.isMobile ? 52.h : 44.0;
    final fontSize   = widget.isMobile ? 20.sp : 18.0;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit:  (_) => setState(() => _isHovered = false),
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          width: cellWidth,
          height: cellHeight,
          decoration: BoxDecoration(
            color: _isHovered
                ? const Color(0xFF1E293B)
                : const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _isHovered
                  ? Colors.white.withValues(alpha: 0.2)
                  : Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: Center(
            child: Text(
              widget.label,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.bold,
                color: widget.textColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
