import 'package:flutter/material.dart';
import '../../../../core/services/shift_service.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../../../core/widgets/custom_header_widget.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/shift.dart';
import '../widgets/close_shift_dialog.dart';
import '../widgets/open_shift_dialog.dart';

/// صفحة مستقلة لإدارة الورديات (الفتح/الإغلاق + سجل الورديات).
class ShiftsPage extends StatefulWidget {
  const ShiftsPage({super.key});

  @override
  State<ShiftsPage> createState() => _ShiftsPageState();
}

class _ShiftsPageState extends State<ShiftsPage> {
  String _fmtTime(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  final _service = sl<ShiftService>();
  List<Shift> _shifts = [];
  Shift? _active;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final recent = await _service.getRecentShifts(limit: 100);
      final active = await _service.getActiveShift();
      if (mounted) {
        setState(() {
          _shifts = recent;
          _active = active;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر تحميل الورديات: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CustomHeaderWidget(
            title: 'الورديات والخزينة',
            subtitle: 'فتح وإغلاق الورديات، الجرد النهائي، وتقارير Z-Report',
          ),
          const SizedBox(height: 20),
          CustomCardWidget(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _active == null ? Icons.lock_open_rounded : Icons.lock_rounded,
                            color: _active == null ? Colors.orange : Colors.teal,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _active == null
                                  ? 'لا توجد وردية مفتوحة حالياً'
                                  : 'ورديّة مفتوحة: ${_active!.cashierName} — افتُتحت ${_fmtTime(_active!.openedAt)}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          ElevatedButton.icon(
                            onPressed: _active == null
                                ? () async {
                                    await showDialog(
                                      context: context,
                                      builder: (_) => OpenShiftDialog(onOpened: _load),
                                    );
                                  }
                                : null,
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('فتح وردية جديدة'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.teal,
                              foregroundColor: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton.icon(
                            onPressed: _active == null
                                ? null
                                : () async {
                                    await showDialog(
                                      context: context,
                                      builder: (_) => CloseShiftDialog(
                                        activeShift: _active!,
                                        onClosed: _load,
                                      ),
                                    );
                                  },
                            icon: const Icon(Icons.stop_rounded),
                            label: const Text('إغلاق الورديّة'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 24),
          const Text('سجل الورديات', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          if (_shifts.isEmpty)
            const CustomCardWidget(child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('لا توجد ورديات مسجّلة بعد')),
            ))
          else
            ..._shifts.map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CustomCardWidget(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: s.isOpen ? Colors.teal.shade50 : Colors.grey.shade200,
                      child: Icon(
                        s.isOpen ? Icons.play_circle_rounded : Icons.check_circle_rounded,
                        color: s.isOpen ? Colors.teal : Colors.grey,
                      ),
                    ),
                    title: Text('${s.cashierName} — ${s.isOpen ? 'مفتوحة' : 'مغلقة'}'),
                    subtitle: Text(
                      'الفتح: ${_fmtTime(s.openedAt)}${s.closedAt == null ? '' : '  |  الإغلاق: ${_fmtTime(s.closedAt)}'}\n'
                      'الإيراد: ${s.totalRevenue.toStringAsFixed(2)}  |  المصروفات: ${s.totalExpenses.toStringAsFixed(2)}'
                      '  |  الفرق: ${(s.difference ?? 0).toStringAsFixed(2)}',
                    ),
                    isThreeLine: true,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
