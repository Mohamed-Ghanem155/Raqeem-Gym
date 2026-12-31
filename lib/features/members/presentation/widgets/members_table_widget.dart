import 'package:flutter/material.dart';
import '../../domain/entities/member.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../injection_container.dart';
import 'member_card_dialog.dart';

class MembersTableWidget extends StatelessWidget {
  final List<Member> members;
  final Function(Member) onDelete;
  final Function(Member) onEdit;
  final Function(Member)? onViewProfile;

  const MembersTableWidget({
    super.key,
    required this.members,
    required this.onDelete,
    required this.onEdit,
    this.onViewProfile,
  });

  @override
  Widget build(BuildContext context) {
    if (members.isEmpty) {
      return CustomCardWidget(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(48.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.group_off_rounded, size: 80, color: Colors.grey[300]),
                const SizedBox(height: 16),
                Text(
                  'لا يوجد أعضاء في هذا الفلتر',
                  style: TextStyle(fontSize: 18, color: AppTheme.textLightColor, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return CustomCardWidget(
      padding: EdgeInsets.zero,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              // مسافات أضيق حتى يظهر عمود «إجراءات» كاملًا عند 1280×720
              // (المحتوى بعد السايدبار ≈ 940) بدل ما يتقص بره الشاشة.
              columnSpacing: 8,
              horizontalMargin: 8,
              columns: const [
                DataColumn(label: _HeaderLabel('كود')),
                DataColumn(label: _HeaderLabel('اسم العضو')),
                DataColumn(label: _HeaderLabel('رقم الهاتف')),
                DataColumn(label: _HeaderLabel('النظام / القياسات')),
                DataColumn(label: _HeaderLabel('تاريخ الانتهاء')),
                DataColumn(label: _HeaderLabel('الحالة')),
                DataColumn(label: _HeaderLabel('إجراءات')),
              ],
              rows: members.map((member) => _buildDataRow(context, member)).toList(),
            ),
          ),
        ],
      ),
    );
  }

  DataRow _buildDataRow(BuildContext context, Member member) {
    Color statusColor;
    Color statusTextColor;
    if (member.status == 'نشط') {
      statusColor = AppTheme.secondaryColor;
      // لون نص داكن مضمون التباين مع الخلفية الملوّنة (نسبة تباين >= 4.5:1)
      statusTextColor = Colors.teal.shade800;
    } else if (member.status == 'مجمد') {
      statusColor = Colors.cyan.shade800;
      statusTextColor = Colors.cyan.shade900;
    } else {
      statusColor = Colors.red;
      statusTextColor = Colors.red.shade700;
    }
    
    String measurementsText = '';
    if (member.trainingProgram != null && member.trainingProgram!.isNotEmpty) {
      measurementsText = member.trainingProgram!;
    }
    if (member.weight != null || member.height != null) {
      if (measurementsText.isNotEmpty) measurementsText += ' | ';
      measurementsText += '${member.weight ?? '-'}kg / ${member.height ?? '-'}cm';
    }
    if (measurementsText.isEmpty) measurementsText = 'غير محدد';
    
    return DataRow(
      cells: [
        DataCell(Text(member.code?.isNotEmpty == true ? member.code! : (member.id?.toString() ?? '-'), style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textLightColor))),
        DataCell(
          InkWell(
            onTap: () => onViewProfile?.call(member),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: AppTheme.accentColor.withValues(alpha: 0.1),
                  child: Text(member.name.isNotEmpty ? member.name.substring(0, 1) : '?', style: const TextStyle(color: AppTheme.accentColor, fontWeight: FontWeight.bold, fontSize: 12)),
                ),
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 90),
                  child: Text(
                    member.name,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppTheme.accentColor,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ],
            ),
          )
        ),
        DataCell(Text(member.phone ?? '-')),
        DataCell(
          Tooltip(
            message: member.notes ?? 'لا توجد ملاحظات',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (member.notes != null && member.notes!.isNotEmpty) 
                  const Icon(Icons.info_outline, size: 16, color: Colors.blue),
                if (member.notes != null && member.notes!.isNotEmpty) 
                  const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 85),
                  child: Text(
                    measurementsText,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.black87),
                  ),
                ),
              ],
            ),
          )
        ),
        DataCell(Text(member.endDate)),
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              member.status,
              style: TextStyle(color: statusTextColor, fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
        ),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                label: 'بطاقة العضوية الرقمية',
                button: true,
                child: IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.all(4),
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  icon: const Icon(Icons.badge_outlined, size: 20, color: Colors.deepPurple),
                  tooltip: 'بطاقة العضوية الرقمية',
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (_) => MemberCardDialog(member: member),
                    );
                  },
                ),
              ),
              Semantics(
                label: 'تعديل بيانات العضو',
                button: true,
                child: IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.all(4),
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  icon: Icon(Icons.edit, size: 20, color: Colors.blue.shade700),
                  tooltip: 'تعديل بيانات العضو',
                  onPressed: () => onEdit(member),
                ),
              ),
              // حذف العضو من صلاحية المدير فقط (موظف الاستقبال بدون حذف)
              if (sl<AuthService>().currentUser?.canDeleteMembers ?? false)
                Semantics(
                  label: 'حذف العضو',
                  button: true,
                  child: IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.all(4),
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    icon: Icon(Icons.delete, size: 20, color: Colors.red.shade700),
                    tooltip: 'حذف العضو',
                    onPressed: () => member.id != null ? onDelete(member) : null,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// عنوان عمود بعرض مقيّد حتى لا يوسّع الجدول ويقصّ «إجراءات» عند 1280.
class _HeaderLabel extends StatelessWidget {
  final String text;
  const _HeaderLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 110),
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
