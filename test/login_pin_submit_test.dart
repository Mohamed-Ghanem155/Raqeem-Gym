import 'package:flutter_test/flutter_test.dart';

import 'package:gym/features/auth/presentation/pages/login_page.dart';

void main() {
  group('isPinManualSubmitEnabled — زر دخول اليدوي للـ PIN القديم', () {
    test('معطّل قبل 4 أرقام', () {
      expect(isPinManualSubmitEnabled(0), isFalse);
      expect(isPinManualSubmitEnabled(1), isFalse);
      expect(isPinManualSubmitEnabled(3), isFalse);
    });

    test('مفعّل عند 4 و5 أرقام (PIN قديم لا يصل للإرسال التلقائي)', () {
      expect(isPinManualSubmitEnabled(4), isTrue);
      expect(isPinManualSubmitEnabled(5), isTrue);
    });

    test('معطّل عند 6 أرقام لأن الإرسال تلقائي عند الرقم السادس', () {
      expect(isPinManualSubmitEnabled(6), isFalse);
      expect(isPinManualSubmitEnabled(7), isFalse);
    });
  });
}
