// أداة إصدار مفاتيح ترخيص موديول CRM.
//
// الاستخدام:
//   dart run tool/generate_crm_key.dart            -> يطبع مفتاحاً صحيحاً
//   dart run tool/generate_crm_key.dart VIP 5      -> يطبع 5 مفاتيح ببادئة VIP
//
// المفاتيح المولّدة متوافقة مع التحقق داخل التطبيق
// (lib/core/services/crm_license_key_validator.dart).

// ignore_for_file: avoid_print
import 'dart:math';

const String alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';

String computeCheckChar(String body) {
  var sum = 0;
  for (final code in body.codeUnits) {
    sum += code;
  }
  final mod = sum % 36;
  return String.fromCharCode(mod < 10 ? 48 + mod : 55 + (mod - 10));
}

String generateKey(String prefix, Random random) {
  final buffer = StringBuffer();
  for (var i = 0; i < 12; i++) {
    buffer.write(alphabet[random.nextInt(alphabet.length)]);
  }
  final body = buffer.toString();
  final check = computeCheckChar(body.substring(0, 11));
  final p = prefix.toUpperCase() == 'VIP' ? 'VIP' : 'CRM';
  return '$p-${body.substring(0, 4)}-${body.substring(4, 8)}-${body.substring(8, 11)}$check';
}

void main(List<String> args) {
  final prefix = args.isNotEmpty ? args.first : 'CRM';
  final count = args.length > 1 ? (int.tryParse(args[1]) ?? 1) : 1;
  final random = Random.secure();

  for (var i = 0; i < count; i++) {
    print(generateKey(prefix, random));
  }
}
