import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/body_measurements_service.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/services/crm_service.dart';
import '../../../../core/services/pdf_export_service.dart';
import '../../../../core/widgets/media_share_dialog.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/member.dart';
import '../../domain/entities/body_measurement.dart';
import 'add_measurement_dialog.dart';

class MemberMeasurementsTab extends StatefulWidget {
  final Member member;

  const MemberMeasurementsTab({super.key, required this.member});

  @override
  State<MemberMeasurementsTab> createState() => _MemberMeasurementsTabState();
}

class _MemberMeasurementsTabState extends State<MemberMeasurementsTab> {
  final _service = sl<BodyMeasurementsService>();
  bool _isLoading = true;
  List<BodyMeasurement> _measurements = [];

  @override
  void initState() {
    super.initState();
    _loadMeasurements();
  }

  Future<void> _loadMeasurements() async {
    if (widget.member.id == null) return;
    setState(() => _isLoading = true);
    final data = await _service.getMeasurements(widget.member.id!);
    if (mounted) {
      setState(() {
        _measurements = data;
        _isLoading = false;
      });
    }
  }

  void _openAddMeasurementDialog() {
    final latest = _measurements.isNotEmpty ? _measurements.first : null;
    showDialog(
      context: context,
      builder: (_) => AddMeasurementDialog(
        memberId: widget.member.id!,
        initialHeight: latest?.height ?? widget.member.height,
        initialWeight: latest?.weight ?? widget.member.weight,
        onSave: (measurement) async {
          try {
            await _service.addMeasurement(measurement);
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(e.toString().replaceFirst('Exception: ', '')),
                  backgroundColor: Colors.red,
                ),
              );
            }
            return;
          }
          _loadMeasurements();
          if (widget.member.phone != null && widget.member.phone!.isNotEmpty) {
            sl<CrmService>().triggerInBody(
              memberName: widget.member.name,
              memberPhone: widget.member.phone!,
              weight: measurement.weight,
              bmi: measurement.bmi ?? 0.0,
              bmr: measurement.bmr ?? 0.0,
            );
          }
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  '✅ تم تسجيل قياسات الـ InBody بنجاح وتحديث وزن المتدرب',
                ),
                backgroundColor: Colors.green,
              ),
            );
          }
        },
      ),
    );
  }

  void _shareViaWhatsApp(BodyMeasurement current, BodyMeasurement? previous) {
    final profile = sl<GymProfileService>().profile;
    final message = _service.generateInBodyWhatsAppReport(
      current: current,
      previous: previous,
      memberName: widget.member.name,
      gymName: profile.gymName,
    );

    final pdfService = PdfExportService(
      gymName: profile.gymName,
      gymAddress: profile.address,
      gymPhone: profile.phone,
      slogan: profile.slogan,
      currency: profile.currency,
    );

    final dateStr = current.date;

    MediaShareDialog.show(
      context,
      title: 'تقرير قياسات InBody والتحول البدني',
      subtitle: 'إرسال التقرير كصورة بيانية أو كملف PDF رسمي أو رسالة نصية',
      memberName: widget.member.name,
      recipientPhone: widget.member.phone,
      fileNamePrefix: 'تقرير_InBody_${widget.member.name.replaceAll(' ', '_')}',
      getPdfBytes: () => pdfService.buildInBodyReportPdf(
        memberName: widget.member.name,
        date: dateStr,
        weight: current.weight,
        height: current.height,
        bmi: current.bmi,
        bmiCategory: current.bmiCategory,
        bodyFatPercentage: current.bodyFatPercentage,
        muscleMass: current.muscleMass,
        waterPercentage: current.waterPercentage,
        bmr: current.bmr,
        chest: current.chest,
        waist: current.waist,
        arms: current.arms,
        thighs: current.thighs,
        notes: current.notes,
      ),
      whatsAppTextMessage: message,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        // Action Bar
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.analytics_outlined,
                  color: AppTheme.primaryColor,
                ),
                const SizedBox(width: 8),
                Text(
                  'سجل الفحوصات والقياسات (${_measurements.length})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            ElevatedButton.icon(
              onPressed: _openAddMeasurementDialog,
              icon: const Icon(Icons.add, size: 18, color: Colors.white),
              label: const Text(
                'تسجيل قياس جديد',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.accentColor,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        if (_measurements.isEmpty)
          Expanded(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.accessibility_new_rounded,
                    size: 64,
                    color: Colors.grey.shade300,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'لا توجد قياسات مسجلة لهذا المشترك حتى الآن',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'ابدأ بتسجيل أول فحص InBody لتحفيز المشترك وتتبع تطوره البدني',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _openAddMeasurementDialog,
                    icon: const Icon(Icons.add),
                    label: const Text('تسجيل أول فحص الآن'),
                  ),
                ],
              ),
            ),
          )
        else
          Expanded(
            child: ListView(
              children: [
                // Latest Measurement Spotlight Card
                _buildLatestMeasurementCard(
                  _measurements.first,
                  _measurements.length > 1 ? _measurements[1] : null,
                ),
                const SizedBox(height: 20),

                // 📈 رسم تطور القياسات عبر الزمن
                _buildProgressChart(),
                if (_measurements.length >= 2) const SizedBox(height: 20),

                // History Table Header
                const Text(
                  'سجل الفحوصات السابقة',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),

                ...List.generate(_measurements.length, (index) {
                  final item = _measurements[index];
                  final prev = index + 1 < _measurements.length
                      ? _measurements[index + 1]
                      : null;
                  return _buildHistoryItem(item, prev);
                }),
              ],
            ),
          ),
      ],
    );
  }

  /// رسم بياني خطي لتطور قياسات الـ InBody (الوزن / العضلات / نسبة الدهون).
  Widget _buildProgressChart() {
    if (_measurements.length < 2) return const SizedBox.shrink();

    // الترتيب تصاعدي بالزمن لرسم الخط (الخدمة ترجع DESC)
    final data = List<BodyMeasurement>.from(_measurements.reversed);

    List<FlSpot> spotsFor(double? Function(BodyMeasurement m) pick) {
      final spots = <FlSpot>[];
      for (int i = 0; i < data.length; i++) {
        final v = pick(data[i]);
        if (v != null) spots.add(FlSpot(i.toDouble(), v));
      }
      return spots;
    }

    final weightSpots = spotsFor((m) => m.weight);
    final muscleSpots = spotsFor((m) => m.muscleMass);
    final fatSpots = spotsFor((m) => m.bodyFatPercentage);

    double globalMin = double.infinity;
    double globalMax = -double.infinity;
    for (final s in [...weightSpots, ...muscleSpots, ...fatSpots]) {
      if (s.y < globalMin) globalMin = s.y;
      if (s.y > globalMax) globalMax = s.y;
    }
    if (!globalMin.isFinite) globalMin = 0;
    if (!globalMax.isFinite) globalMax = 100;
    final pad = ((globalMax - globalMin) * 0.15).clamp(1.0, 15.0);
    final minY = (globalMin - pad).floorToDouble();
    final maxY = (globalMax + pad).ceilToDouble();

    final step = ((data.length / 5).ceil()).clamp(1, 100);
    String xLabel(int i, BodyMeasurement m) {
      try {
        return DateFormat('d MMM', 'ar').format(DateTime.parse(m.date));
      } catch (_) {
        return m.date;
      }
    }

    LineChartBarData weightBar() => LineChartBarData(
      spots: weightSpots,
      isCurved: true,
      color: AppTheme.primaryColor,
      barWidth: 3,
      dotData: FlDotData(show: weightSpots.length <= 16),
      belowBarData: BarAreaData(
        show: true,
        color: AppTheme.primaryColor.withValues(alpha: 0.08),
      ),
    );

    LineChartBarData muscleBar() => LineChartBarData(
      spots: muscleSpots,
      isCurved: true,
      color: const Color(0xFFF59E0B),
      barWidth: 3,
      dotData: FlDotData(show: muscleSpots.length <= 16),
    );

    LineChartBarData fatBar() => LineChartBarData(
      spots: fatSpots,
      isCurved: true,
      color: const Color(0xFFEF4444),
      barWidth: 3,
      dotData: FlDotData(show: fatSpots.length <= 16),
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.trending_up_rounded,
                color: AppTheme.primaryColor,
                size: 22,
              ),
              const SizedBox(width: 8),
              const Text(
                'تطور القياسات عبر الزمن',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              const Text(
                'لكل فحص InBody مسجل',
                style: TextStyle(fontSize: 10, color: Colors.grey),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 180,
            child: LineChart(
              LineChartData(
                minY: minY,
                maxY: maxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: ((maxY - minY) / 4)
                      .clamp(1, 1000)
                      .toDouble(),
                  getDrawingHorizontalLine: (v) =>
                      FlLine(color: Colors.grey.shade200, strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 34,
                      getTitlesWidget: (value, meta) => Text(
                        value.toStringAsFixed(0),
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 26,
                      interval: step.toDouble(),
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= data.length)
                          return const SizedBox.shrink();
                        if (idx % step != 0) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            xLabel(idx, data[idx]),
                            style: const TextStyle(
                              fontSize: 9,
                              color: Colors.grey,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineBarsData: [
                  weightBar(),
                  if (muscleSpots.isNotEmpty) muscleBar(),
                  if (fatSpots.isNotEmpty) fatBar(),
                ],
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) =>
                        const Color(0xFF1E293B).withValues(alpha: 0.95),
                    getTooltipItems: (spots) {
                      // تسمية الأعمدة حسب ترتيب الرسم الفعلي
                      final barLabels = <int, String>{0: 'الوزن'};
                      int idx = 1;
                      if (muscleSpots.isNotEmpty) {
                        barLabels[idx] = 'العضلات';
                        idx++;
                      }
                      if (fatSpots.isNotEmpty) {
                        barLabels[idx] = 'نسبة الدهون';
                      }
                      return spots.map((s) {
                        final xIdx = s.x.toInt();
                        final date = (xIdx >= 0 && xIdx < data.length)
                            ? data[xIdx].date
                            : '';
                        return LineTooltipItem(
                          '${barLabels[s.barIndex] ?? 'قياس'}: ${s.y.toStringAsFixed(1)}\n$date',
                          const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            height: 1.4,
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // مفتاح الألوان (Legend)
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              _legendItem(AppTheme.primaryColor, 'الوزن (كجم)'),
              if (muscleSpots.isNotEmpty)
                _legendItem(const Color(0xFFF59E0B), 'الكتلة العضلية (كجم)'),
              if (fatSpots.isNotEmpty)
                _legendItem(const Color(0xFFEF4444), 'نسبة الدهون (%)'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 4,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }

  Widget _buildLatestMeasurementCard(
    BodyMeasurement current,
    BodyMeasurement? previous,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.primaryColor,
            AppTheme.primaryColor.withValues(alpha: 0.85),
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 6),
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
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.verified_rounded,
                      color: Colors.amber,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'آخر فحص مسجل (InBody Snapshot)',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        'تاريخ: ${current.date}',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              IconButton(
                tooltip: 'إرسال تقرير الفحص عبر واتساب',
                icon: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.green.shade600,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.share, color: Colors.white, size: 14),
                      SizedBox(width: 4),
                      Text(
                        'واتساب',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                onPressed: () => _shareViaWhatsApp(current, previous),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Metrics Row
          Row(
            children: [
              Expanded(
                child: _buildMetricTile(
                  title: 'الوزن الحالي',
                  value: '${current.weight} كجم',
                  diff: previous != null
                      ? current.weight - previous.weight
                      : null,
                  isWeight: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetricTile(
                  title: 'مؤشر الكتلة (BMI)',
                  value: current.bmi != null
                      ? current.bmi!.toStringAsFixed(1)
                      : '-',
                  subtitle: current.bmiCategory,
                ),
              ),
              if (current.bodyFatPercentage != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: _buildMetricTile(
                    title: 'الدهون',
                    value: '${current.bodyFatPercentage!.toStringAsFixed(1)}%',
                    diff: previous?.bodyFatPercentage != null
                        ? current.bodyFatPercentage! -
                              previous!.bodyFatPercentage!
                        : null,
                    isFat: true,
                  ),
                ),
              ],
              if (current.muscleMass != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: _buildMetricTile(
                    title: 'الكتلة العضلية',
                    value: '${current.muscleMass!.toStringAsFixed(1)} كجم',
                    diff: previous?.muscleMass != null
                        ? current.muscleMass! - previous!.muscleMass!
                        : null,
                    isMuscle: true,
                  ),
                ),
              ],
            ],
          ),

          // Circumferences if any
          if (current.waist != null ||
              current.chest != null ||
              current.arms != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  if (current.chest != null)
                    Text(
                      'الصدر: ${current.chest} سم',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  if (current.waist != null)
                    Text(
                      'الوسط: ${current.waist} سم',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  if (current.arms != null)
                    Text(
                      'الذراع: ${current.arms} سم',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  if (current.thighs != null)
                    Text(
                      'الفخذ: ${current.thighs} سم',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMetricTile({
    required String title,
    required String value,
    String? subtitle,
    double? diff,
    bool isWeight = false,
    bool isFat = false,
    bool isMuscle = false,
  }) {
    Color? diffColor;
    String? diffText;
    if (diff != null && diff != 0) {
      final sign = diff > 0 ? '+' : '';
      diffText = '$sign${diff.toStringAsFixed(1)}';
      if (isMuscle) {
        diffColor = diff > 0 ? Colors.greenAccent : Colors.redAccent;
      } else {
        // For weight and fat, decreasing is generally green
        diffColor = diff < 0 ? Colors.greenAccent : Colors.amberAccent;
      }
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.7),
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              if (diffText != null) ...[
                const SizedBox(width: 4),
                Text(
                  diffText,
                  style: TextStyle(
                    color: diffColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.8),
                fontSize: 10,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHistoryItem(BodyMeasurement item, BodyMeasurement? previous) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
          child: const Icon(
            Icons.scale,
            color: AppTheme.primaryColor,
            size: 20,
          ),
        ),
        title: Row(
          children: [
            Text(
              '${item.weight} كجم',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(width: 12),
            if (item.bodyFatPercentage != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'دهون: ${item.bodyFatPercentage}%',
                  style: TextStyle(
                    color: Colors.deepOrange.shade800,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            const SizedBox(width: 8),
            if (item.muscleMass != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.purple.shade50,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'عضل: ${item.muscleMass} كجم',
                  style: TextStyle(
                    color: Colors.purple.shade800,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
        subtitle: Text(
          'تاريخ: ${item.date}${item.notes != null ? ' - ${item.notes}' : ''}',
          style: const TextStyle(fontSize: 12),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.share, color: Colors.green, size: 18),
              tooltip: 'مشاركة عبر واتساب',
              onPressed: () => _shareViaWhatsApp(item, previous),
            ),
            IconButton(
              icon: const Icon(
                Icons.delete_outline,
                color: Colors.red,
                size: 18,
              ),
              tooltip: 'حذف القياس',
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('حذف فحص القياسات'),
                    content: const Text(
                      'هل أنت متأكد من حذف هذا الفحص نهائياً؟',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('إلغاء'),
                      ),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(context, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                        ),
                        child: const Text(
                          'حذف',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                );
                if (confirm == true && item.id != null) {
                  await _service.deleteMeasurement(item.id!);
                  _loadMeasurements();
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
