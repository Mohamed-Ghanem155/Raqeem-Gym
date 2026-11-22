import 'package:flutter/material.dart';
import '../../domain/entities/pt_subscription.dart';
import '../../domain/usecases/get_pt_sessions.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';

class PtSessionsHistoryDialog extends StatelessWidget {
  final PtSubscription subscription;

  const PtSessionsHistoryDialog({super.key, required this.subscription});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 500),
        constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
        maxWidth: 560,
      ),
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'سجل حصص التدريب الخاص (PT)',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'المشترك: ${subscription.memberName} | كابتن: ${subscription.trainerName}',
                      style: const TextStyle(fontSize: 12, color: AppTheme.textLightColor),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const Divider(height: 20),

            // Summary Stats Card
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.deepPurple.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.deepPurple.withValues(alpha: 0.2)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildStatItem('إجمالي الحصص', '${subscription.totalSessions}'),
                  _buildStatItem('الحصص المنفذة', '${subscription.completedSessions}', color: Colors.green),
                  _buildStatItem('الحصص المتبقية', '${subscription.remainingSessions}', color: Colors.deepPurple),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Sessions List
            Expanded(
              child: FutureBuilder(
                future: sl<GetPtSessions>()(subscription.id!),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (!snapshot.hasData) {
                    return const Center(child: Text('خطأ في تحميل الحصص'));
                  }

                  final result = snapshot.data!;
                  return result.fold(
                    (failure) => Center(child: Text(failure.message)),
                    (sessions) {
                      if (sessions.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.fitness_center_outlined, size: 48, color: Colors.grey[300]),
                              const SizedBox(height: 8),
                              const Text('لم يتم تسجيل أي حصة حتى الآن', style: TextStyle(color: Colors.grey)),
                            ],
                          ),
                        );
                      }

                      return ListView.separated(
                        itemCount: sessions.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final session = sessions[index];
                          final sessionNum = sessions.length - index;

                          return ListTile(
                            leading: CircleAvatar(
                              radius: 16,
                              backgroundColor: Colors.deepPurple.withValues(alpha: 0.1),
                              child: Text(
                                '$sessionNum',
                                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.deepPurple, fontSize: 13),
                              ),
                            ),
                            title: Text('حصة تدريب رقم $sessionNum'),
                            subtitle: Text('${session.date}  •  ${session.time}'),
                            trailing: session.notes != null && session.notes!.isNotEmpty
                                ? Tooltip(
                                    message: session.notes!,
                                    child: const Icon(Icons.info_outline, size: 18, color: Colors.blue),
                                  )
                                : null,
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value, {Color? color}) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: AppTheme.textLightColor)),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color ?? Colors.black87),
        ),
      ],
    );
  }
}
