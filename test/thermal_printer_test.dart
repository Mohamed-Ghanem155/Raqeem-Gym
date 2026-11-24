import 'package:flutter_test/flutter_test.dart';
import 'package:gym/core/services/thermal_printer_service.dart';

void main() {
  group('كشف طابعة الإيصالات تلقائياً', () {
    test('يتعرف على أسماء Xprinter المختلفة ويستبعد الطابعات الوهمية', () {
      expect(ThermalPrinterService.isThermalPrinterName('XP-80'), isTrue);
      expect(ThermalPrinterService.isThermalPrinterName('XP-80 (300DPI)'), isTrue);
      expect(ThermalPrinterService.isThermalPrinterName('Xprinter POS-80'), isTrue);
      expect(ThermalPrinterService.isThermalPrinterName('XP-58 Printer'), isTrue);
      expect(ThermalPrinterService.isThermalPrinterName('Microsoft Print to PDF'), isFalse);
      expect(ThermalPrinterService.isThermalPrinterName('OneNote'), isFalse);
      expect(ThermalPrinterService.isThermalPrinterName('Microsoft XPS Document Writer'), isFalse);
    });

    test('OneNote يُصنَّف طابعة وهمية ويُستبعد حتى لو كانت الوحيدة', () {
      expect(ThermalPrinterService.isVirtualPrinterName('Microsoft OneNote 2016'), isTrue);
      expect(ThermalPrinterService.isVirtualPrinterName('OneNote'), isTrue);
      expect(ThermalPrinterService.isVirtualPrinterName('Microsoft Print to PDF'), isTrue);
      expect(ThermalPrinterService.isVirtualPrinterName('XP-80'), isFalse);
    });
  });

  test('رسالة غياب الطابعة واضحة للمستخدم', () {
    expect(
      const NoPrinterConnectedException().toString(),
      contains('لا توجد طابعة متصلة'),
    );
  });

  group('أوامر ESC/POS للقص وفتح الدرج', () {
    test('قص جزئي + فتح درج على المنفذ 2', () {
      expect(
        ThermalPrinterService.trailingCommands(
          kickDrawer: true,
          cutPaper: true,
          drawerPort: 2,
        ),
        [
          0x1B, 0x40, // ESC @
          0x1B, 0x64, 0x03, // ESC d 3
          0x1D, 0x56, 0x01, // GS V 1
          0x1B, 0x70, 0x01, 0x19, 0xFA, // ESC p 1 25 250
        ],
      );
    });

    test('فتح درج فقط على المنفذ 1 بدون قص (ورق 58mm)', () {
      expect(
        ThermalPrinterService.trailingCommands(
          kickDrawer: true,
          cutPaper: false,
        ),
        [0x1B, 0x40, 0x1B, 0x70, 0x00, 0x19, 0xFA],
      );
    });

    test('بدون أوامر ذيل عندما لا يُطلب قص ولا درج', () {
      expect(
        ThermalPrinterService.trailingCommands(
          kickDrawer: false,
          cutPaper: false,
        ),
        [0x1B, 0x40],
      );
    });
  });
}
