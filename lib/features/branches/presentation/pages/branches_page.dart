import 'package:flutter/material.dart';
import '../../../../core/widgets/custom_header_widget.dart';
import '../widgets/branches_and_halls_card.dart';

/// صفحة مستقلة لإدارة الفروع والصالات (منقولة من الإعدادات).
class BranchesPage extends StatelessWidget {
  const BranchesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CustomHeaderWidget(
            title: 'إدارة الفروع والصالات',
            subtitle: 'تحديد الفروع والصالات المتاحة للحصص والخزائن ومنع تعارض الحجوزات',
          ),
          const SizedBox(height: 24),
          const BranchesAndHallsCard(),
        ],
      ),
    );
  }
}
