import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import '../../features/members/domain/entities/body_measurement.dart';
import 'package:gym/core/utils/external_launcher.dart';

class BodyMeasurementsService {
  final Database database;

  BodyMeasurementsService({required this.database});

  Future<List<BodyMeasurement>> getMeasurements(int memberId) async {
    try {
      final rows = await database.query(
        'body_measurements',
        where: 'memberId = ?',
        whereArgs: [memberId],
        orderBy: 'date DESC, id DESC',
      );
      return rows.map((r) => BodyMeasurement.fromMap(r)).toList();
    } catch (e) {
      debugPrint('[BodyMeasurementsService] Error fetching measurements: $e');
      return [];
    }
  }

  Future<int> addMeasurement(BodyMeasurement measurement) async {
    // حارس أخير: قياسات مستحيلة لا تُحفظ مهما كان مصدر الإدخال.
    void check(double? v, String label, double min, double max, String unit) {
      if (v != null && (!v.isFinite || v < min || v > max)) {
        throw Exception(
          'أدخل $label صحيحًا بين ${min.toInt()} و${max.toInt()} $unit',
        );
      }
    }

    check(measurement.weight, 'الوزن', 20, 400, 'كجم');
    check(measurement.height, 'الطول', 50, 250, 'سم');
    check(measurement.bodyFatPercentage, 'نسبة الدهون', 0, 100, '%');
    check(measurement.muscleMass, 'الكتلة العضلية', 0, 100, 'كجم');
    check(measurement.waterPercentage, 'نسبة الماء', 0, 100, '%');
    check(measurement.chest, 'الصدر', 10, 300, 'سم');
    check(measurement.waist, 'الوسط', 10, 300, 'سم');
    check(measurement.arms, 'الذراع', 10, 300, 'سم');
    check(measurement.thighs, 'الفخذ', 10, 300, 'سم');

    final map = measurement.toMap();
    map.remove('id');
    final id = await database.insert('body_measurements', map);

    // Also update member's current weight and height in members table
    try {
      await database.update(
        'members',
        {
          'weight': measurement.weight,
          if (measurement.height != null) 'height': measurement.height,
        },
        where: 'id = ?',
        whereArgs: [measurement.memberId],
      );
    } catch (_) {}

    return id;
  }

  Future<void> deleteMeasurement(int id) async {
    await database.delete(
      'body_measurements',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  String generateInBodyWhatsAppReport({
    required BodyMeasurement current,
    BodyMeasurement? previous,
    required String memberName,
    required String gymName,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('📊 *تقرير التطور البدني وقياسات InBody*');
    buffer.writeln('🏋️‍♂️ *$gymName*');
    buffer.writeln('------------------------------------');
    buffer.writeln('👤 *المتدرب:* $memberName');
    buffer.writeln('📅 *تاريخ الفحص:* ${current.date}');
    buffer.writeln('------------------------------------');
    buffer.writeln('⚖️ *الوزن:* ${current.weight} كجم');
    if (current.height != null && current.height! > 0) {
      buffer.writeln('📏 *الطول:* ${current.height!.toStringAsFixed(0)} سم');
      final bmi =
          current.bmi ??
          BodyMeasurement.calculateBmi(current.weight, current.height!);
      buffer.writeln(
        '📈 *مؤشر كتلة الجسم (BMI):* ${bmi.toStringAsFixed(1)} (${current.bmiCategory})',
      );
    }
    if (current.bodyFatPercentage != null) {
      buffer.writeln(
        '🔥 *نسبة الدهون:* ${current.bodyFatPercentage!.toStringAsFixed(1)}%',
      );
    }
    if (current.muscleMass != null) {
      buffer.writeln(
        '💪 *الكتلة العضلية:* ${current.muscleMass!.toStringAsFixed(1)} كجم',
      );
    }
    if (current.waterPercentage != null) {
      buffer.writeln(
        '💧 *نسبة السوائل:* ${current.waterPercentage!.toStringAsFixed(1)}%',
      );
    }
    if (current.bmr != null) {
      buffer.writeln(
        '⚡ *معدل الحرق الأساسي (BMR):* ${current.bmr!.toStringAsFixed(0)} سعر حراري/يوم',
      );
    }

    // Circumferences
    if (current.waist != null ||
        current.chest != null ||
        current.arms != null ||
        current.thighs != null) {
      buffer.writeln('------------------------------------');
      buffer.writeln('📐 *المحيطات (سم):*');
      if (current.chest != null) buffer.writeln('• الصدر: ${current.chest} سم');
      if (current.waist != null) buffer.writeln('• الخصر: ${current.waist} سم');
      if (current.arms != null) buffer.writeln('• الذراع: ${current.arms} سم');
      if (current.thighs != null)
        buffer.writeln('• الفخذ: ${current.thighs} سم');
    }

    // Comparison with previous if available
    if (previous != null) {
      buffer.writeln('------------------------------------');
      buffer.writeln('🔄 *مقارنة بالقياس السابق (${previous.date}):*');
      final weightDiff = current.weight - previous.weight;
      final weightSign = weightDiff > 0 ? '+' : '';
      buffer.writeln(
        '• تغير الوزن: $weightSign${weightDiff.toStringAsFixed(1)} كجم',
      );

      if (current.bodyFatPercentage != null &&
          previous.bodyFatPercentage != null) {
        final fatDiff =
            current.bodyFatPercentage! - previous.bodyFatPercentage!;
        final fatSign = fatDiff > 0 ? '+' : '';
        buffer.writeln('• تغير الدهون: $fatSign${fatDiff.toStringAsFixed(1)}%');
      }

      if (current.muscleMass != null && previous.muscleMass != null) {
        final muscleDiff = current.muscleMass! - previous.muscleMass!;
        final muscleSign = muscleDiff > 0 ? '+' : '';
        buffer.writeln(
          '• تغير العضل: $muscleSign${muscleDiff.toStringAsFixed(1)} كجم',
        );
      }
    }

    if (current.notes != null && current.notes!.trim().isNotEmpty) {
      buffer.writeln('------------------------------------');
      buffer.writeln('📝 *توصيات الكابتن:* ${current.notes}');
    }

    buffer.writeln('------------------------------------');
    buffer.writeln('💪 استمر في التقدم، هدفك أقرب مما تتخيل!');
    return buffer.toString();
  }

  Future<void> sendWhatsApp({String? rawPhone, required String message}) async {
    final encoded = Uri.encodeComponent(message);
    String targetUrl;

    if (rawPhone != null && rawPhone.trim().isNotEmpty) {
      var phone = rawPhone.replaceAll(RegExp(r'\D'), '');
      if (phone.startsWith('0')) {
        phone = '2$phone';
      }
      targetUrl = 'https://wa.me/$phone?text=$encoded';
    } else {
      targetUrl = 'https://wa.me/?text=$encoded';
    }

    try {
      await ExternalLauncher.openUrl(targetUrl);
    } catch (e) {
      debugPrint('[BodyMeasurementsService] Error launching WhatsApp: $e');
    }
  }
}
