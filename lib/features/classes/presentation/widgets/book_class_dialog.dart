import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/fitness_class_service.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/widgets/payment_method_field.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/fitness_class.dart';
import 'package:gym/core/utils/platform_utils.dart';

class BookClassDialog extends StatefulWidget {
  final FitnessClass fitnessClass;
  final String bookingDate;
  final VoidCallback? onBooked;

  const BookClassDialog({
    super.key,
    required this.fitnessClass,
    required this.bookingDate,
    this.onBooked,
  });

  @override
  State<BookClassDialog> createState() => _BookClassDialogState();
}

class _BookClassDialogState extends State<BookClassDialog> {
  final _formKey = GlobalKey<FormState>();
  final _searchController = TextEditingController();
  bool _isLoading = false;
  bool _isSearching = false;
  List<Map<String, Object?>> _members = [];
  Map<String, Object?>? _selectedMember;
  String _paymentMethod = 'نقدي';
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadMembers({String? query}) async {
    setState(() => _isSearching = true);
    try {
      final db = sl<Database>();
      final where = (query == null || query.trim().isEmpty)
          ? "status != 'منتهي'"
          : "(status != 'منتهي' AND (name LIKE ? OR code LIKE ? OR phone LIKE ?))";
      final args = (query == null || query.trim().isEmpty)
          ? <dynamic>[]
          : <dynamic>['%$query%', '%$query%', '%$query%'];

      final rows = await db.query(
        'members',
        where: where,
        whereArgs: args.isEmpty ? null : args,
        orderBy: 'name COLLATE NOCASE ASC',
        limit: 50,
      );
      if (!mounted) return;
      setState(() {
        _members = rows;
        _isSearching = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSearching = false);
    }
  }

  void _onSearchChanged(String value) {
    _loadMembers(query: value);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedMember == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى اختيار المشترك أولاً من القائمة'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final memberId = (_selectedMember!['id'] as num).toInt();
      final memberName = (_selectedMember!['name'] as String?) ?? '';
      final memberPhone = _selectedMember!['phone'] as String?;

      // الحجز والتحصيل في معاملة واحدة مربوطة برقم الحجز، عشان إلغاء
      // الحجز يقدر يرد المبلغ بنفس طريقة الدفع.
      await sl<FitnessClassService>().bookClass(
        classId: widget.fitnessClass.id!,
        memberId: memberId,
        memberName: memberName,
        memberPhone: (memberPhone == null || memberPhone.trim().isEmpty) ? null : memberPhone.trim(),
        bookingDate: widget.bookingDate,
        paymentMethod: _paymentMethod,
      );

      if (mounted) {
        Navigator.pop(context);
        widget.onBooked?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم تأكيد حجز مقعد لـ $memberName في حصة ${widget.fitnessClass.title}! ✅'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        // رسالة عربية نظيفة جوه الديالوج — بلا «Exception:» خام.
        setState(() => _error = FitnessClassService.cleanError(e));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fc = widget.fitnessClass;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 480),
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.accentColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.event_seat_rounded, color: AppTheme.accentColor, size: 26),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('حجز مقعد في حصة: ${fc.title}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        Text(
                          '${fc.dayOfWeek} • ${fc.startTime} إلى ${fc.endTime} • المدرب: ${fc.instructor}',
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Spots Left banner
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: fc.isFull ? Colors.red.shade50 : Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: fc.isFull ? Colors.red.shade200 : Colors.blue.shade200),
                ),
                child: Row(
                  children: [
                    Icon(
                      fc.isFull ? Icons.block : Icons.info_outline,
                      color: fc.isFull ? Colors.red : Colors.blue,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                      fc.isFull
                          ? 'اكتملت المقاعد المتاحة في هذه الحصة'
                          : 'المقاعد المتبقية: ${fc.spotsLeft} من إجمالي ${fc.capacity} مقعد',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: fc.isFull ? Colors.red : Colors.blue,
                        fontSize: 13,
                      ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              TextFormField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                decoration: const InputDecoration(
                  labelText: 'ابحث عن المشترك (الاسم / الكود / الهاتف)',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),

              SizedBox(
                height: 190,
                child: _isSearching
                    ? const Center(child: CircularProgressIndicator())
                    : _members.isEmpty
                        ? Center(
                            child: Text(
                              'لا يوجد مشتركون مطابقون.\nأضف العضو من صفحة "الأعضاء" أولاً.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5),
                            ),
                          )
                        : ListView.separated(
                            itemCount: _members.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final m = _members[index];
                              final isSelected = _selectedMember != null &&
                                  (_selectedMember!['id'] as num).toInt() == (m['id'] as num).toInt();
                              return InkWell(
                                onTap: () {
                                  setState(() {
                                    _selectedMember = m;
                                  });
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: isSelected ? AppTheme.accentColor.withValues(alpha: 0.10) : Colors.transparent,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isSelected ? AppTheme.accentColor : Colors.transparent,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                                        size: 18,
                                        color: isSelected ? AppTheme.accentColor : Colors.grey.shade400,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${m['name'] ?? '—'}  •  ${m['code'] ?? '—'}',
                                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                                            ),
                                            Text(
                                              m['phone'] == null ? 'بدون رقم هاتف' : '${m['phone']}',
                                              style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.red.shade300),
                  ),
                  child: Text(
                    _error!,
                    style: TextStyle(
                        color: Colors.red.shade800,
                        fontWeight: FontWeight.bold,
                        fontSize: 13),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Text(
                  fc.pricePerSession > 0
                      ? 'سعر الحصة: ${fc.pricePerSession.toStringAsFixed(2)} ${sl<GymProfileService>().profile.currency} — هيتحصّل عند تأكيد الحجز'
                      : 'سعر الحصة: مجانًا',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.green.shade800,
                      fontSize: 13),
                ),
              ),
              if (fc.pricePerSession > 0) ...[
                const SizedBox(height: 16),
                PaymentMethodField(
                  value: _paymentMethod,
                  onChanged: (v) => setState(() => _paymentMethod = v),
                ),
              ],
              const SizedBox(height: 24),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('إلغاء'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: (_isLoading || fc.isFull) ? null : _submit,
                      icon: _isLoading
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.check_circle),
                      label: const Text('تأكيد الحجز الآن'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accentColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
