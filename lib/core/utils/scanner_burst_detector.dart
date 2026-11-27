import 'package:flutter/services.dart';

/// كاشف «دفق» قارئ الباركود/RFID (Keystroke Burst Detection).
///
/// قارئ الباركود يكتب الأحرف بسرعات شديدة (أقل من [burstGapMs] بين ضربة وأخرى)
/// ثم يختم بـ Enter. هذا الكاشف يراقب كل ضربات المفاتيح في الشاشة **دون أن
/// يبتلع الكتابة البشرية أبداً**:
///   - الأحرف: تُسجَّل في المخزن الداخلي فقط والقرار الحالي يُترك للحقل.
///   - Enter: إذا كانت آخر الأحرف دفقة سريعة وطولها ≥ [minBurstLength]
///     نُتمم المسح عبر [onComplete] ونبتلع Enter حتى لا يُسجَّل العضو مرتين
///     (لأن الحقل نفسه أيضاً سيلتقط Enter ويرسل).
///
/// الاستخدام:
/// ```dart
/// final detector = ScannerBurstDetector(onComplete: _registerByCode);
/// HardwareKeyboard.instance.addHandler(detector.handleKeyEvent);
/// // في dispose: HardwareKeyboard.instance.removeHandler(detector.handleKeyEvent);
/// ```
class ScannerBurstDetector {
  ScannerBurstDetector({
    required this.onComplete,
    this.burstGapMs = 150,
    this.minBurstLength = 3,
  });

  /// يُستدعى عند اكتمال دفقة المسح (Enter بعد سلسلة سريعة من ≥ [minBurstLength] رموز).
  final void Function(String code) onComplete;

  /// أقصى فجوة (بالميلي ثانية) بين ضربتين تُحسب نفس الدفقة.
  final int burstGapMs;

  /// أقصر طول كود يُقبل كمسح قارئ (وليس كتابة يدوية ثم Enter).
  final int minBurstLength;

  final StringBuffer _buffer = StringBuffer();
  int _lastKeyMs = 0;

  /// هل كانت آخر ضربة «لحاق سريع» للضربة السابقة؟
  bool _lastWasFast = false;

  /// هل يحوي المخزن دفقة فعلية حالياً؟ (لـ debug فقط)
  int get bufferedChars => _buffer.length;

  /// يُرجع true فقط عندما يُعالج Enter الخاص بقارئ الباركود نفسه.
  bool handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return false;

    final now = DateTime.now().millisecondsSinceEpoch;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.tab) {
      final code = _buffer.toString().trim();
      final valid = _buffer.length >= minBurstLength && _lastWasFast;
      _reset();
      if (valid) {
        onComplete(code);
        return true; // نحن نملك هذا Enter — لا تدعه يسجل مرة ثانية في الحقل
      }
      return false;
    }

    final ch = _charForKey(event);
    if (ch == null) {
      if (now - _lastKeyMs > 1000) _reset();
      return false; // مفاتيح غير طباعية — لا نتدخل
    }

    if (_buffer.isNotEmpty && now - _lastKeyMs <= burstGapMs) {
      _buffer.write(ch);
      _lastWasFast = true;
    } else {
      // بداية مفترضة لكتابة بشرية (فجوة كبيرة) — نخزّن الحرف الأخير فقط ونراقب
      _buffer.clear();
      _buffer.write(ch);
      _lastWasFast = false;
    }
    _lastKeyMs = now;
    return false; // الأحرف نفسها تمر دائماً للحقل — لا نبتلعها أبداً
  }

  String? _charForKey(KeyEvent event) {
    // كتابة بشرية بطيئة مع Ctrl/Alt → اختصارات نظام، لا نتدخل
    if (HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isAltPressed) {
      return null;
    }
    final label = event.logicalKey.keyLabel;
    if (label == 'Shift' || label == 'Control' || label == 'Alt' || label == 'Backspace') return null;
    final c = event.character;
    if (c == null || c.isEmpty || c == '\n' || c == '\r') return null;
    // رموز الباركود الشائعة: أحرف، أرقام، -, _, ., /, + والمسافة.
    if (RegExp(r'^[A-Za-z0-9\-_./+ ]$').hasMatch(c)) return c;
    return null;
  }

  void _reset() {
    _buffer.clear();
    _lastKeyMs = 0;
    _lastWasFast = false;
  }

  void dispose() => _reset();
}
