import 'package:flutter/material.dart';
import '../../../../core/widgets/custom_header_widget.dart';

class SubscriptionsHeaderWidget extends StatelessWidget {
  const SubscriptionsHeaderWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return const CustomHeaderWidget(
      title: 'الاشتراكات الحالية',
      subtitle: 'متابعة وتجديد اشتراكات الأعضاء',
    );
  }
}
