import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import 'package:gym/core/utils/platform_utils.dart';

class EditTemplateDialog extends StatefulWidget {
  final String title;
  final String description;
  final String initialTemplate;
  final List<String> availablePlaceholders;
  final Function(String) onSave;

  const EditTemplateDialog({
    super.key,
    required this.title,
    required this.description,
    required this.initialTemplate,
    required this.availablePlaceholders,
    required this.onSave,
  });

  @override
  State<EditTemplateDialog> createState() => _EditTemplateDialogState();
}

class _EditTemplateDialogState extends State<EditTemplateDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialTemplate.replaceAll(r'\n', '\n'));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _insertPlaceholder(String placeholder) {
    final text = _controller.text;
    final selection = _controller.selection;
    final newText = text.replaceRange(
      selection.start >= 0 ? selection.start : text.length,
      selection.end >= 0 ? selection.end : text.length,
      '{$placeholder}',
    );
    _controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(
        offset: (selection.start >= 0 ? selection.start : text.length) + placeholder.length + 2,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 580),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.accentColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.edit_note, color: AppTheme.accentColor, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      Text(widget.description, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Placeholders helper chips
            const Text(
              'المتغيرات المتاحة (اضغط لإدراج المتغير في موضع المؤشر):',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.textLightColor),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: widget.availablePlaceholders.map((p) {
                return ActionChip(
                  label: Text('{$p}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  backgroundColor: AppTheme.accentColor.withValues(alpha: 0.08),
                  side: BorderSide(color: AppTheme.accentColor.withValues(alpha: 0.3)),
                  onPressed: () => _insertPlaceholder(p),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            // Text editor
            TextFormField(
              controller: _controller,
              maxLines: 7,
              decoration: const InputDecoration(
                labelText: 'نص الرسالة المؤتمتة',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 20),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('إلغاء'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      widget.onSave(_controller.text.trim());
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accentColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('حفظ التعديلات'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
