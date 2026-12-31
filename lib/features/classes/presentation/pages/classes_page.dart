import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_header_widget.dart';
import '../../../../core/services/fitness_class_service.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/fitness_class.dart';
import '../widgets/add_class_dialog.dart';
import '../widgets/book_class_dialog.dart';
import '../widgets/class_bookings_dialog.dart';

class ClassesPage extends StatefulWidget {
  const ClassesPage({super.key});

  @override
  State<ClassesPage> createState() => _ClassesPageState();
}

class _ClassesPageState extends State<ClassesPage> {
  String _selectedDay = 'الكل';
  List<FitnessClass> _classes = [];
  bool _isLoading = true;

  final List<String> _days = [
    'الكل',
    'السبت',
    'الأحد',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
  ];

  @override
  void initState() {
    super.initState();
    _loadClasses();
  }

  Future<void> _loadClasses() async {
    setState(() => _isLoading = true);
    final service = sl<FitnessClassService>();
    final list = await service.getClasses(
      dayOfWeek: _selectedDay == 'الكل' ? null : _selectedDay,
    );

    if (mounted) {
      setState(() {
        _classes = list;
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteClass(FitnessClass fc) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الحصة'),
        content: Text(
          'هيتحذف جدول حصة "${fc.title}" وحجوزاتها. '
          'لو فيها حجوزات مدفوعة لسه ما اتلغتش، الحذف هيترفض لحد ما تلغيها من كشف الحضور والفلوس تترد لأصحابها.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('تراجع'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تأكيد الحذف'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await sl<FitnessClassService>().deleteClass(fc.id!);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('اتحذفت حصة "${fc.title}" ✅'),
          backgroundColor: Colors.green,
        ),
      );
      _loadClasses();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(FitnessClassService.cleanError(e)),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final todayStr = DateTime.now().toIso8601String().substring(0, 10);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            CustomHeaderWidget(
              title: 'جدول الحصص والتمارين الجماعية 🏋️‍♂️',
              subtitle:
                  'إدارة الجداول الأسبوعية، سعة القاعات، وتسجيل الحضور المباشر للحصص',
              actions: [
                ElevatedButton.icon(
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text(
                    'إضافة حصة تدريبية',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (_) => AddClassDialog(onAdded: _loadClasses),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Days filter row
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_month,
                    color: AppTheme.accentColor,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'تصفية حسب اليوم:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _days.map((day) {
                          final isSelected = _selectedDay == day;
                          return Padding(
                            padding: const EdgeInsets.only(left: 8.0),
                            child: InkWell(
                              onTap: () {
                                setState(() => _selectedDay = day);
                                _loadClasses();
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppTheme.accentColor
                                      : Colors.grey.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  day,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: isSelected
                                        ? Colors.white
                                        : Colors.black87,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Classes Grid
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _classes.isEmpty
                  ? const Center(
                      child: Text(
                        'لا توجد حصص مجدولة لهذا اليوم. يمكنك إضافة حصة جديدة الآن!',
                        style: TextStyle(color: Colors.grey, fontSize: 16),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, gridConstraints) {
                        // موبايل: كارت واحد في الصف، تابلت: 2، ديسكتوب: 3
                        final columns = gridConstraints.maxWidth < 600
                            ? 1
                            : (gridConstraints.maxWidth < 1000 ? 2 : 3);
                        return GridView.builder(
                          gridDelegate: gridConstraints.maxWidth < 600
                              ? const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 1,
                                  mainAxisExtent: 300,
                                  crossAxisSpacing: 14,
                                  mainAxisSpacing: 14,
                                )
                              : SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  childAspectRatio: 1.25,
                                  crossAxisSpacing: 18,
                                  mainAxisSpacing: 18,
                                ),
                          itemCount: _classes.length,
                          itemBuilder: (context, index) {
                            final fc = _classes[index];
                            return _buildClassCard(fc, todayStr);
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

  Widget _buildClassCard(FitnessClass fc, String todayStr) {
    final occupancy = fc.occupancyRate;
    Color occupancyColor = Colors.green;
    if (occupancy >= 0.9) {
      occupancyColor = Colors.red;
    } else if (occupancy >= 0.7) {
      occupancyColor = Colors.orange;
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.15)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Top Badges
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.accentColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    fc.dayOfWeek,
                    style: const TextStyle(
                      color: AppTheme.accentColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.room,
                            size: 13,
                            color: Colors.blueGrey,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            fc.room,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.blueGrey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 18,
                        color: Colors.blue,
                      ),
                      tooltip: 'تعديل الحصة',
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (_) => AddClassDialog(
                            existingClass: fc,
                            onAdded: _loadClasses,
                          ),
                        );
                      },
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: Colors.redAccent,
                      ),
                      tooltip: 'حذف الحصة',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _deleteClass(fc),
                    ),
                  ],
                ),
              ],
            ),

            // Title & Time
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fc.title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.access_time,
                      size: 14,
                      color: AppTheme.textLightColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${fc.startTime} - ${fc.endTime}',
                      style: const TextStyle(
                        color: AppTheme.textLightColor,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Icon(
                      Icons.person,
                      size: 14,
                      color: AppTheme.textLightColor,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        fc.instructor,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.textLightColor,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  fc.pricePerSession > 0
                      ? 'سعر الحصة: ${fc.pricePerSession.toStringAsFixed(2)} ${sl<GymProfileService>().profile.currency}'
                      : 'سعر الحصة: مجانًا',
                  style: TextStyle(
                    color: Colors.green.shade700,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),

            // Capacity Progress Bar
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'الحجوزات: ${fc.bookedCount} / ${fc.capacity}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      fc.isFull ? 'مكتملة 🚫' : 'متبقي ${fc.spotsLeft} مقاعد',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: occupancyColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: occupancy,
                    backgroundColor: Colors.grey.shade200,
                    color: occupancyColor,
                    minHeight: 7,
                  ),
                ),
              ],
            ),

            // Actions Row
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.assignment_ind_outlined, size: 15),
                    label: Text(
                      'الحضور (${fc.bookedCount})',
                      style: const TextStyle(fontSize: 12),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (_) => ClassBookingsDialog(
                          fitnessClass: fc,
                          bookingDate: todayStr,
                          onUpdated: _loadClasses,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.person_add, size: 15),
                    label: Text(
                      fc.isFull ? 'مكتمل' : 'حجز مقعد',
                      style: const TextStyle(fontSize: 12),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: fc.isFull
                          ? Colors.grey
                          : AppTheme.accentColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: fc.isFull
                        ? null
                        : () {
                            showDialog(
                              context: context,
                              builder: (_) => BookClassDialog(
                                fitnessClass: fc,
                                bookingDate: todayStr,
                                onBooked: _loadClasses,
                              ),
                            );
                          },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
