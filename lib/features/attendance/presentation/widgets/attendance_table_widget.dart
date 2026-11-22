import 'package:flutter/material.dart';
import '../../domain/entities/attendance_record.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../../../core/theme/app_theme.dart';

class AttendanceTableWidget extends StatelessWidget {
  final List<AttendanceRecord> records;
  final Function(int)? onDelete;

  const AttendanceTableWidget({super.key, required this.records, this.onDelete});

  @override
  Widget build(BuildContext context) {
    if (records.isEmpty) {
      return const CustomCardWidget(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(32.0),
            child: Text('لم يتم تسجيل أي حضور اليوم'),
          ),
        ),
      );
    }

    return CustomCardWidget(
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: DataTable(
              headingRowColor: WidgetStateProperty.resolveWith((states) => Colors.grey[50]),
              columns: const [
                DataColumn(label: Text('كود العضو', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('اسم العضو', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('حالة الاشتراك', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('التاريخ', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('وقت الحضور', style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(label: Text('إجراءات', style: TextStyle(fontWeight: FontWeight.bold))),
              ],
              rows: records.map((record) => _buildDataRow(context, record)).toList(),
            ),
        ),
      ),
    );
  }

  DataRow _buildDataRow(BuildContext context, AttendanceRecord record) {
    final isDayPass = record.memberCode?.startsWith('PASS-') == true;
    final isExpired = !isDayPass && record.memberStatus == 'منتهي';

    Color statusBgColor;
    Color statusTextColor;
    String statusLabel;

    if (isDayPass) {
      statusBgColor = Colors.deepPurple.withValues(alpha: 0.12);
      statusTextColor = Colors.deepPurple.shade800;
      statusLabel = 'دخول يومي 🎟️';
    } else if (isExpired) {
      statusBgColor = Colors.red.withValues(alpha: 0.1);
      statusTextColor = Colors.red.shade700;
      statusLabel = 'منتهي';
    } else {
      statusBgColor = Colors.green.withValues(alpha: 0.1);
      statusTextColor = Colors.green.shade800;
      statusLabel = record.memberStatus ?? 'نشط';
    }

    return DataRow(
      cells: [
        DataCell(
          Text(
            record.memberCode?.isNotEmpty == true ? record.memberCode! : record.memberId.toString(),
            style: TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textLightColor),
          ),
        ),
        DataCell(
          Text(
            record.memberName,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: statusBgColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              statusLabel,
              style: TextStyle(
                color: statusTextColor,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        ),
        DataCell(Text(record.date)),
        DataCell(Text(record.time, style: TextStyle(color: Colors.green.shade700, fontWeight: FontWeight.bold))),
        DataCell(
          Semantics(
            label: 'حذف تسجيل الحضور',
            button: true,
            child: IconButton(
              icon: Icon(Icons.delete_outline, color: Colors.red.shade700, size: 20),
              tooltip: 'حذف تسجيل الحضور',
              onPressed: () {
                if (onDelete != null && record.id != null) {
                  showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('تأكيد حذف الحضور'),
                      content: Text('هل أنت متأكد من حذف تسجيل حضور العضو "${record.memberName}"؟'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('إلغاء'),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            Navigator.pop(ctx);
                            onDelete!(record.id!);
                          },
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700),
                          child: const Text('حذف', style: TextStyle(color: Colors.white)),
                        ),
                      ],
                    ),
                  );
                }
              },
            ),
          ),
        ),
      ],
    );
  }
}
