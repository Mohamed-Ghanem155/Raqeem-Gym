import 'dart:convert';

import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/services/licensing_service.dart';

/// مفتاح اختبار فقط — لا علاقة له بمفتاح الإصدار، ولا يوقّع أي ترخيص حقيقي.
const _testPrivateKey = '''-----BEGIN PRIVATE KEY-----
MIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQCs9ZzLCNW3do8d
t5XL5dUQwf51ekMm3zkP2qTbLlMROCeAGcuhOYUka431/Vj3EHva2W8YpfBvZWyI
nA70rIHJWW3D7Tn776KzswLjcdWnGvDwgOD66nw/SGLcNR4dBMPVG+U2Hj1DU06t
nKOhk8v2IYBTehw98cMlPjhEKhgSFWkFCKt6EqqOmDiuV+UuftQL1iaRhneQGqtu
PCYpMG7m8Hh1SINYbH2d9ldve5y1InxfbQ2xmO0Jm9cq1kxaQpgHD0BU5zUDPyV1
hlBqEObo0uTWg4GPhxvKntTiqArDXILhDy8uU0ETkVUYoSTLFWd9+43FE9I2uKIa
Ls/Jjiw9AgMBAAECggEADCwX7gkP42K+ZTjBm9EvusdwVUu2tKJilW1Ni1haA7z4
OLF4DX9rEZpZKg37qB2andcOFMW+41QXvJCBE/KdCrLWwQJtwX+Gq49mXWPqRaGl
gcOMMdR1TI3XWUiKtz+Z2aJmMfYUWSvgfmLm+Cza3pZSfe161dgxI+qaUp/ExGbs
ODd8VcGzlniAG3UPBSUut8Y22uptbeZ6iXo15Ezz3/kGlcUreJT9C57EDW7jfo6R
kzZZOxy2zbsJnlzxXlRan/VKbLdQx9NZ4KLeiCHtfovi1Af5gOv1uxxZ1Om5tAiq
wdygCs1qHysjiBRNyT+6puujJ+xWwI+0dgZOY1fdMQKBgQDSzqKTYyCqT0ie+9ei
sjBnBGWdk7zCZ+N+aa5l08y/W5cc9ERXlNArw+vSF4kUGxmfiw5y5OOWi5IV8nYw
YUyGWRNWodEHlTZfgdlstzFZW1Zzia+YpyRz+5YvE7gIosi6mekia+DoxO2MEoid
rUVygEtZlIZsm7Mxxw7nHlcXkQKBgQDSCdhcX9INjw1LzJtKpbOMbtyi9c6vEzZV
OCGbulGfiRQyH3eUMgnvDETm4aSjIsQgg/Kt+oQxg//wWVPmOqqAnZLEMS3gxTz6
Sw2jWu3IY4R/Zx66TcCTBLdA9MZDODANdmc7LdmZ5RVyc+DymQRtkN6rr+vXenFL
35PVpngr7QKBgQCoEj1GW0Mg5gNVVh8PRRgYGkZWAwL80E1tbR6xatMUQhbR6+JN
HYV3T0ZGA6Oz1wNv0zNa4Siez3pSazRV0E1t07j6WhtI+2sVbHaIGeqLfqoHhd/t
Sl1i51RPBl606+wz8iAQ5Ie1rcRi6Cfp5sq2xpjMvAEMuHp/FmDIXcU8MQKBgQC4
bM6e5cAiCa7qFKFynSaXs6xmJqGx1pPJpjzUaXhMNegWzsyHwpw4WzSQ6iZO3DMM
Pe+z1hmHBNmRaE4kBPU7c6CwRmJ7T5ToTUiPXEMXxlJML/aqLaVfMi/aiFMiKM8A
syuXqf28hIsdcSRev/9EWYU7iX/zN18N+SXs3nv8TQKBgH7G7z4j6HxDZArjTuCH
ouiQTFGqIAAg6hfUZhEb/7FE8VQelwLkcdhP3qWZhv4LDjJ5n8NiBehftj1lQ7+X
U4R+W6Xo5Kgk4MPX3vduXSTIQRqLZx94Sy5o5woeExKs3wL4ximlYlBMqiQSmly0
jaQ/6kYSOXB4rEfOtpV6H74g
-----END PRIVATE KEY-----''';

const _testPublicKey = '''-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEArPWcywjVt3aPHbeVy+XV
EMH+dXpDJt85D9qk2y5TETgngBnLoTmFJGuN9f1Y9xB72tlvGKXwb2VsiJwO9KyB
yVltw+05+++is7MC43HVpxrw8IDg+up8P0hi3DUeHQTD1RvlNh49Q1NOrZyjoZPL
9iGAU3ocPfHDJT44RCoYEhVpBQirehKqjpg4rlflLn7UC9YmkYZ3kBqrbjwmKTBu
5vB4dUiDWGx9nfZXb3uctSJ8X20NsZjtCZvXKtZMWkKYBw9AVOc1Az8ldYZQahDm
6NLk1oOBj4cbyp7U4qgKw1yC4Q8vLlNBE5FVGKEkyxVnffuNxRPSNriiGi7PyY4s
PQIDAQAB
-----END PUBLIC KEY-----''';

/// مفتاح ثانٍ لتوقيع رخصة «مزوّرة» يجب رفضها.
const _otherPrivateKey = '''-----BEGIN PRIVATE KEY-----
MIIEugIBADANBgkqhkiG9w0BAQEFAASCBKQwggSgAgEAAoIBAQDHJTGLCGb0JErm
h+3ilgdxbye+doZg+ZmclkW8bVgVgocLI6Vqt0gZmfgTuBzUny7Zq7ccOOEiqSuL
MhE9R+8aQ+Kpbng5bkT1DSVnk9R5eXQEvh0N9QadQ5N/K5WEaLypvLE818MSJZzX
yoVnbZL7+SgfKFCvKHsVrMiuufUxS68o6+vIhwMwk1rz5vLL6ALN0KEsmWIqeKJq
5hJjL+PKww7l7/vP77goTk2l6QhktPgeEKEHKG7Y5gilHDliTbqUa+9IchaLqhsN
0+LEt9llgwvaXS8sPuVwpC9RMVpndK26eROhm2J/CKvE21xl8EI6/fKiU8yiHepe
xIogm1CXAgMBAAECggEAJjkyWDBFqoiow7TFaR9I0HH4W+teAZEG9fI18mO+a2qB
RxcRcfk54ogWAJrvFbR0Bp2Z6NXWCJQV4oK6oluDPjRXdhPZCZTrsWlTi5zpRGOW
bC6dXwdvvJGy5s7TxPVheObZ0gbLz1je0OBzWJXEh46cL9bKHcSUU2W1oyvYLxyz
kniq4NA5+4WitqcUO20tzrDTiSt2wlWjCYO3V4Qh//SVYkrpUAy2pzEQbUhRHNB5
ROZvNmt9nxZJ+PaLWwR8bF9KxNdI8pRyTyNdrux6s5iedb3K1kQuGi3b/WMt6Vrx
jUCI1fbBx6Lutjfq1+SwKfg3nw/k4r+p2t9FoFoPiQKBgQD7vUicGI+bSE35TA34
VkaTduyW3/EtPG0jK4DtoxnqAnyerQejjw11LxyCbSvpnI2BhnJnOVN+38051rGA
Fk3RTKfckcNVqZ9GeKfyeJvi/Tr13JTxL56JDqH68MxOavV8euEkc94IX+tGVGEZ
biTn8/Pd//Pw3zu2HpDPQsNVzQKBgQDKhAjL5wPIn0dE9E/aZVIe7wuO2RoYMqQv
ltmY2ahp6qg4R2RK7JFKHmHZ6ITR/lFN0iJipvd5DFSuLYyPyfpYqpPgzy9BoOjt
YQ7xC15BLUGNTdwX40nhXy44n/1E4L2SPTXrljDz/YVDOcKhPUiS0hJ+eeKTj9TH
vybBh3Vb8wJ/W3Nn7Uz+3mpl6Sq36H9vJCMPz7+K3eQVwbEMJUgbIefFXd995u0Q
9oEm2jrOuQ8mWOd+qAErU+v5oglcciuoGWC/mmFZlMUKF4+9c1hdSRi1UpvPf87M
yP2H2qGflt1EUPRS1etBvckar3H31EUvIxR8gyl4dQijqIVyFdkrHQKBgFSCDHmq
CTYq4T6xBLGKHl6yOgx+JBl86G7DcEIMce7g8RmrEPsDBQ3857BbCzHmAl+LFLY+
Hn7w2lVkxIcsLb/aTqM9Ueb9ErYcDnQf3lEsZXJlzzZYrnfRlCQk/zdC4VipGlsY
7Yyjeny3GbTXMfWym+0TR610E8LWzYFs2VhpAoGABXLyAG8UKTy+9SNZVv/bd49f
dKYbtWwi2PUoIE+KPk9VJQp4B2SSqyACpi9FORXIjrkPXCUBt6YFIZqOcZ3gGvuF
ZdrgG/XNKaCkXmc5UOnwm3flBHf6Pf07hGF91L4gsueQCKSsBnSKStwgyuYy1h72
XVW5241JI/mPRqsalWs=
-----END PRIVATE KEY-----''';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  const machineId = 'TEST-PC-0001';
  late Database db;
  late LicensingService service;

  setUp(() async {
    db = await databaseFactory.openDatabase(inMemoryDatabasePath);
    await db.execute(
      'CREATE TABLE app_settings (key TEXT PRIMARY KEY, value TEXT)',
    );
    await db.execute(
      'CREATE TABLE app_license (id INTEGER PRIMARY KEY, licenseToken TEXT, activatedAt TEXT)',
    );
    await db.insert('app_settings', {
      'key': 'installation_machine_id',
      'value': machineId,
    });
    service = LicensingService(database: db, publicKeyPem: _testPublicKey);
  });

  tearDown(() async {
    await db.close();
  });

  String sign(Map<String, dynamic> payload, {String key = _testPrivateKey}) {
    return JWT(payload).sign(
      RSAPrivateKey(key),
      algorithm: JWTAlgorithm.RS256,
      noIssueAt: true,
    );
  }

  Map<String, dynamic> validPayload({
    String app = 'gym',
    String tier = 'premium',
    String machine = machineId,
    int days = 365,
  }) {
    final now = DateTime.now();
    return {
      'app': app,
      'tier': tier,
      'machine_id': machine,
      'client': 'Test Gym',
      'iat': now.millisecondsSinceEpoch ~/ 1000,
      'exp': now.add(Duration(days: days)).millisecondsSinceEpoch ~/ 1000,
    };
  }

  test('رخصة صالحة (app=gym) تُقبل كـ PRO', () {
    final info = service.verifyToken(sign(validPayload()), machineId);
    expect(info.status, LicenseStatus.active);
    expect(info.tier, LicenseTier.premium);
    expect(info.isPremium, isTrue);
    expect(info.daysRemaining, greaterThan(360));
  });

  test('باقة standard تُقبل لكنها ليست PRO', () {
    final info = service.verifyToken(
      sign(validPayload(tier: 'standard')),
      machineId,
    );
    expect(info.status, LicenseStatus.active);
    expect(info.isPremium, isFalse);
    expect(info.isStandard, isTrue);
  });

  test('رخصة بدون حقل app مرفوضة', () {
    final payload = validPayload()..remove('app');
    final info = service.verifyToken(sign(payload), machineId);
    expect(info.status, LicenseStatus.invalidSignature);
    expect(info.isValid, isFalse);
  });

  test('رخصة تطبيق آخر (pharmacy) مرفوضة على الجيم', () {
    final info = service.verifyToken(
      sign(validPayload(app: 'pharmacy')),
      machineId,
    );
    expect(info.status, LicenseStatus.invalidSignature);
    expect(info.isValid, isFalse);
  });

  test('رخصة موقّعة بمفتاح مختلف مرفوضة', () {
    final info = service.verifyToken(
      sign(validPayload(), key: _otherPrivateKey),
      machineId,
    );
    expect(info.status, LicenseStatus.invalidSignature);
  });

  test('رخصة جهاز آخر مرفوضة', () {
    final info = service.verifyToken(
      sign(validPayload(machine: 'OTHER-MACHINE')),
      machineId,
    );
    expect(info.status, LicenseStatus.machineMismatch);
    expect(info.isValid, isFalse);
  });

  test('رخصة منتهية تُرفض برسالة انتهاء', () {
    final info = service.verifyToken(
      sign(validPayload(days: -1)),
      machineId,
    );
    expect(info.status, LicenseStatus.expired);
    expect(info.isValid, isFalse);
  });

  test('باقة غير معروفة داخل الرخصة مرفوضة', () {
    final info = service.verifyToken(
      sign(validPayload(tier: 'platinum')),
      machineId,
    );
    expect(info.status, LicenseStatus.invalidSignature);
  });

  test('التوكن المزوّر نصياً مرفوض', () {
    final token = sign(validPayload());
    final parts = token.split('.');
    final payload = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    ) as Map<String, dynamic>;
    payload['tier'] = 'premium';
    payload['machine_id'] = 'ATTACKER';
    final forgedPayload =
        base64Url.encode(utf8.encode(jsonEncode(payload))).replaceAll('=', '');
    final forged = '${parts[0]}.$forgedPayload.${parts[2]}';

    final info = service.verifyToken(forged, machineId);
    expect(info.status, LicenseStatus.invalidSignature);
  });

  test('activateLicense يحفظ الرخصة ويعيد PRO', () async {
    final token = sign(validPayload());
    final info = await service.activateLicense(token);

    expect(info.status, LicenseStatus.active);
    expect(info.isPremium, isTrue);

    final rows = await db.query('app_license', where: 'id = 1');
    expect(rows, hasLength(1));
    expect(rows.first['licenseToken'], token);
  });

  test('activateLicense لا يحفظ رخصة مرفوضة', () async {
    final info = await service.activateLicense(
      sign(validPayload(app: 'pharmacy')),
    );

    expect(info.isValid, isFalse);
    expect(await db.query('app_license'), isEmpty);
  });
  Map<String, dynamic> resetPayload({
    String app = 'gym',
    String machine = machineId,
    String? mid,
    String purpose = 'password_reset',
    int lifetimeDays = 3,
    String jti = '123e4567-e89b-42d3-a456-426614174000',
  }) {
    final now = DateTime.now();
    return {
      'app': app,
      'machine_id': machine,
      'mid': mid ?? machine,
      'iat': now.millisecondsSinceEpoch ~/ 1000,
      'exp': now.add(Duration(days: lifetimeDays)).millisecondsSinceEpoch ~/ 1000,
      'jti': jti,
      'purpose': purpose,
    };
  }

  test('كود إعادة تعيين المورّد الصالح يُقبل ويعيد jti', () {
    final token = sign(resetPayload());
    expect(service.verifyPasswordResetToken(token, machineId),
        '123e4567-e89b-42d3-a456-426614174000');
  });

  test('كود إعادة تعيين منتهٍ أو طويل العمر مرفوض', () {
    expect(
      service.verifyPasswordResetToken(
        sign(resetPayload(lifetimeDays: -1)),
        machineId,
      ),
      isNull,
    );
    expect(
      service.verifyPasswordResetToken(
        sign(resetPayload(lifetimeDays: 8)),
        machineId,
      ),
      isNull,
    );
  });

  test('كود إعادة تعيين لجهاز آخر أو mid مختلف مرفوض', () {
    expect(
      service.verifyPasswordResetToken(
        sign(resetPayload(machine: 'OTHER-MACHINE')),
        machineId,
      ),
      isNull,
    );
    expect(
      service.verifyPasswordResetToken(
        sign(resetPayload(mid: 'OTHER-MACHINE')),
        machineId,
      ),
      isNull,
    );
  });

  test('غرض خاطئ أو تطبيق خاطئ أو claims ترخيص إضافية مرفوضة', () {
    expect(
      service.verifyPasswordResetToken(
        sign(resetPayload(purpose: 'license')),
        machineId,
      ),
      isNull,
    );
    expect(
      service.verifyPasswordResetToken(
        sign(resetPayload(app: 'pharmacy')),
        machineId,
      ),
      isNull,
    );
    final withTier = resetPayload()..['tier'] = 'premium';
    expect(service.verifyPasswordResetToken(sign(withTier), machineId), isNull);
  });

  test('توكن الترخيص لا يعمل ككود إعادة تعيين', () {
    expect(
      service.verifyPasswordResetToken(sign(validPayload()), machineId),
      isNull,
    );
  });

  test('كود إعادة التعيين لا يعمل كترخيص', () {
    final info = service.verifyToken(sign(resetPayload()), machineId);
    expect(info.status, LicenseStatus.invalidSignature);
    expect(info.isValid, isFalse);
  });

  test('حالة مهلة قديمة مخزنة لا تمنح الدخول بدون ترخيص أو تجربة', () async {
    // بقايا إصدار سابق على جهاز العميل: مفاتيح المهلة الانتقالية في
    // الإعدادات يجب أن تبقى خاملة تماماً ولا تجعل البرنامج قابلاً للعمل.
    final now = DateTime.now().toIso8601String();
    await db.insert('app_settings',
        {'key': 'license_enforcement_v1_at', 'value': now});
    await db.insert('app_settings',
        {'key': 'license_grace_started_at', 'value': now});
    await db.insert('app_settings',
        {'key': 'license_grace_sig', 'value': 'legacy-signature'});
    await db.insert('app_license', {
      'id': 1,
      'licenseToken': sign(validPayload(days: -1)),
      'activatedAt': now,
    });

    final info = await service.validateLicense();
    expect(info.status, LicenseStatus.expired);
    expect(info.isUsable, isFalse);
    expect(info.isPremium, isFalse);
  });

  test('بدون ترخيص وبدون تجربة: غير قابل للعمل وغير PRO', () {
    const info = LicenseInfo(
      status: LicenseStatus.unlicensed,
      machineId: machineId,
    );
    expect(info.isUsable, isFalse);
    expect(info.isPremium, isFalse);

    const trial = LicenseInfo(
      status: LicenseStatus.unlicensed,
      machineId: machineId,
      isTrialMode: true,
    );
    expect(trial.isUsable, isTrue);
  });
}
