import 'package:flutter/material.dart';
import '../../domain/entities/trainer.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../../../core/theme/app_theme.dart';
import 'package:gym/core/utils/external_launcher.dart';

class TrainersListWidget extends StatelessWidget {
  final List<Trainer> trainers;
  final Function(int) onDeleteTrainer;

  const TrainersListWidget({
    super.key,
    required this.trainers,
    required this.onDeleteTrainer,
  });

  void _openWhatsApp(String phone) async {
    var clean = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (clean.startsWith('0')) {
      clean = '2$clean';
    } else if (!clean.startsWith('2')) {
      clean = '2$clean';
    }

    final url = 'https://wa.me/$clean';
    await ExternalLauncher.openUrl(url);
  }

  @override
  Widget build(BuildContext context) {
    if (trainers.isEmpty) {
      return const CustomCardWidget(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: Center(
            child: Text('لا يوجد مدربين مسجلين', style: TextStyle(color: AppTheme.textLightColor)),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 900 ? 3 : (constraints.maxWidth > 600 ? 2 : 1);

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            mainAxisExtent: 190,
          ),
          itemCount: trainers.length,
          itemBuilder: (context, index) {
            final trainer = trainers[index];
            final commissionPct = (trainer.commissionRate * 100).round();

            return CustomCardWidget(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: AppTheme.accentColor.withValues(alpha: 0.1),
                        child: Text(
                          trainer.name.isNotEmpty ? trainer.name[0] : 'C',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppTheme.accentColor),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              trainer.name,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              trainer.specialty ?? 'مدرب لياقة بدنية',
                              style: const TextStyle(fontSize: 12, color: AppTheme.textLightColor),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Semantics(
                        label: 'حذف المدرب',
                        button: true,
                        child: IconButton(
                          icon: Icon(Icons.delete_outline, color: Colors.red.shade700, size: 20),
                          tooltip: 'حذف المدرب',
                          onPressed: () {
                            if (trainer.id != null) {
                              showDialog(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('تأكيد حذف المدرب'),
                                  content: Text('هل أنت متأكد من حذف المدرب "${trainer.name}"؟'),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
                                    ElevatedButton(
                                      onPressed: () {
                                        Navigator.pop(ctx);
                                        onDeleteTrainer(trainer.id!);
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
                    ],
                  ),
                  const Divider(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.percent_rounded, size: 18, color: Colors.green.shade700),
                          const SizedBox(width: 4),
                          Text('نسبة الحصة: $commissionPct%', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.green.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          trainer.status,
                          style: TextStyle(color: Colors.green.shade800, fontWeight: FontWeight.bold, fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                  if (trainer.phone != null && trainer.phone!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: () => _openWhatsApp(trainer.phone!),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            const Icon(Icons.phone_outlined, size: 18, color: AppTheme.textLightColor),
                            const SizedBox(width: 6),
                            Text(trainer.phone!, style: const TextStyle(fontSize: 12, color: AppTheme.textLightColor)),
                            const Spacer(),
                            const Icon(Icons.chat_bubble_outline, size: 18, color: Color(0xFF25D366)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}
