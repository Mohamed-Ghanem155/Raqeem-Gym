import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../../../injection_container.dart' as di;
import 'package:gym/core/utils/platform_utils.dart';

/// نافذ بحث سريع وفوري على الأعضاء من أي صفحة (F1).
///
/// يفحص الاسم / الهاتف / الكود مباشرة من قاعدة البيانات بحد أقصى 12 نتيجة،
/// ويعرض الحالة ووضع انتهاء الاشتراك، وبالضغطة ينتقل لصفحة الأعضاء.
class QuickMemberSearchDialog extends StatefulWidget {
  final void Function(int memberId)? onOpenMembersTab;

  const QuickMemberSearchDialog({super.key, this.onOpenMembersTab});

  @override
  State<QuickMemberSearchDialog> createState() => _QuickMemberSearchDialogState();
}

class _QuickMemberSearchDialogState extends State<QuickMemberSearchDialog> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  Timer? _debounce;
  List<Map<String, dynamic>> _results = [];
  bool _isSearching = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _focusNode.requestFocus();
    _runQuery('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _runQuery(String q) async {
    setState(() => _isSearching = true);
    try {
      final db = di.sl<Database>();
      final trimmed = q.trim();
      final List<Map<String, dynamic>> rows;
      if (trimmed.isEmpty) {
        rows = await db.query('members',
            columns: ['id', 'name', 'phone', 'code', 'status', 'endDate'],
            orderBy: 'id DESC',
            limit: 12);
      } else {
        final like = '%$trimmed%';
        rows = await db.query(
          'members',
          columns: ['id', 'name', 'phone', 'code', 'status', 'endDate'],
          where: "name LIKE ? OR phone LIKE ? OR code LIKE ?",
          whereArgs: [like, like, like],
          limit: 12,
        );
      }
      if (mounted) {
        setState(() {
          _results = rows;
          _query = trimmed;
          _isSearching = false;
        });
      }
    } catch (e) {
      debugPrint('[QuickSearch] query failed: $e');
      if (mounted) setState(() => _isSearching = false);
    }
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 120), () => _runQuery(v));
  }

  MaterialColor _statusColor(String? status) => switch (status) {
        'نشط' => Colors.green,
        'منتهي' => Colors.red,
        'مجمد' => Colors.blueGrey,
        _ => Colors.orange,
      };

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Container(
          width: PlatformUtils.dialogWidth(context, 620),
          constraints: const BoxConstraints(maxHeight: 480),
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.search_rounded, color: Color(0xFFFF7643), size: 24),
                  const SizedBox(width: 10),
                  const Text('بحث سريع عن مشترك', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(6)),
                    child: const Text('F1', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, fontFamily: 'Courier')),
                  ),
                  IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context)),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _controller,
                focusNode: _focusNode,
                decoration: InputDecoration(
                  hintText: 'اكتب الاسم أو الهاتف أو كود العضو...',
                  prefixIcon: const Icon(Icons.manage_search_rounded),
                  isDense: true,
                  filled: true,
                  fillColor: Colors.grey.shade50,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onChanged: _onChanged,
              ),
              const SizedBox(height: 8),
              if (_isSearching) const LinearProgressIndicator(minHeight: 2),
              Flexible(
                child: _results.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            _query.isEmpty ? 'لا توجد أعضاء مسجلين بعد' : 'لا توجد نتائج لـ «$_query»',
                            style: const TextStyle(color: Colors.grey),
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: _results.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, i) {
                          final m = _results[i];
                          final status = m['status'] as String?;
                          return ListTile(
                            dense: true,
                            leading: CircleAvatar(
                              radius: 18,
                              backgroundColor: _statusColor(status).withValues(alpha: 0.12),
                              child: Icon(Icons.person_rounded, color: _statusColor(status), size: 20),
                            ),
                            title: Text(m['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            subtitle: Text('${m['phone'] ?? '—'} • كود: ${m['code'] ?? m['id']} • ينتهي: ${m['endDate'] ?? '—'}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: _statusColor(status).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(status ?? '؟', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: _statusColor(status).shade800)),
                            ),
                            onTap: () {
                              Navigator.pop(context);
                              widget.onOpenMembersTab?.call(m['id'] as int? ?? 0);
                            },
                          );
                        },
                      ),
              ),
              const SizedBox(height: 4),
              const Text('Esc للإغلاق — النتيجة الأحدث تظهر فوراً أثناء الكتابة', style: TextStyle(fontSize: 10, color: Colors.grey)),
            ],
          ),
        ),
      ),
    );
  }
}
