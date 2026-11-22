import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// النغمات الصوتية الفورية للبوابة والباركود.
///
/// على ويندوز تُستخدم نغمات [Console]::Beep مباشرة (فورية وبدون أي ملف صوتي).
/// الأنواع الأربعة للدخول:
///   1) playSuccess      — دخول سليم (عضو نشط)          → نغمة ترحيبية صاعدة
///   2) playExpiringSoon — اشتراك أوشك على الانتهاء      → تنبيه لطيف قصير
///   3) playRejection    — اشتراك منتهي أو مجمد          → رفض منخفض متكرر
///   4) playDuplicate    — تكرار دخول في نفس اليوم       → ثلاث نقرات سريعة
class AudioFeedbackService {
  static bool isMuted = false;

  static void _beep(String command) {
    try {
      if (Platform.isWindows) {
        Process.run(
          'powershell',
          ['-WindowStyle', 'Hidden', '-NoProfile', '-Command', command],
          runInShell: true,
        ).ignore();
      } else {
        // أندرويد / iOS: نغمة نظام + اهتزاز خفيف (بديل نغمات Windows)
        SystemSound.play(SystemSoundType.alert);
        HapticFeedback.mediumImpact().ignore();
      }
    } catch (e) {
      debugPrint('[AudioFeedbackService] Error playing sound: $e');
    }
  }

  /// 1) دخول سليم: نغمة ترحيبية صاعدة (523 → 784 → 1046 هرتز)
  static void playSuccess() {
    if (isMuted) return;
    _beep('[Console]::Beep(523, 90); [Console]::Beep(784, 90); [Console]::Beep(1046, 170)');
  }

  /// 2) اشتراك أوشك على الانتهاء (1–3 أيام): تنبيه لطيف
  static void playExpiringSoon() {
    if (isMuted) return;
    _beep('[Console]::Beep(880, 110); Start-Sleep -Milliseconds 80; [Console]::Beep(880, 110)');
  }

  /// 3) اشتراك منتهي أو مجمّد: رفض منخفض متكرر
  static void playRejection() {
    if (isMuted) return;
    _beep('[Console]::Beep(392, 120); Start-Sleep -Milliseconds 90; [Console]::Beep(370, 120); Start-Sleep -Milliseconds 90; [Console]::Beep(349, 220)');
  }

  /// 4) تكرار الدخول في نفس اليوم/الوردية: ثلاث نقرات قصيرة متساوية
  static void playDuplicate() {
    if (isMuted) return;
    _beep('[Console]::Beep(700, 60); Start-Sleep -Milliseconds 50; [Console]::Beep(700, 60); Start-Sleep -Milliseconds 50; [Console]::Beep(700, 60)');
  }

  /// تنبيه عام (انتهاء وشبه): منخفضان
  static void playWarning() {
    if (isMuted) return;
    _beep('[Console]::Beep(450, 180); Start-Sleep -Milliseconds 60; [Console]::Beep(300, 260)');
  }

  /// رديف للرفض مع إبقاء التوافق مع الكود القديم
  static void playError() {
    playRejection();
  }
}
