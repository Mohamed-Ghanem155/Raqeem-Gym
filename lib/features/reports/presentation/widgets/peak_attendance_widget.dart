import 'package:flutter/material.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../../../core/theme/app_theme.dart';

class PeakAttendanceWidget extends StatelessWidget {
  final Map<String, int> peakDays;
  final Map<String, int> timeSlots;

  const PeakAttendanceWidget({
    super.key,
    required this.peakDays,
    required this.timeSlots,
  });

  @override
  Widget build(BuildContext context) {
    int maxDayCount = 0;
    String peakDayName = '';
    int totalAttendance = 0;

    peakDays.forEach((day, count) {
      totalAttendance += count;
      if (count > maxDayCount) {
        maxDayCount = count;
        peakDayName = day;
      }
    });
    if (maxDayCount == 0) maxDayCount = 1;

    int maxSlotCount = 0;
    String peakSlotName = '';
    timeSlots.forEach((slot, count) {
      if (count > maxSlotCount) {
        maxSlotCount = count;
        peakSlotName = slot;
      }
    });
    if (maxSlotCount == 0) maxSlotCount = 1;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Weekly Peak Days
        Expanded(
          child: CustomCardWidget(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.calendar_today_rounded, color: Colors.blue, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'أيام الأسبوع الأكثر إقبالاً',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                      ],
                    ),
                    if (totalAttendance > 0)
                      Text(
                        'إجمالي الزيارات: $totalAttendance',
                        style: const TextStyle(fontSize: 12, color: AppTheme.textLightColor, fontWeight: FontWeight.bold),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (totalAttendance == 0)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('لا توجد سجلات حضور مسجلة في هذه الفترة', style: TextStyle(color: Colors.grey))),
                  )
                else
                  ...peakDays.entries.map((entry) {
                    final isPeak = entry.key == peakDayName && entry.value > 0;
                    final ratio = entry.value / maxDayCount;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 65,
                            child: Text(
                              entry.key,
                              style: TextStyle(
                                fontWeight: isPeak ? FontWeight.bold : FontWeight.normal,
                                color: isPeak ? Colors.blue.shade900 : Colors.black87,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: ratio,
                                minHeight: 14,
                                backgroundColor: Colors.grey.withValues(alpha: 0.1),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  isPeak ? Colors.blue : Colors.blue.withValues(alpha: 0.4),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          SizedBox(
                            width: 60,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  '${entry.value}',
                                  style: TextStyle(
                                    fontWeight: isPeak ? FontWeight.bold : FontWeight.w600,
                                    color: isPeak ? Colors.blue : Colors.black87,
                                    fontSize: 13,
                                  ),
                                ),
                                if (isPeak) ...[
                                  const SizedBox(width: 4),
                                  const Icon(Icons.local_fire_department, color: Colors.orange, size: 16),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),

        // 2. Peak Hours / Time Slots
        Expanded(
          child: CustomCardWidget(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.access_time_rounded, color: Colors.orange, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'ساعات الذروة خلال اليوم',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (totalAttendance == 0)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('لا توجد سجلات حضور مسجلة في هذه الفترة', style: TextStyle(color: Colors.grey))),
                  )
                else
                  ...timeSlots.entries.map((entry) {
                    final isPeak = entry.key == peakSlotName && entry.value > 0;
                    final percentage = totalAttendance > 0 ? ((entry.value / totalAttendance) * 100).round() : 0;
                    final ratio = entry.value / maxSlotCount;

                    Color slotColor;
                    if (entry.key.contains('الصباح')) {
                      slotColor = Colors.amber.shade700;
                    } else if (entry.key.contains('بعد الظهر')) {
                      slotColor = Colors.orange;
                    } else if (entry.key.contains('المساء')) {
                      slotColor = Colors.deepOrange;
                    } else {
                      slotColor = Colors.indigo;
                    }

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    entry.key,
                                    style: TextStyle(
                                      fontWeight: isPeak ? FontWeight.bold : FontWeight.w600,
                                      fontSize: 13,
                                      color: isPeak ? slotColor : Colors.black87,
                                    ),
                                  ),
                                  if (isPeak) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.orange.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text(
                                        'ذروة 🔥',
                                        style: TextStyle(fontSize: 10, color: Colors.deepOrange, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              Text(
                                '${entry.value} زيارة ($percentage%)',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: slotColor),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 10,
                              backgroundColor: Colors.grey.withValues(alpha: 0.1),
                              valueColor: AlwaysStoppedAnimation<Color>(slotColor),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
