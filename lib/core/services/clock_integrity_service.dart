import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import 'audit_log_service.dart';

/// نتيجة فحص سلامة ساعة النظام.
class ClockIntegrityReport {
  /// هل رصد انحراف في ساعة النظام؟
  final bool anomalyDetected;
  /// نوع الانحراف
  final ClockAnomaly anomaly;
  /// مقدار الانحراف (مطلق)
  final Duration drift;
  /// آخر وقت موثوق مسجّل
  final DateTime? lastTrustedTime;
  /// رسالة جاهزة للعرض
  final String message;

  const ClockIntegrityReport({
    required this.anomalyDetected,
    required this.anomaly,
    required this.drift,
    required this.lastTrustedTime,
    required this.message,
  });

  static const ClockIntegrityReport ok = ClockIntegrityReport(
    anomalyDetected: false,
    anomaly: ClockAnomaly.none,
    drift: Duration.zero,
    lastTrustedTime: null,
    message: 'ساعة النظام سليمة',
  );
}

enum ClockAnomaly {
  none,
  /// رُجعت الساعة إلى الوراء (محاولة تجاوز القيود الزمنية)
  backward,
  /// قفزت الساعة إلى الأمام (قد تُلغى انتهاءات الاشتراكات)
  forward,
}

/// خدمة مراقبة سلامة ساعة النظام.
///
/// التطبيق يعمل Offline بلا خادم NTP، لذلك لا يمكن منع التلاعب بالساعة
/// بالكامل. لكنه يمكن:
///  1) رصد أي رجوع/قفز مفاجئ في الساعة وتسجيله في سجل التدقيق.
///  2) اعتماد «وقت موثوق» لا يتراجع أبداً (يُستخدم في القيود الزمنية الحساسة).
///  3) منع التلاعب بالرجوع من تجاوز قفل محاولات الدخول الفاشلة.
class ClockIntegrityService {
  final Database database;

  static const String lastTrustedKey = 'last_trusted_time';
  static const String anomalyCountKey = 'clock_anomaly_count';

  /// تسامح الرجوع البسيط (ضبط الساعة يدوياً أو تأخر الجهاز).
  static const Duration backwardTolerance = Duration(minutes: 10);
  /// حد اعتبار القفز للأمام مشبوهاً (يومان).
  static const Duration forwardTolerance = Duration(hours: 48);

  DateTime? _lastTrusted;

  ClockIntegrityService({required this.database});

  DateTime? get lastTrustedTime => _lastTrusted;

  /// الوقت الموثوق الفعّال = الأبعد بين ساعة النظام وآخر وقت موثوق.
  /// (لا يتراجع أبداً، فلا يمكن التلاعب به برجوع الساعة)
  DateTime get trustedNow {
    final now = DateTime.now();
    final trusted = _lastTrusted;
    if (trusted == null) return now;
    return trusted.isAfter(now) ? trusted : now;
  }

  /// تحميل آخر وقت موثوق من قاعدة البيانات.
  Future<void> init() async {
    try {
      final rows = await database.query(
        'app_settings',
        where: 'key = ?',
        whereArgs: [lastTrustedKey],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        _lastTrusted = DateTime.tryParse(rows.first['value'] as String? ?? '');
      }
    } catch (e) {
      debugPrint('[ClockIntegrity] init failed: $e');
    }
  }

  /// فحص الساعة عند الإقلاع: يرصد الانحراف ويحدّث الوقت الموثوق للأمام فقط.
  Future<ClockIntegrityReport> checkClock() async {
    final now = DateTime.now();
    final trusted = _lastTrusted;

    if (trusted == null) {
      await trustCurrentTime();
      return ClockIntegrityReport.ok;
    }

    final diff = now.difference(trusted);

    if (diff.isNegative && diff.abs() > backwardTolerance) {
      final drift = diff.abs();
      await _logAnomaly('رجاع ساعة النظام', drift, now, trusted);
      // نبقي الوقت الموثوق كما هو (لا يتراجع) ليبقى القيود الزمنية فعّالة
      return ClockIntegrityReport(
        anomalyDetected: true,
        anomaly: ClockAnomaly.backward,
        drift: drift,
        lastTrustedTime: trusted,
        message: 'تم رصد رجاع ساعة النظام بمقدار ${formatDuration(drift)}.\n'
            'آخر وقت موثّق كان ${formatDateTime(trusted)}.\n'
            'لن يتم تجاوز القيود الزمنية (مثل منع تكرار محاولات الدخول).',
      );
    }

    if (diff > forwardTolerance) {
      final drift = diff;
      await _logAnomaly('قفزة ساعة النظام', drift, now, trusted);
      return ClockIntegrityReport(
        anomalyDetected: true,
        anomaly: ClockAnomaly.forward,
        drift: drift,
        lastTrustedTime: trusted,
        message: 'تم رصد قفزة ساعة النظام للأمام بمقدار ${formatDuration(drift)}.\n'
            'قد تؤثر قفزة الساعة على انتهاءات الاشتراكات وحسابات الفترات.\n'
            'يُنصح بتصحيح ساعة الجهاز ثم الضغط على «اعتماد الوقت الحالي».',
      );
    }

    // الحالة الطبيعية: نُقدّم الوقت الموثوق للأمام فقط
    await trustCurrentTime();
    return ClockIntegrityReport.ok;
  }

  /// اعتماد الوقت الحالي كوقت موثوق (لا يتراجع أبداً).
  Future<void> trustCurrentTime() async {
    final now = DateTime.now();
    if (_lastTrusted != null && _lastTrusted!.isAfter(now)) return;
    _lastTrusted = now;
    try {
      await database.insert(
        'app_settings',
        {'key': lastTrustedKey, 'value': now.toIso8601String()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('[ClockIntegrity] trustCurrentTime failed: $e');
    }
  }

  /// عدد مرات رصد الانحراف (للعرض في الإعدادات).
  Future<int> anomalyCount() async {
    try {
      final rows = await database.query(
        'app_settings',
        where: 'key = ?',
        whereArgs: [anomalyCountKey],
        limit: 1,
      );
      if (rows.isEmpty) return 0;
      return int.tryParse(rows.first['value'] as String? ?? '0') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<void> _logAnomaly(
    String action,
    Duration drift,
    DateTime now,
    DateTime trusted,
  ) async {
    try {
      final count = await anomalyCount();
      await database.insert(
        'app_settings',
        {'key': anomalyCountKey, 'value': '${count + 1}'},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {}

    try {
      await AuditLogService(database: database).log(
        action: action,
        entityType: 'system',
        details: 'انحراف ${formatDuration(drift)} — الحالي: ${formatDateTime(now)} — الموثوق: ${formatDateTime(trusted)}',
      );
    } catch (_) {}
  }

  /// تنسيق المدة بالعربية.
  static String formatDuration(Duration d) {
    if (d.inDays > 0) return '${d.inDays} يوم';
    if (d.inHours > 0) return '${d.inHours} ساعة';
    if (d.inMinutes > 0) return '${d.inMinutes} دقيقة';
    return '${d.inSeconds} ثانية';
  }

  /// تنسيق التاريخ والوقت.
  static String formatDateTime(DateTime d) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }
}
