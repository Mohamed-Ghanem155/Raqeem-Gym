import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../injection_container.dart';
import '../services/external_scanner_service.dart';
import '../services/device_allowlist_service.dart';
import '../services/thermal_printer_service.dart';
import '../utils/input_validators.dart';

/// شاشة تشخيص الأجهزة: منافذ متصلة + بيانات خام + الطابعات.
/// تُستخدم للتحقق على أرض الواقع من الماسح/الميزان/الطابعة/الدرج.
class HardwareDiagnosticsDialog extends StatefulWidget {
  const HardwareDiagnosticsDialog({super.key});

  @override
  State<HardwareDiagnosticsDialog> createState() =>
      _HardwareDiagnosticsDialogState();
}

class _HardwareDiagnosticsDialogState extends State<HardwareDiagnosticsDialog> {
  final List<String> _events = <String>[];
  List<String> _printerNames = <String>[];
  StreamSubscription<String>? _codeSub;
  StreamSubscription<double>? _weightSub;
  bool _loadingPrinters = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final hardware = sl<ExternalScannerService>();
    _codeSub = hardware.codes.listen((code) => _log(' barcode: $code'));
    _weightSub = hardware.weights.listen((w) => _log(' scale: ${w.toStringAsFixed(2)} kg'));
    _refreshPrinters();
  }

  @override
  void dispose() {
    _codeSub?.cancel();
    _weightSub?.cancel();
    super.dispose();
  }

  void _log(String text) {
    if (!mounted) return;
    final time = DateTime.now().toIso8601String().substring(11, 19);
    setState(() {
      _events.insert(0, '$time  $text');
      if (_events.length > 40) _events.removeLast();
    });
  }

  Future<void> _refreshPrinters() async {
    setState(() => _loadingPrinters = true);
    try {
      final printers = await sl<ThermalPrinterService>().availablePrinters();
      if (!mounted) return;
      setState(() => _printerNames = printers.map((p) => p.name).toList());
      _log(' الطابعات: وُجدت ${printers.length} طابعة');
    } catch (e) {
      _log(' الطابعات: تعذّر الكشف عنها على هذا الجهاز');
    } finally {
      if (mounted) setState(() => _loadingPrinters = false);
    }
  }

  Future<void> _testPrint() async {
    setState(() => _busy = true);
    try {
      final ok = await sl<ThermalPrinterService>().printReceipt(
        jobName: 'Hardware diagnostics',
        lines: const ['Raqeem Gym', 'اختبار الطابعة'],
        kickDrawer: false,
        enqueueOnFailure: false,
      );
      _log(ok
          ? ' الطباعة: وصلت إلى الطابعة'
          : ' الطباعة: لم تصل إلى أي طابعة');
    } catch (e) {
      _log(' الطباعة: ${InputValidators.friendlyError(e, fallback: 'لا توجد طابعة حقيقية متصلة')}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openDrawer() async {
    setState(() => _busy = true);
    try {
      final ok = await sl<ThermalPrinterService>().openDrawer();
      _log(ok
          ? ' الدرج: أُرسل أمر الفتح — تأكد أنه فتح فعلًا'
          : ' الدرج: غير متاح — لم يصل أمر الفتح (غير موصول أو غير مدعوم على هذا الجهاز)');
    } catch (e) {
      _log(' الدرج: ${InputValidators.friendlyError(e, fallback: 'لا توجد طابعة حقيقية متصلة لفتح الدرج عبرها')}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showAllowlist() async {
    final service = sl<DeviceAllowlistService>();
    final ids = sl<ExternalScannerService>().deviceIds;
    final comIds = Platform.isWindows
        ? ids.where((id) => id.toUpperCase().startsWith('COM')).toSet()
        : <String>{};
    final btIds = comIds.isEmpty ? ids.toSet() : <String>{};
    final allowedCom = await service.allowedComPorts();
    final allowedBt = await service.allowedBluetoothAddresses();
    var strict = await service.strictMode();
    final selectedCom = strict
        ? comIds.where((id) => allowedCom.contains(id.toUpperCase())).toSet()
        : comIds
            .where((id) => allowedCom.isEmpty || allowedCom.contains(id.toUpperCase()))
            .toSet();
    final selectedBt = strict
        ? btIds.where((id) => allowedBt.contains(id.toUpperCase())).toSet()
        : btIds
            .where((id) => allowedBt.isEmpty || allowedBt.contains(id.toUpperCase()))
            .toSet();

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('الأجهزة المسموحة'),
          content: SizedBox(
            width: 420,
            child: ids.isEmpty
                ? const Text('لا توجد أجهزة متصلة حالياً.')
                : SingleChildScrollView(
                    child: Column(
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('الوضع المتشدد', style: TextStyle(fontSize: 13)),
                          subtitle: const Text(
                            'عند التشغيل: لا يُقرأ إلا من الأجهزة المحددة أدناه.',
                            style: TextStyle(fontSize: 11),
                          ),
                          value: strict,
                          onChanged: (v) => setDialogState(() => strict = v),
                        ),
                        const Divider(height: 8),
                        for (final id in ids)
                          CheckboxListTile(
                            title: Text(id),
                            value: comIds.contains(id)
                                ? selectedCom.contains(id)
                                : selectedBt.contains(id),
                            onChanged: (v) {
                              setDialogState(() {
                                final target = comIds.contains(id)
                                    ? selectedCom
                                    : selectedBt;
                                if (v == true) {
                                  target.add(id);
                                } else {
                                  target.remove(id);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () async {
                await service.setAllowedComPorts(
                  selectedCom.map((e) => e.toUpperCase()).toSet(),
                );
                await service.setAllowedBluetoothAddresses(
                  selectedBt.map((e) => e.toUpperCase()).toSet(),
                );
                await service.setStrictMode(strict);
                if (context.mounted) Navigator.pop(ctx);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final devices = sl<ExternalScannerService>().connectedDevices;

    return AlertDialog(
      title: const Text('تشخيص الأجهزة'),
      content: SizedBox(
        width: 540,
        height: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'المنصة: ${Platform.operatingSystem}  •  منافذ متصلة: ${devices.length}',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 6),
            Text(
              devices.isEmpty ? 'لا توجد أجهزة متصلة' : devices.join('  •  '),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const Divider(),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _loadingPrinters ? null : _refreshPrinters,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('تحديث الطابعات'),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _testPrint,
                  icon: const Icon(Icons.print, size: 16),
                  label: const Text('اختبار طباعة'),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _openDrawer,
                  icon: const Icon(Icons.lock_open, size: 16),
                  label: const Text('فتح درج'),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _showAllowlist,
                  icon: const Icon(Icons.devices_other, size: 16),
                  label: const Text('الأجهزة المسموحة'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'الطابعات: ${_printerNames.isEmpty ? 'لا يوجد' : _printerNames.take(4).join(' | ')}',
              style: const TextStyle(fontSize: 11, color: Colors.grey),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const Divider(),
            const Text('البيانات اللحظية (خام):',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: _events.isEmpty
                    ? const Text(
                        'في انتظار أول مسح/وزن...',
                        style: TextStyle(color: Colors.greenAccent, fontSize: 11),
                      )
                    : ListView.builder(
                        itemCount: _events.length,
                        itemBuilder: (context, i) => Text(
                          _events[i],
                          style: const TextStyle(
                            color: Colors.greenAccent,
                            fontFamily: 'monospace',
                            fontSize: 11,
                          ),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إغلاق'),
        ),
      ],
    );
  }
}
