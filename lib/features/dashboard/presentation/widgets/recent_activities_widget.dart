import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../../../injection_container.dart';

class RecentActivitiesWidget extends StatelessWidget {
  const RecentActivitiesWidget({super.key});

  Future<List<Map<String, dynamic>>> _getRecentActivities() async {
    final db = sl<Database>();
    
    // Get recent attendance records with member names
    final attendanceRecords = await db.rawQuery('''
      SELECT a.date, a.time, m.name, 'attendance' as activityType
      FROM attendance a
      INNER JOIN members m ON a.memberId = m.id
      ORDER BY a.id DESC LIMIT 5
    ''');
    
    // Get recent payments
    final paymentRecords = await db.rawQuery('''
      SELECT date, description as name, type as activityType, amount
      FROM payments
      ORDER BY id DESC LIMIT 5
    ''');
    
    // Merge and sort by id/date
    final allActivities = <Map<String, dynamic>>[
      ...attendanceRecords.map((r) => {
        'title': 'تسجيل حضور - ${r['name']}',
        'time': r['time'] ?? '',
        'icon': 'attendance',
      }),
      ...paymentRecords.map((r) {
        final rawDate = r['date'] as String? ?? '';
        String formattedTime = rawDate;
        if (rawDate.contains('T')) {
          final timePart = rawDate.split('T').last;
          formattedTime = timePart.length >= 5 ? timePart.substring(0, 5) : timePart;
        }
        return {
          'title': '${r['activityType'] == 'إيراد' ? 'إيراد' : 'مصروف'} - ${r['name']}',
          'time': formattedTime,
          'icon': 'payment',
        };
      }),
    ];
    
    // Return only the latest 5
    return allActivities.take(5).toList();
  }

  @override
  Widget build(BuildContext context) {
    return CustomCardWidget(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('آخر النشاطات', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _getRecentActivities(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.inbox_rounded, size: 48, color: Colors.grey[300]),
                        const SizedBox(height: 8),
                        Text('لا توجد نشاطات حالياً', style: TextStyle(color: Colors.grey[500])),
                      ],
                    ),
                  );
                }
                final activities = snapshot.data!;
                return ListView.builder(
                  itemCount: activities.length,
                  itemBuilder: (context, index) {
                    final activity = activities[index];
                    final isAttendance = activity['icon'] == 'attendance';
                    return _buildActivityItem(
                      activity['title'] ?? '',
                      activity['time'] ?? '',
                      isAttendance ? Icons.how_to_reg : Icons.payment_rounded,
                      isAttendance ? Colors.green : Colors.blue,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityItem(String title, String time, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w500))),
          Text(time, style: TextStyle(color: AppTheme.textLightColor, fontSize: 12)),
        ],
      ),
    );
  }
}
