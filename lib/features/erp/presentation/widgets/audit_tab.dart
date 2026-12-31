import 'package:flutter/material.dart';
import 'package:gym/core/utils/input_validators.dart';

import 'package:gym/core/widgets/custom_card_widget.dart';
import 'package:gym/core/services/audit_log_service.dart';
import 'package:gym/core/services/gym_erp_service.dart';
import 'package:gym/injection_container.dart';

String _s(Map<String, dynamic> row, String key, [String? alt]) {
  final value = row[key] ?? (alt == null ? null : row[alt]);
  return value == null ? '' : value.toString();
}

Widget _info(IconData icon, String label, String value) {
  return Padding(
    padding: const EdgeInsets.only(top: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: Colors.teal),
        const SizedBox(width: 6),
        Text('$label: ', style: const TextStyle(fontSize: 12, color: Colors.grey)),
        Expanded(
          child: Text(value.isEmpty ? '—' : value,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );
}

class AuditTab extends StatefulWidget {
  const AuditTab({super.key});

  @override
  State<AuditTab> createState() => _AuditTabState();
}

class _AuditTabState extends State<AuditTab> {
  final _service = sl<GymErpService>();
  List<Map<String, dynamic>> _rows = [];
  bool _isLoading = true;
  bool? _chainOk;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await _service.getAuditLog();
      bool? chainOk;
      try {
        chainOk = await sl<AuditLogService>().verifyChain();
      } catch (_) {
        chainOk = null;
      }
      if (mounted) {
        setState(() {
          _rows = rows;
          _chainOk = chainOk;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(InputValidators.friendlyError(e, fallback: 'تعذّر تحميل سجل التدقيق — أعد فتح التبويب وحاول مرة أخرى')), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: CustomCardWidget(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.history_rounded, color: Colors.teal, size: 26),
                SizedBox(width: 10),
                Text('سجل التدقيق', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('سجل للقراءة فقط — آخر 200 عملية', style: TextStyle(fontSize: 12, color: Colors.grey)),
                IconButton(
                  icon: const Icon(Icons.refresh_rounded, color: Colors.teal, size: 20),
                  tooltip: 'تحديث السجل',
                  onPressed: _load,
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_chainOk != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: (_chainOk! ? Colors.green : Colors.red)
                      .withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: (_chainOk! ? Colors.green : Colors.red)
                        .withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _chainOk! ? Icons.verified_rounded : Icons.gpp_bad_rounded,
                      color: _chainOk! ? Colors.green : Colors.red,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _chainOk!
                            ? 'سلسلة الهاش سليمة — لم يُكتشف أي تعديل على السجل.'
                            : 'تحذير: سلسلة السجل مكسورة — قد يكون أحد الصفوف عُدِّل أو حُذف.',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _chainOk! ? Colors.green.shade800 : Colors.red.shade800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
            if (_isLoading)
              const Center(heightFactor: 3, child: CircularProgressIndicator())
            else if (_rows.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('لا توجد عمليات مسجّلة بعد', style: TextStyle(color: Colors.grey))),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _rows.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final row = _rows[index];
                  final created = _s(row, 'createdAt');
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.bolt_rounded, color: Colors.teal, size: 17),
                            const SizedBox(width: 6),
                            Text(_s(row, 'action'),
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.teal)),
                          ],
                        ),
                        _info(Icons.category_rounded, 'نوع الكيان', _s(row, 'entityType')),
                        _info(Icons.tag_rounded, 'رقم الكيان', _s(row, 'entityId')),
                        _info(Icons.notes_rounded, 'التفاصيل', _s(row, 'details')),
                        if (_s(row, 'beforeValue').isNotEmpty)
                          _info(Icons.history_rounded, 'قبل', _s(row, 'beforeValue')),
                        if (_s(row, 'afterValue').isNotEmpty)
                          _info(Icons.update_rounded, 'بعد', _s(row, 'afterValue')),
                        _info(Icons.person_rounded, 'المستخدم', _s(row, 'username')),
                        _info(Icons.calendar_today_rounded, 'الوقت',
                            created.length > 16 ? created.substring(0, 16).replaceFirst('T', ' ') : created),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
