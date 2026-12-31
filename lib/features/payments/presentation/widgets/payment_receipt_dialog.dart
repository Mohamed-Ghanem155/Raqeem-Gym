import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import '../../domain/entities/payment.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/services/thermal_printer_service.dart';
import '../../../../core/services/pdf_export_service.dart';
import '../../../../core/services/media_share_service.dart';
import '../../../../core/widgets/media_share_dialog.dart';
import '../../../../core/utils/app_format.dart';
import '../../../../injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';

class PaymentReceiptDialog extends StatefulWidget {
  final Payment payment;
  final String? memberName;
  final String? memberPhone;
  final String? memberCode;

  const PaymentReceiptDialog({
    super.key,
    required this.payment,
    this.memberName,
    this.memberPhone,
    this.memberCode,
  });

  @override
  State<PaymentReceiptDialog> createState() => _PaymentReceiptDialogState();
}

class _PaymentReceiptDialogState extends State<PaymentReceiptDialog> {
  final GlobalKey _receiptKey = GlobalKey();
  String? _resolvedMemberName;
  String? _resolvedMemberPhone;
  String? _resolvedMemberCode;
  // تبدأ بطريقة الدفع الحقيقية القادمة مع الدفعة، وتُحدَّث من القاعدة.
  late String _paymentMethod;
  bool _isLoading = true;
  bool _isPrinting = false;

  @override
  void initState() {
    super.initState();
    _resolvedMemberName = widget.memberName;
    _resolvedMemberPhone = widget.memberPhone;
    _resolvedMemberCode = widget.memberCode;
    _paymentMethod = widget.payment.paymentMethod.trim().isNotEmpty
        ? widget.payment.paymentMethod.trim()
        : 'غير مسجلة';
    _loadMemberDetails();
    _loadPaymentMethod();
  }

  /// جلب طريقة الدفع الفعلية من قاعدة البيانات (نقدي/انستاباي/محفظة...) بدل تثبيت «نقدي».
  Future<void> _loadPaymentMethod() async {
    final id = widget.payment.id;
    if (id == null) return;
    try {
      final db = sl<Database>();
      final res = await db.query(
        'payments',
        columns: ['paymentMethod'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (res.isNotEmpty) {
        final method = (res.first['paymentMethod'] as String?)?.trim();
        if (method != null && method.isNotEmpty) {
          if (mounted) setState(() => _paymentMethod = method);
        }
      }
    } catch (_) {}
  }

  Future<void> _loadMemberDetails() async {
    if (_resolvedMemberName != null && _resolvedMemberPhone != null) {
      setState(() => _isLoading = false);
      return;
    }

    if (widget.payment.memberId != null) {
      try {
        final db = sl<Database>();
        final res = await db.query(
          'members',
          where: 'id = ?',
          whereArgs: [widget.payment.memberId],
        );
        if (res.isNotEmpty) {
          final m = res.first;
          setState(() {
            _resolvedMemberName ??= m['name'] as String?;
            _resolvedMemberPhone ??= m['phone'] as String?;
            _resolvedMemberCode ??=
                (m['code'] as String?) ?? m['id']?.toString();
            _isLoading = false;
          });
          return;
        }
      } catch (_) {}
    }

    // Fallback: Try extracting name from payment description e.g. "تجديد اشتراك - أحمد"
    if (_resolvedMemberName == null) {
      final desc = widget.payment.description;
      if (desc.contains('-')) {
        _resolvedMemberName = desc.split('-').last.trim();
      } else {
        _resolvedMemberName = desc;
      }
    }

    setState(() => _isLoading = false);
  }

  /// أسطر حرارية 80mm خالية من الإيموجي (لا توجد لها حروف في خطوط الطباعة).
  List<String> _buildPrintLines() {
    final profile = sl<GymProfileService>().current;
    final receiptNum =
        'REC-${(widget.payment.id ?? 1000).toString().padLeft(5, '0')}';
    final date = AppFormat.date(widget.payment.date);
    final isRefund = widget.payment.amount < 0;
    final lines = <String>[
      profile.gymName,
      '=' * 34,
      'إيصال سداد رقمي',
      'رقم الإيصال: $receiptNum',
      'التاريخ: $date',
      'طريقة الدفع: $_paymentMethod',
      if (_resolvedMemberName != null) 'العميل: $_resolvedMemberName',
      if (_resolvedMemberCode != null) 'كود العضو: $_resolvedMemberCode',
      'البيان: ${widget.payment.description}',
      '-' * 34,
    ];
    if (isRefund) {
      lines.addAll([
        'قيمة المرتجع: ${AppFormat.money(widget.payment.amount.abs(), profile.currency)}',
        'نوع العملية: مرتجع / استرداد',
        'حالة السداد: تم استرداد المبلغ للعميل',
      ]);
    } else {
      lines.addAll([
        'المبلغ المدفوع: ${AppFormat.money(widget.payment.amount, profile.currency)}',
        'نوع العملية: ${widget.payment.type}',
        'حالة السداد: مدفوع ومُعتمد',
      ]);
    }
    lines.add('=' * 34);
    if (profile.slogan.isNotEmpty) lines.add(profile.slogan);
    if (profile.phone.isNotEmpty) lines.add('للاستفسار: ${profile.phone}');
    return lines;
  }

  Future<void> _printReceipt() async {
    if (_isPrinting) return;
    setState(() => _isPrinting = true);
    final receiptNum =
        'REC-${(widget.payment.id ?? 1000).toString().padLeft(5, '0')}';
    var ok = false;
    late final String message;
    try {
      final printerService = sl<ThermalPrinterService>();
      final network = await printerService.networkPrinter();
      final available = network.isEmpty
          ? await printerService.availablePrinters()
          : const [];
      if (network.isEmpty && available.isEmpty) {
        throw const NoPrinterConnectedException();
      }
      ok = await printerService.printReceipt(
        jobName: 'إيصال $receiptNum',
        lines: _buildPrintLines(),
        fontSize: 9,
      );
      message = ok
          ? 'تمت الطباعة على طابعة الإيصالات المكتشفة 🖨️'
          : 'لم تتم الطباعة — تأكد أن الطابعة متصلة ومختارة من الإعدادات';
    } on NoPrinterConnectedException catch (_) {
      message =
          'لا توجد طابعة متصلة أو مختارة — وصّل الطابعة واخترها من الإعدادات ثم حاول مرة أخرى';
    } catch (_) {
      message = 'لم تتم الطباعة — تأكد أن الطابعة متصلة ومختارة من الإعدادات';
    }
    if (!mounted) return;
    setState(() => _isPrinting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: ok ? Colors.green : Colors.orange,
      ),
    );
  }

  String _generateReceiptText() {
    final profile = sl<GymProfileService>().current;
    final receiptNum =
        'REC-${(widget.payment.id ?? 1000).toString().padLeft(5, '0')}';
    final date = AppFormat.date(widget.payment.date);
    final buffer = StringBuffer();
    buffer.writeln('🧾 *إيصال سداد رقمي - ${profile.gymName}*');
    buffer.writeln('------------------------------------');
    buffer.writeln('🔢 رقم الإيصال: $receiptNum');
    buffer.writeln('📅 التاريخ: $date');
    buffer.writeln('💳 طريقة الدفع: $_paymentMethod');
    if (_resolvedMemberName != null) {
      buffer.writeln('👤 العميل / المشترك: $_resolvedMemberName');
    }
    if (_resolvedMemberCode != null) {
      buffer.writeln('🏷️ كود العضو: $_resolvedMemberCode');
    }
    buffer.writeln('📝 البيان: ${widget.payment.description}');
    final isRefund = widget.payment.amount < 0;
    if (isRefund) {
      buffer.writeln(
        '↩️ قيمة المرتجع (مخصومة): ${AppFormat.money(widget.payment.amount.abs(), profile.currency)}',
      );
      buffer.writeln('🏷️ نوع العملية: مرتجع / استرداد');
      buffer.writeln('✅ حالة السداد: تم استرداد المبلغ للعميل');
    } else {
      buffer.writeln(
        '💰 المبلغ المدفوع: ${AppFormat.money(widget.payment.amount, profile.currency)}',
      );
      buffer.writeln('🏷️ نوع العملية: ${widget.payment.type}');
      buffer.writeln('✅ حالة السداد: مدفوع بالكامل ومُعتمد');
    }
    buffer.writeln('------------------------------------');
    buffer.writeln('${profile.slogan} 💪🔥');
    if (profile.phone.isNotEmpty) {
      buffer.writeln('📞 للاستفسار والدعم: ${profile.phone}');
    }
    return buffer.toString();
  }

  void _copyToClipboard() {
    Clipboard.setData(ClipboardData(text: _generateReceiptText()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم نسخ تفاصيل الإيصال إلى الحافظة بنجاح'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _openReceiptMediaShare() {
    final profile = sl<GymProfileService>().profile;
    final pdfService = PdfExportService(
      gymName: profile.gymName,
      gymAddress: profile.address,
      gymPhone: profile.phone,
      slogan: profile.slogan,
      currency: profile.currency,
    );

    final receiptNum =
        'REC-${(widget.payment.id ?? 1000).toString().padLeft(5, '0')}';
    final date = AppFormat.date(widget.payment.date);
    final isRefund = widget.payment.amount < 0;

    MediaShareDialog.show(
      context,
      title: 'إيصال سداد رقمي',
      subtitle: 'إرسال الإيصال كصورة أو ملف PDF رسمي أو نص عبر الواتساب',
      memberName: _resolvedMemberName ?? 'عميل',
      recipientPhone: _resolvedMemberPhone,
      fileNamePrefix: 'إيصال_$receiptNum',
      getPdfBytes: () => pdfService.buildReceiptPdf(
        receiptNumber: receiptNum,
        date: date,
        memberName: _resolvedMemberName ?? 'غير محدد',
        memberPhone: _resolvedMemberPhone,
        description: widget.payment.description,
        amount: widget.payment.amount.abs(),
        paymentMethod: _paymentMethod,
        type: widget.payment.type == 'أمانة'
            ? (isRefund ? 'رد أمانة' : 'أمانة (تأمين يُرد)')
            : (isRefund ? 'مرتجع / استرداد' : widget.payment.type),
      ),
      getPngBytes: () =>
          MediaShareService.instance.captureWidgetToPng(_receiptKey),
      whatsAppTextMessage: _generateReceiptText(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final receiptNum =
        'REC-${(widget.payment.id ?? 1000).toString().padLeft(5, '0')}';
    final date = AppFormat.date(widget.payment.date);
    final isDeposit = widget.payment.type == 'أمانة';
    final isRefund = widget.payment.amount < 0 && !isDeposit;
    final isIncome = widget.payment.type == 'إيراد' && !isRefund;
    final badgeColor = isDeposit
        ? Colors.amber.shade800
        : (isRefund ? Colors.orange : (isIncome ? Colors.green : Colors.red));

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 500),
        padding: const EdgeInsets.all(24),
        child: _isLoading
            ? const Center(heightFactor: 4, child: CircularProgressIndicator())
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header Bar
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppTheme.accentColor.withValues(
                                  alpha: 0.1,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.receipt_long_rounded,
                                color: AppTheme.accentColor,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              'إيصال سداد رقمي',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const Divider(height: 24),

                    // Receipt Paper Preview Container
                    RepaintBoundary(
                      key: _receiptKey,
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade300),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Top Gym Logo & Branding
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      sl<GymProfileService>().current.gymName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                        color: AppTheme.accentColor,
                                      ),
                                    ),
                                    Text(
                                      sl<GymProfileService>().current.slogan,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    receiptNum,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 24, thickness: 1),

                            // Metadata row
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'التاريخ: $date',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textLightColor,
                                  ),
                                ),
                                Text(
                                  'طريقة الدفع: $_paymentMethod',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[700],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Customer card
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.grey.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                children: [
                                  _buildReceiptRow(
                                    'المشترك / العميل:',
                                    _resolvedMemberName ?? 'غير محدد',
                                    isBold: true,
                                  ),
                                  if (_resolvedMemberCode != null) ...[
                                    const SizedBox(height: 4),
                                    _buildReceiptRow(
                                      'كود العضو:',
                                      _resolvedMemberCode!,
                                    ),
                                  ],
                                  if (_resolvedMemberPhone != null &&
                                      _resolvedMemberPhone!.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    _buildReceiptRow(
                                      'رقم الهاتف:',
                                      _resolvedMemberPhone!,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Payment Detail Line
                            const Text(
                              'تفاصيل المعاملة',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey.shade200),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          widget.payment.description,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: badgeColor.withValues(
                                            alpha: 0.1,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: Text(
                                          isDeposit
                                              ? (widget.payment.amount < 0
                                                    ? 'رد أمانة'
                                                    : 'أمانة')
                                              : (isRefund
                                                    ? 'مرتجع'
                                                    : widget.payment.type),
                                          style: TextStyle(
                                            color: badgeColor,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Divider(height: 16),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        isRefund
                                            ? 'قيمة المرتجع (مخصومة):'
                                            : 'المبلغ المدفوع بالكامل:',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      Text(
                                        AppFormat.money(
                                          widget.payment.amount.abs(),
                                          sl<GymProfileService>()
                                              .profile
                                              .currency,
                                        ),
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 18,
                                          color: badgeColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Paid Badge / Stamp
                            Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      (isRefund ? Colors.orange : Colors.green)
                                          .withValues(alpha: 0.1),
                                  border: Border.all(
                                    color:
                                        (isRefund
                                                ? Colors.orange
                                                : Colors.green)
                                            .withValues(alpha: 0.3),
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      isRefund
                                          ? Icons.undo_rounded
                                          : Icons.verified_rounded,
                                      size: 16,
                                      color: isRefund
                                          ? Colors.orange
                                          : Colors.green,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      isRefund
                                          ? 'تم استرداد المبلغ للعميل'
                                          : 'مدفوع ومُعتمد بالنظام',
                                      style: TextStyle(
                                        color: isRefund
                                            ? Colors.orange.shade800
                                            : Colors.green,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Actions Bar
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _copyToClipboard,
                            icon: const Icon(Icons.copy_rounded, size: 16),
                            label: const Text('نسخ النص'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isPrinting ? null : _printReceipt,
                            icon: _isPrinting
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.print_rounded, size: 16),
                            label: const Text('طباعة'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _openReceiptMediaShare,
                            icon: const Icon(Icons.share_rounded, size: 16),
                            label: const Text('مشاركة (صورة / ملف) 🚀'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF25D366),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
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

  Widget _buildReceiptRow(String label, String value, {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppTheme.textLightColor),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ],
    );
  }
}
