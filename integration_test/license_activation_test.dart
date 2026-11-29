import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:gym/core/database/database_helper.dart';
import 'package:gym/core/services/licensing_service.dart';
import 'package:gym/injection_container.dart' as di;
import 'package:gym/main.dart' as app;

/// Ø§Ø®ØªØ¨Ø§Ø± ØªÙØ¹ÙŠÙ„ ØªØ±Ø§Ø®ÙŠØµ Ø¨Ø±Ù†Ø§Ù…Ø¬ MG-Raqeem Gym Ø§Ù„Ø­Ù‚ÙŠÙ‚ÙŠ Ø¹Ù„Ù‰ Ù†Ø³Ø®Ø© Ù…Ø¤Ù‚ØªØ© Ù…Ù† Ù‚Ø§Ø¹Ø¯Ø© Ø§Ù„Ø¨ÙŠØ§Ù†Ø§Øª.
///
/// ÙŠÙ…Ø±Ø± Ù…ÙØªØ§Ø­ ØªØ±Ø®ÙŠØµ RSA Ø­Ù‚ÙŠÙ‚ÙŠ Ù„ÙŠÙˆÙ… ÙˆØ§Ø­Ø¯ Ù…Ù† Ø®Ù„Ø§Ù„ GYM_TEST_LICENSE_TOKEN.
/// Ù‚Ø§Ø¹Ø¯Ø© Ø§Ù„Ø¨ÙŠØ§Ù†Ø§Øª Ø§Ù„Ø­Ù‚ÙŠÙ‚ÙŠØ© Ù„Ø§ ØªÙÙ„Ù…Ø³.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpUntil(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 45),
    String? reason,
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 250));
      if (finder.evaluate().isNotEmpty) return;
    }
    fail('Ø§Ù†ØªÙ‡Øª Ø§Ù„Ù…Ù‡Ù„Ø© Ø£Ø«Ù†Ø§Ø¡ Ø§Ù†ØªØ¸Ø§Ø±: ${reason ?? 'Ø¹Ù†ØµØ± ØºÙŠØ± Ù…Ø­Ø¯Ø¯'}');
  }

  testWidgets('ØªÙˆÙ„ÙŠØ¯ ØªØ±Ø®ÙŠØµ ÙŠÙˆÙ… ÙˆØ§Ø­Ø¯ ÙˆØªÙØ¹ÙŠÙ„Ù‡ Ù…Ù† Ù†Ø§ÙØ°Ø© Ø§Ù„ØªÙØ¹ÙŠÙ„', (tester) async {
    final token = Platform.environment['GYM_TEST_LICENSE_TOKEN'];
    expect(token, isNotNull, reason: 'Ù…Ø±Ø± GYM_TEST_LICENSE_TOKEN Ø¹Ø¨Ø± Ø§Ù„Ø¨ÙŠØ¦Ø©');
    expect(token!.length, greaterThan(100), reason: 'GYM_TEST_LICENSE_TOKEN ØºÙŠØ± ØµØ§Ù„Ø­');

    // â”€â”€ Ù†Ø³Ø®Ø© Ù…Ø¤Ù‚ØªØ© Ø¨Ø¯ÙˆÙ† Ø£ÙŠ ØªØ±Ø®ÙŠØµ Ù…Ø³Ø¨Ù‚ â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
    final srcPath = Platform.environment['GYM_DB_SOURCE'];
    if (srcPath == null || srcPath.isEmpty) return;
    final src = File(srcPath);
    expect(src.existsSync(), isTrue, reason: 'Ù‚Ø§Ø¹Ø¯Ø© Ø¨ÙŠØ§Ù†Ø§Øª Ø§Ù„Ù…Ø³ØªØ®Ø¯Ù… ØºÙŠØ± Ù…ÙˆØ¬ÙˆØ¯Ø©');
    final tempDir = Directory.systemTemp.createTempSync('gym_license_audit_');
    final dst = File('${tempDir.path}${Platform.pathSeparator}gym_database.db');
    src.copySync(dst.path);

    databaseFactory = databaseFactoryFfi;
    final tempDb = await databaseFactory.openDatabase(dst.path);
    await tempDb.delete('app_license');
    await tempDb.delete('app_settings', where: 'key = ?', whereArgs: [LicensingService.trialSettingKey]);
    await tempDb.close();
    DatabaseHelper.pathOverride = dst.path;

    // â”€â”€ ØªØ´ØºÙŠÙ„ Ø§Ù„ØªØ·Ø¨ÙŠÙ‚ ÙˆØ¥Ø¯Ø®Ø§Ù„ PIN â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
    app.main();
    await pumpUntil(tester, find.text('1'), timeout: const Duration(seconds: 90), reason: 'Ø´Ø§Ø´Ø© ØªØ³Ø¬ÙŠÙ„ Ø§Ù„Ø¯Ø®ÙˆÙ„');
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('1'));
      await tester.pump(const Duration(milliseconds: 300));
    }
    await pumpUntil(tester, find.text('ØªÙØ¹ÙŠÙ„ ØªØ±Ø®ÙŠØµ Ø¨Ø±Ù†Ø§Ù…Ø¬ MG-Raqeem Gym ðŸ”'), reason: 'Ù†Ø§ÙØ°Ø© ØªÙØ¹ÙŠÙ„ Ø§Ù„Ø¨Ø±Ù†Ø§Ù…Ø¬');

    // â”€â”€ ØªÙØ¹ÙŠÙ„ Ø§Ù„ÙƒÙˆØ¯ Ø§Ù„Ù…ÙˆÙ„Ø¯ Ù„ÙŠÙˆÙ… ÙˆØ§Ø­Ø¯ â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
    final tokenField = find.byType(TextField);
    expect(tokenField, findsOneWidget, reason: 'Ø­Ù‚Ù„ ÙƒÙˆØ¯ Ø§Ù„ØªØ±Ø®ÙŠØµ ØºÙŠØ± Ù…ÙˆØ¬ÙˆØ¯');
    await tester.enterText(tokenField, token);
    await tester.tap(find.textContaining('ØªÙØ¹ÙŠÙ„ Ø§Ù„Ø¨Ø±Ù†Ø§Ù…Ø¬ Ø§Ù„Ø¢Ù†'));
    await pumpUntil(
      tester,
      find.textContaining('ØªÙ… ØªÙØ¹ÙŠÙ„'),
      reason: 'Ù„Ù… ØªØ¸Ù‡Ø± Ø±Ø³Ø§Ù„Ø© Ù†Ø¬Ø§Ø­ ØªÙØ¹ÙŠÙ„ Ø§Ù„Ø¨Ø±Ù†Ø§Ù…Ø¬',
    );

    // Ù†Ù†ØªØ¸Ø± Ø¥ØºÙ„Ø§Ù‚ Ø§Ù„Ù†Ø§ÙØ°Ø© ØªÙ„Ù‚Ø§Ø¦ÙŠØ§Ù‹ ÙˆÙŠØ¹ÙˆØ¯ Ø§Ù„ØªØ·Ø¨ÙŠÙ‚ Ù„Ù„ÙˆØ§Ø¬Ù‡Ø© Ø§Ù„Ø±Ø¦ÙŠØ³ÙŠØ©.
    await pumpUntil(tester, find.text('Ù„ÙˆØ­Ø© Ø§Ù„ØªØ­ÙƒÙ…'), reason: 'Ø§Ù„Ø´Ø§Ø´Ø© Ø§Ù„Ø±Ø¦ÙŠØ³ÙŠØ© Ø¨Ø¹Ø¯ Ø§Ù„ØªÙØ¹ÙŠÙ„');
    final license = di.sl<LicensingService>().current;
    expect(license.status, LicenseStatus.active, reason: 'Ù„Ù… ÙŠØªÙØ¹Ù„ Ø§Ù„ØªØ±Ø®ÙŠØµ');
    expect(license.tier, LicenseTier.premium, reason: 'Ø§Ù„ØªØ±Ø®ÙŠØµ Ù„ÙŠØ³ VIP/premium');
    expect(license.expiryDate, isNotNull, reason: 'Ù„Ø§ ÙŠÙˆØ¬Ø¯ ØªØ§Ø±ÙŠØ® Ø§Ù†ØªÙ‡Ø§Ø¡ Ù„Ù„ØªØ±Ø®ÙŠØµ');
    expect(license.expiryDate!.isAfter(DateTime.now()), isTrue, reason: 'Ø§Ù„ØªØ±Ø®ÙŠØµ Ù…Ù†ØªÙ‡ÙŠ');
    debugPrint('[LICENSE-AUDIT] one-day premium license activated; daysRemaining=${license.daysRemaining}');
  });
}

