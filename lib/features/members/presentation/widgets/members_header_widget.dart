import 'package:flutter/material.dart';
import '../../../../core/widgets/custom_header_widget.dart';
import '../../../../core/widgets/custom_button_widget.dart';

class MembersHeaderWidget extends StatelessWidget {
  final VoidCallback onAddPressed;
  final VoidCallback? onLedgerTransferPressed;
  final VoidCallback? onExportPressed;
  final VoidCallback? onExportPdfPressed;
  final int memberCount;

  const MembersHeaderWidget({
    super.key,
    required this.onAddPressed,
    this.onLedgerTransferPressed,
    this.onExportPressed,
    this.onExportPdfPressed,
    this.memberCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    return CustomHeaderWidget(
      title: 'الأعضاء ($memberCount)',
      subtitle: 'إدارة وتتبع جميع أعضاء الجيم والاشتراكات',
      actions: [
        if (onExportPdfPressed != null)
          ElevatedButton.icon(
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
            label: const Text(
              'تصدير PDF',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black87,
              side: BorderSide(color: Colors.grey.shade300),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: onExportPdfPressed,
          ),
        if (onExportPressed != null)
          ElevatedButton.icon(
            icon: const Icon(Icons.file_download_outlined, size: 17),
            label: const Text(
              'تصدير Excel/CSV',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black87,
              side: BorderSide(color: Colors.grey.shade300),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: onExportPressed,
          ),
        if (onLedgerTransferPressed != null)
          ElevatedButton.icon(
            icon: const Icon(Icons.menu_book_outlined, size: 17),
            label: const Text(
              'نقل من دفتر',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black87,
              side: BorderSide(color: Colors.grey.shade300),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: onLedgerTransferPressed,
          ),
        CustomButtonWidget(
          text: 'إضافة عضو جديد',
          icon: Icons.person_add_rounded,
          onPressed: onAddPressed,
        ),
      ],
    );
  }
}
