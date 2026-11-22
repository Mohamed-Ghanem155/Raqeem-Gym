import 'package:flutter/material.dart';
import '../../domain/entities/churn_risk_member.dart';
import '../../../../core/services/follow_up_automation_service.dart';
import '../../../../injection_container.dart' as di;

class ChurnRescueWidget extends StatelessWidget {
  final List<ChurnRiskMember> members;

  const ChurnRescueWidget({super.key, required this.members});

  @override
  Widget build(BuildContext context) {
    final followUpService = di.sl<FollowUpAutomationService>();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.red.shade100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.shield_outlined, color: Colors.red.shade700, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'خوارزمية إنقاذ المشتركين والتنبؤ بالتسرب (Churn Predictor) 🛡️',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'أعضاء تم رصد انخفاض حاد في وتيرة حضورهم أو انقطاعهم قبل انتهاء اشتراكهم',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Text(
                  '${members.length} أعضاء بحاجة لتدخل',
                  style: TextStyle(color: Colors.red.shade800, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (members.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.green),
                  SizedBox(width: 10),
                  Text(
                    'رائع! لا يوجد أعضاء في مرحلة خطر التسرب حالياً. وتيرة الحضور إيجابية ومستقرة.',
                    style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            )
          else
            Table(
              columnWidths: const {
                0: FlexColumnWidth(2.5),
                1: FlexColumnWidth(1.5),
                2: FlexColumnWidth(1.5),
                3: FlexColumnWidth(3.0),
                4: FlexColumnWidth(1.8),
                5: FlexColumnWidth(1.8),
              },
              children: [
                TableRow(
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  children: const [
                    Padding(padding: EdgeInsets.all(10), child: Text('العضو', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                    Padding(padding: EdgeInsets.all(10), child: Text('الباقة / المتبقي', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                    Padding(padding: EdgeInsets.all(10), child: Text('الحضور (14 يوم)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                    Padding(padding: EdgeInsets.all(10), child: Text('سبب رصد الخطر', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                    Padding(padding: EdgeInsets.all(10), child: Text('درجة الخطر', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                    Padding(padding: EdgeInsets.all(10), child: Text('إجراء الإنقاذ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                  ],
                ),
                ...members.map((member) {
                  Color riskColor;
                  if (member.riskScore >= 80) {
                    riskColor = Colors.red.shade700;
                  } else if (member.riskScore >= 60) {
                    riskColor = Colors.orange.shade800;
                  } else {
                    riskColor = Colors.amber.shade800;
                  }

                  return TableRow(
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(member.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            Text(member.code, style: TextStyle(color: Colors.grey.shade600, fontSize: 11)),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(member.subscriptionType, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                            Text('${member.daysRemaining} يوم متبقي', style: TextStyle(color: Colors.grey.shade600, fontSize: 11)),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                        child: Row(
                          children: [
                            Text('${member.attendanceCountRecent} مرات', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            const SizedBox(width: 4),
                            Text('(سابقاً: ${member.attendanceCountPrevious})', style: TextStyle(color: Colors.grey.shade500, fontSize: 10)),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                        child: Text(
                          member.reason,
                          style: TextStyle(color: Colors.grey.shade800, fontSize: 11),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: riskColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: riskColor.withValues(alpha: 0.3)),
                          ),
                          child: Text(
                            '${member.riskScore}% ${member.riskLevel}',
                            style: TextStyle(color: riskColor, fontWeight: FontWeight.bold, fontSize: 11),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green.shade600,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.send_rounded, size: 14),
                          label: const Text('أنقذ المشترك', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                          onPressed: () {
                            final msg = 'مرحباً كابتن ${member.name} 🏋️‍♂️\nلاحظنا في الجيم غيابك مؤخراً، وحشتنا وعايزين نطمن عليك! صحتك وفورمتك تهمنا جداً ومستنيينك تنورنا وتكمل تمرينك بقوة 💪🔥';
                            followUpService.sendWhatsApp(rawPhone: member.phone, message: msg);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('تم فتح واتساب ونسخ رسالة الإنقاذ لـ ${member.name}')),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                }),
              ],
            ),
        ],
      ),
    );
  }
}
