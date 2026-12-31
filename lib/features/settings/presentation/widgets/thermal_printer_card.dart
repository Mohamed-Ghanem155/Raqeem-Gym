import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../../../core/services/thermal_printer_service.dart';
import '../../../../core/utils/input_validators.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../../../core/widgets/hardware_diagnostics_dialog.dart';
import '../../../../injection_container.dart';

/// بطاقة إعداد طابعة الإيصالات والدرج: الكشف تلقائي، اختبار طباعة،
/// منفذ فتح الدرج، قص الورق، وعرض الورق (58/80mm).
class ThermalPrinterCard extends StatefulWidget {
  const ThermalPrinterCard({super.key});

  @override
  State<ThermalPrinterCard> createState() => _ThermalPrinterCardState();
}

class _ThermalPrinterCardState extends State<ThermalPrinterCard> {
  final _service = sl<ThermalPrinterService>();

  List<Printer> _printers = [];
  String? _selected;
  int _drawerPort = 1;
  int _paperWidth = 80;
  bool _autoCut = true;
  bool _loading = true;
  bool _testing = false;
  final TextEditingController _networkCtrl = TextEditingController();
  int _pending = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool refresh = false}) async {
    setState(() => _loading = true);
    final printers = await _service.availablePrinters();
    final detected = await _service.detectPrinter(refresh: refresh);
    final port = await _service.drawerPort();
    final paper = await _service.paperWidth();
    final cut = await _service.autoCutEnabled();
    final network = await _service.networkPrinter();
    final pending = await _service.pendingPrintCount();
    if (!mounted) return;
    setState(() {
      _printers = printers;
      _selected = detected?.name;
      _drawerPort = port;
      _paperWidth = paper;
      _autoCut = cut;
      _networkCtrl.text = network;
      _pending = pending;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _networkCtrl.dispose();
    super.dispose();
  }

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: error ? Colors.orange : Colors.green),
    );
  }

  Future<void> _testPrint() async {
    setState(() => _testing = true);
    final result = await _service.testPrintAndDrawer();
    if (!mounted) return;
    setState(() => _testing = false);
    _snack(result.message, error: !result.ok);
  }

  /// اختيار يثبت في الواجهة فورًا ثم يُحفظ؛ لو فشل الحفظ يرجع ويظهر السبب.
  Future<void> _saveChoice(Future<void> Function() save) async {
    try {
      await save();
    } catch (e) {
      if (!mounted) return;
      _snack(
        InputValidators.friendlyError(e,
            fallback: 'تعذّر حفظ إعداد الطابعة — حاول مرة أخرى'),
        error: true,
      );
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return CustomCardWidget(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.print_rounded, color: AppTheme.primaryColor, size: 22),
              SizedBox(width: 8),
              Text(
                'طابعة الإيصالات والدرج',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'تُكتشف طابعة Xprinter تلقائياً من طابعات ويندوز (حتى يختلف الاسم)، '
            'ويُطبَع الإيصال عليها مباشرة. الدرج موصول بالطابعة ويُفتح بأمر ESC/POS بعد الطباعة.',
            style: TextStyle(fontSize: 12.5, color: Colors.grey),
          ),
          const SizedBox(height: 14),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else ...[
            Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.green, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _selected == null
                        ? 'لم يتم العثور على طابعة — ثبّت درايفر الطابعة ثم أعد الكشف'
                        : 'الطابعة المكتشفة: $_selected',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _load(refresh: true),
                  icon: const Icon(Icons.search_rounded, size: 16),
                  label: const Text('إعادة كشف'),
                ),
              ],
            ),
            if (_printers.isNotEmpty) ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                key: ValueKey('printer-name-$_selected'),
                initialValue: _selected,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'أو اختر الطابعة يدوياً',
                  prefixIcon: Icon(Icons.list_alt_rounded),
                ),
                items: _printers
                    .map((p) => DropdownMenuItem<String>(value: p.name, child: Text(p.name)))
                    .toList(),
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _selected = value);
                  _saveChoice(() => _service.setPrinterName(value));
                },
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _networkCtrl,
                    decoration: const InputDecoration(
                      labelText: 'طابعة شبكة (host:9100) — فارغ = طابعة USB/ويندوز',
                      prefixIcon: Icon(Icons.network_check),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () async {
                    final error =
                        InputValidators.networkPrinterError(_networkCtrl.text);
                    if (error != null) {
                      _snack(error, error: true);
                      return;
                    }
                    try {
                      await _service.setNetworkPrinter(_networkCtrl.text);
                      final saved = await _service.networkPrinter();
                      if (!mounted) return;
                      setState(() => _networkCtrl.text = saved);
                      _snack(saved.isEmpty
                          ? 'تم إلغاء طابعة الشبكة — سيُستخدم USB/طابعة ويندوز'
                          : 'تم حفظ طابعة الشبكة: $saved');
                    } catch (e) {
                      _snack(
                        InputValidators.friendlyError(e,
                            fallback: 'تعذّر حفظ عنوان طابعة الشبكة'),
                        error: true,
                      );
                    }
                  },
                  child: const Text('حفظ'),
                ),
              ],
            ),
            if (_pending > 0) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  final done = await _service.retryPendingJobs();
                  if (!mounted) return;
                  await _load();
                  _snack('تمت إعادة طباعة $done من $_pending مهمة معلّقة');
                },
                icon: const Icon(Icons.replay),
                label: Text('إعادة طباعة المعلّق ($_pending)'),
              ),
            ],
            const SizedBox(height: 14),
            Wrap(
              spacing: 20,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DropdownButton<int>(
                  key: const ValueKey('drawer-port-dropdown'),
                  value: _drawerPort,
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => _drawerPort = value);
                    _saveChoice(() async {
                      await _service.setDrawerPort(value);
                      final saved = await _service.drawerPort();
                      if (mounted && saved != value) {
                        setState(() => _drawerPort = saved);
                      }
                    });
                  },
                  items: const [
                    DropdownMenuItem(value: 1, child: Text('منفذ الدرج 1')),
                    DropdownMenuItem(value: 2, child: Text('منفذ الدرج 2')),
                  ],
                ),
                DropdownButton<int>(
                  key: const ValueKey('paper-width-dropdown'),
                  value: _paperWidth,
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => _paperWidth = value);
                    _saveChoice(() async {
                      await _service.setPaperWidth(value);
                      final saved = await _service.paperWidth();
                      if (mounted && saved != value) {
                        setState(() => _paperWidth = saved);
                      }
                    });
                  },
                  items: const [
                    DropdownMenuItem(value: 80, child: Text('ورق 80mm')),
                    DropdownMenuItem(value: 58, child: Text('ورق 58mm')),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('قص تلقائي', style: TextStyle(fontSize: 12.5)),
                    Switch(
                      value: _autoCut,
                      onChanged: (value) {
                        setState(() => _autoCut = value);
                        _saveChoice(() => _service.setAutoCut(value));
                      },
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  onPressed: _testing ? null : _testPrint,
                  icon: const Icon(Icons.print_rounded, size: 16),
                  label: Text(_testing ? 'جارٍ الطباعة...' : 'اختبار الطباعة والدرج'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => showDialog(
                    context: context,
                    builder: (_) => const HardwareDiagnosticsDialog(),
                  ),
                  icon: const Icon(Icons.monitor_heart_outlined, size: 16),
                  label: const Text('تشخيص الأجهزة'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
