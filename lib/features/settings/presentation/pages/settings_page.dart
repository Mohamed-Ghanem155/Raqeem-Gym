import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../../../../core/utils/export_directory.dart';
import 'package:intl/intl.dart';
import '../../../../core/widgets/custom_header_widget.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../../../core/services/backup_service.dart';
import '../../../../core/services/secure_crypto_service.dart';
import '../../../../core/services/usb_backup_service.dart';
import '../../../../core/services/audio_feedback_service.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/services/licensing_service.dart';
import '../../../../core/services/audit_log_service.dart';
import '../../../../core/services/clock_integrity_service.dart';
import '../../../../core/database/database_helper.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../license/presentation/widgets/license_activation_dialog.dart';
import '../widgets/user_management_card.dart';
import '../widgets/thermal_printer_card.dart';
import '../../../../injection_container.dart' as di;
import 'package:gym/core/utils/platform_utils.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final BackupService _backupService = di.sl<BackupService>();
  final GymProfileService _profileService = di.sl<GymProfileService>();
  final LicensingService _licensingService = di.sl<LicensingService>();

  bool _isLoading = false;
  List<File> _localBackups = [];
  LicenseInfo _licenseInfo = di.sl<LicensingService>().current;

  late TextEditingController _gymNameController;
  late TextEditingController _gymPhoneController;
  late TextEditingController _gymAddressController;
  late TextEditingController _gymSloganController;
  late TextEditingController _currencyController;

  @override
  void initState() {
    super.initState();
    _loadLocalBackups();
    final p = _profileService.current;
    _gymNameController = TextEditingController(text: p.gymName);
    _gymPhoneController = TextEditingController(text: p.phone);
    _gymAddressController = TextEditingController(text: p.address);
    _gymSloganController = TextEditingController(text: p.slogan);
    _currencyController = TextEditingController(text: p.currency);

    _licensingService.validateLicense().then((info) {
      if (mounted) setState(() => _licenseInfo = info);
    });
    _licensingService.licenseNotifier.addListener(_onLicenseChanged);
  }

  void _onLicenseChanged() {
    if (mounted) {
      setState(() {
        _licenseInfo = _licensingService.current;
      });
    }
  }

  @override
  void dispose() {
    _licensingService.licenseNotifier.removeListener(_onLicenseChanged);
    _gymNameController.dispose();
    _gymPhoneController.dispose();
    _gymAddressController.dispose();
    _gymSloganController.dispose();
    _currencyController.dispose();
    super.dispose();
  }

  Future<void> _saveGymProfile() async {
    final gymName = _gymNameController.text.trim();
    final currency = _currencyController.text.trim();

    if (gymName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('❌ اسم الجيم مطلوب'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (currency.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('❌ العملة مطلوبة'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final updated = _profileService.current.copyWith(
      gymName: gymName,
      phone: _gymPhoneController.text.trim(),
      address: _gymAddressController.text.trim(),
      slogan: _gymSloganController.text.trim(),
      currency: currency,
    );
    await _profileService.updateProfile(updated);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '✅ تم حفظ وتحديث هوية الجيم وبياناته بنجاح! تظهر الآن في كل الإيصالات والبطاقات.',
          ),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  Future<void> _loadLocalBackups() async {
    final backups = await _backupService.listLocalBackups();
    if (mounted) {
      setState(() {
        _localBackups = backups;
      });
    }
  }

  Future<void> _createQuickBackup() async {
    setState(() => _isLoading = true);
    try {
      final path = await _backupService.performAutoBackup(force: true);
      await _loadLocalBackups();
      if (!mounted) return;
      if (path == null || path.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              '❌ تعذّر إنشاء النسخة الاحتياطية. راجع صلاحيات مجلد المستندات.',
            ),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 4),
          ),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ تم إنشاء النسخة الاحتياطية بنجاح:\n$path'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 4),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ خطأ أثناء النسخ الاحتياطي: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showEncryptionKey() async {
    try {
      final key = await di.sl<SecureCryptoService>().exportKeyBase64();
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('مفتاح تشفير النسخ الاحتياطية'),
          content: SelectableText(
            key,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر قراءة المفتاح: $e')),
        );
      }
    }
  }

  Future<void> _importEncryptionKey() async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('استيراد مفتاح التشفير'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'الصق المفتاح (Base64)',
            hintText: 'مفتاح 32 بايت من جهاز سابق',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('استيراد'),
          ),
        ],
      ),
    );
    if (ok != true || controller.text.trim().isEmpty) return;
    try {
      await di.sl<SecureCryptoService>().importKeyBase64(controller.text);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم استيراد المفتاح — النسخ القادمة ستستخدمه ✅'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('مفتاح غير صالح: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _backupToUsb() async {
    setState(() => _isLoading = true);
    try {
      final usb = UsbBackupService();
      final drives = await usb.listRemovableDrives();

      if (drives.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              '⚠️ لا توجد فلاشة USB متصلة حالياً — أدخل الفلاشة ثم حاول مرة أخرى، أو استخدم «تصدير إلى مجلد خارجي» بالأسفل.',
            ),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 6),
          ),
        );
        return;
      }

      // اختيار الفلاشة إذا وُجدت أكثر من واحدة
      String? selected = drives.length == 1 ? drives.first : null;
      if (selected == null) {
        if (!mounted) return;
        selected = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Row(
              children: [
                Icon(Icons.usb_rounded, color: Colors.green),
                SizedBox(width: 8),
                Text('اختر فلاشة USB للنسخ'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: drives
                  .map(
                    (d) => ListTile(
                      leading: const Icon(Icons.usb_rounded),
                      title: Text(
                        'الفلاشة ($d\\)',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onTap: () => Navigator.pop(ctx, d),
                    ),
                  )
                  .toList(),
            ),
          ),
        );
      }
      if (selected == null || !mounted) return;

      final result = await usb.backupToDrive(
        drive: selected,
        backupService: _backupService,
      );
      if (!mounted) return;
      if (result.ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✅ نُسخت قاعدة البيانات بالكامل على الفلاشة ${result.drive}:\n${result.path}',
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 6),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ فشل النسخ على الفلاشة: ${result.message}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ خطأ أثناء اكتشاف الفلاشات: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _exportBackupToFolder() async {
    setState(() => _isLoading = true);
    try {
      String? selectedDirectory = await pickExportDirectory(
        dialogTitle: 'اختر مكان تصدير النسخة الاحتياطية',
      );

      if (selectedDirectory != null) {
        final path = await _backupService.createManualBackup(
          targetDirectory: selectedDirectory,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ تم تصدير النسخة الاحتياطية بنجاح:\n$path'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ خطأ أثناء التصدير: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _restoreFromCustomFile() async {
    try {
      // على iOS/iPad ملفات .db ليس لها UTI معروف، لذلك نفتح منتقى الملفات
      // بشكل عام ثم نتأكد من الامتداد بأنفسنا. على الديسكتوب يتغير شيء.
      final bool isIOS = PlatformUtils.isIOS;
      FilePickerResult? result = await FilePicker.pickFiles(
        dialogTitle: 'اختر ملف النسخة الاحتياطية (.db)',
        type: isIOS ? FileType.any : FileType.custom,
        allowedExtensions: isIOS ? null : ['db'],
      );

      final String? path = result?.files.single.path;
      if (path == null) return;

      if (isIOS && !path.toLowerCase().endsWith('.db')) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('❌ لازم تختار ملف نسخة احتياطية بامتداد .db'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      await _confirmAndRestore(path);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ خطأ أثناء اختيار الملف: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _confirmAndRestore(String filePath) async {
    final fileName = filePath.split(Platform.pathSeparator).last;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 28),
            SizedBox(width: 8),
            Text('تأكيد استعادة النسخة الاحتياطية'),
          ],
        ),
        content: Text(
          'أنت على وشك استعادة البيانات من الملف:\n"$fileName"\n\n'
          '⚠️ تنبيه: سيتم استبدال البيانات الحالية بالبيانات الموجودة في هذه النسخة.\n'
          'هل تريد المتابعة؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('استعادة الآن'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);
    try {
      // يتم التحقق من سلامة الملف أولاً، ثم تجهيز الاستعادة (تُطبَّق عند إعادة التشغيل).
      await _backupService.stageRestore(filePath);

      if (!mounted) return;
      final restart = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green, size: 26),
              SizedBox(width: 8),
              Text('تم تجهيز الاستعادة بنجاح ✅'),
            ],
          ),
          content: const Text(
            'تم التحقق من سلامة النسخة الاحتياطية وأخذ نسخة أمان من بياناتك الحالية.\n\n'
            'سيتم تطبيق النسخة المستعادة عند إعادة تشغيل التطبيق.\n'
            'يُنصح بإعادة التشغيل الآن لتطبيق البيانات الجديدة فوراً.',
            style: TextStyle(fontSize: 13, height: 1.6),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('لاحقاً'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
              ),
              icon: const Icon(Icons.restart_alt, size: 18),
              label: const Text('إعادة التشغيل الآن'),
              onPressed: () => Navigator.pop(context, true),
            ),
          ],
        ),
      );

      if (restart == true) {
        await di.sl<DatabaseHelper>().close();
        exit(0);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ خطأ أثناء الاستعادة: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// صف معلومات في بطاقة سلامة ساعة النظام.
  Widget _buildClockRow(String label, String value, Color color) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12.5, color: Colors.black87),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  /// يعرض سجل العمليات الحساسة (سجل التدقيق).
  Future<void> _showAuditLogDialog() async {
    final logs = await di.sl<AuditLogService>().getRecent(limit: 300);
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.receipt_long_rounded, color: AppTheme.primaryColor),
            SizedBox(width: 8),
            Text('سجل العمليات الحساسة'),
          ],
        ),
        content: SizedBox(
          width: PlatformUtils.dialogWidth(context, 720),
          height: PlatformUtils.dialogHeight(context, 460),
          child: logs.isEmpty
              ? const Center(child: Text('لا توجد عمليات مسجلة بعد.'))
              : ListView.separated(
                  itemCount: logs.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final log = logs[index];
                    final createdAt = DateTime.tryParse(
                      log['createdAt'] as String? ?? '',
                    );
                    final timeText = createdAt != null
                        ? DateFormat('yyyy/MM/dd - hh:mm a').format(createdAt)
                        : (log['createdAt'] ?? '');
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        radius: 16,
                        backgroundColor: Colors.blueGrey,
                        child: Icon(
                          Icons.lock_outline,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                      title: Text(
                        '${log['action'] ?? ''}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      subtitle: Text(
                        [
                          if (log['details'] != null) '${log['details']}',
                          if (log['entityType'] != null)
                            '${log['entityType']} #${log['entityId'] ?? ''}',
                        ].join(' • '),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Colors.grey,
                        ),
                      ),
                      trailing: Text(
                        timeText,
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: Colors.grey,
                        ),
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  void _showBackupsHistoryDialog() {
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.history_rounded, color: Colors.teal),
                    SizedBox(width: 8),
                    Text('النسخ الاحتياطية المحفوظة تلقائياً'),
                  ],
                ),
                Text(
                  '${_localBackups.length} نسخ',
                  style: const TextStyle(fontSize: 14, color: Colors.grey),
                ),
              ],
            ),
            content: SizedBox(
              width: PlatformUtils.dialogWidth(context, 550),
              height: PlatformUtils.dialogHeight(context, 400),
              child: _localBackups.isEmpty
                  ? const Center(
                      child: Text('لا توجد نسخ احتياطية محفوظة محلياً بعد.'),
                    )
                  : ListView.separated(
                      itemCount: _localBackups.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final file = _localBackups[index];
                        final stat = file.statSync();
                        final dateStr = DateFormat(
                          'yyyy/MM/dd - hh:mm a',
                        ).format(BackupService.creationTimeOf(file));
                        final sizeStr = BackupService.formatBytes(stat.size);
                        final isNewest = index == 0;

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          leading: CircleAvatar(
                            backgroundColor: isNewest
                                ? Colors.green.withValues(alpha: 0.15)
                                : Colors.grey.shade100,
                            child: Icon(
                              Icons.storage_rounded,
                              color: isNewest ? Colors.green : Colors.grey,
                            ),
                          ),
                          title: Row(
                            children: [
                              Text(
                                dateStr,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              if (isNewest) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.green.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'الأحدث',
                                    style: TextStyle(
                                      color: Colors.green,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          subtitle: Text(
                            'الحجم: $sizeStr • ${file.path.split(Platform.pathSeparator).last}',
                          ),
                          trailing: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue.shade50,
                              foregroundColor: Colors.blue.shade800,
                              elevation: 0,
                            ),
                            icon: const Icon(Icons.restore, size: 16),
                            label: const Text('استعادة'),
                            onPressed: () {
                              Navigator.pop(ctx);
                              _confirmAndRestore(file.path);
                            },
                          ),
                        );
                      },
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إغلاق'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lastBackupDate = _localBackups.isNotEmpty
        ? DateFormat(
            'yyyy/MM/dd - hh:mm a',
          ).format(BackupService.creationTimeOf(_localBackups.first))
        : 'لا يوجد بعد';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CustomHeaderWidget(
                title: 'الإعدادات والنسخ الاحتياطي',
                subtitle:
                    'إدارة أمان البيانات، الأتمتة، والنسخ الاحتياطي التلقائي',
              ),
              const SizedBox(height: 24),

              // Automation Status Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.teal.shade700, Colors.teal.shade900],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.teal.withValues(alpha: 0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.verified_user_rounded,
                        color: Colors.white,
                        size: 36,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'نظام الحماية والنسخ الاحتياطي التلقائي نشط 🛡️',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'يقوم البرنامج بحفظ نسخة احتياطية تلقائياً يومياً ويحتفظ بآخر 14 نسخة لحماية بياناتك من الضياع.',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'آخر نسخة مسجلة: $lastBackupDate • عدد النسخ المحفوظة: ${_localBackups.length}',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.95),
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Gym Profile Settings Card (White-label)
              CustomCardWidget(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LayoutBuilder(
                      builder: (context, headerConstraints) {
                        final titleRow = const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.storefront_rounded, color: Colors.teal),
                            SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'بيانات وهوية الصالة الرياضية (Gym Profile) 🏢',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        );
                        final saveButton = ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal.shade700,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                          ),
                          icon: const Icon(Icons.save_rounded, size: 18),
                          label: const Text(
                            'حفظ التعديلات',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          onPressed: _saveGymProfile,
                        );

                        // موبايل: العنوان فوق وزر الحفظ تحته بدل التزاحم
                        if (headerConstraints.maxWidth < 700) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              titleRow,
                              const SizedBox(height: 10),
                              saveButton,
                            ],
                          );
                        }
                        return Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [titleRow, saveButton],
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'تظهر هذه البيانات تلقائياً على كروت العضوية الرقمية VIP، إيصالات الدفع وسندات القبض، ورسائل الواتساب التلقائية.',
                      style: TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    LayoutBuilder(
                      builder: (context, fieldConstraints) {
                        final gymNameField = TextField(
                          controller: _gymNameController,
                          decoration: const InputDecoration(
                            labelText: 'اسم الجيم / الصالة الرياضية *',
                            prefixIcon: Icon(Icons.fitness_center),
                            border: OutlineInputBorder(),
                          ),
                        );
                        final gymPhoneField = TextField(
                          controller: _gymPhoneController,
                          decoration: const InputDecoration(
                            labelText: 'رقم هاتف / واتساب الجيم *',
                            prefixIcon: Icon(Icons.phone),
                            border: OutlineInputBorder(),
                          ),
                        );
                        final currencyField = TextField(
                          controller: _currencyController,
                          decoration: const InputDecoration(
                            labelText: 'رمز العملة (مثال: ج.م)',
                            prefixIcon: Icon(Icons.attach_money),
                            border: OutlineInputBorder(),
                          ),
                        );

                        // موبايل: الحقول فوق بعضها بدل 3 أعمدة مضغوطة
                        if (fieldConstraints.maxWidth < 700) {
                          return Column(
                            children: [
                              gymNameField,
                              const SizedBox(height: 14),
                              gymPhoneField,
                              const SizedBox(height: 14),
                              currencyField,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(flex: 2, child: gymNameField),
                            const SizedBox(width: 14),
                            Expanded(flex: 2, child: gymPhoneField),
                            const SizedBox(width: 14),
                            Expanded(flex: 1, child: currencyField),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, fieldConstraints) {
                        final addressField = TextField(
                          controller: _gymAddressController,
                          decoration: const InputDecoration(
                            labelText: 'عنوان الصالة / الفرع',
                            prefixIcon: Icon(Icons.location_on_outlined),
                            border: OutlineInputBorder(),
                          ),
                        );
                        final sloganField = TextField(
                          controller: _gymSloganController,
                          decoration: const InputDecoration(
                            labelText: 'الشعار أو الرسالة التحفيزية (Slogan)',
                            prefixIcon: Icon(Icons.format_quote_rounded),
                            border: OutlineInputBorder(),
                          ),
                        );

                        if (fieldConstraints.maxWidth < 700) {
                          return Column(
                            children: [
                              addressField,
                              const SizedBox(height: 14),
                              sloganField,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: addressField),
                            const SizedBox(width: 14),
                            Expanded(child: sloganField),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Licensing & Security Card
              CustomCardWidget(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LayoutBuilder(
                      builder: (context, headerConstraints) {
                        final titleRow = const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.vpn_key_rounded, color: Colors.indigo),
                            SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'رخصة البرنامج والحماية الرقمية (Licensing & Security) 🔐',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        );
                        final licenseButton = ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.indigo.shade700,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                          ),
                          icon: const Icon(Icons.key_rounded, size: 18),
                          label: Text(
                            _licenseInfo.isValid
                                ? 'تجديد / تمديد الرخصة'
                                : 'تفعيل البرنامج الآن',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          onPressed: () =>
                              LicenseActivationDialog.show(context),
                        );

                        if (headerConstraints.maxWidth < 700) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              titleRow,
                              const SizedBox(height: 10),
                              licenseButton,
                            ],
                          );
                        }
                        return Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [titleRow, licenseButton],
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'البرنامج محمي بتقنية التشفير اللامتماثل RSA-2048 ومقفل على هذا الجهاز لمنع النسخ أو القرصنة.',
                      style: TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _licenseInfo.isTrialMode
                            ? Colors.amber.shade50
                            : (_licenseInfo.isValid
                                  ? Colors.green.shade50
                                  : Colors.red.shade50),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _licenseInfo.isTrialMode
                              ? Colors.amber.shade300
                              : (_licenseInfo.isValid
                                    ? Colors.green.shade200
                                    : Colors.red.shade200),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _licenseInfo.isTrialMode
                                ? Icons.timer_outlined
                                : (_licenseInfo.isValid
                                      ? Icons.verified_user_rounded
                                      : Icons.lock_clock_rounded),
                            color: _licenseInfo.isTrialMode
                                ? Colors.orange.shade900
                                : (_licenseInfo.isValid
                                      ? Colors.green.shade800
                                      : Colors.red.shade800),
                            size: 32,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _licenseInfo.statusArabic,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: _licenseInfo.isTrialMode
                                        ? Colors.orange.shade900
                                        : (_licenseInfo.isValid
                                              ? Colors.green.shade900
                                              : Colors.red.shade900),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                if (_licenseInfo.isTrialMode &&
                                    _licenseInfo.expiryDate != null)
                                  Text(
                                    'تنتهي النسخة التجريبية في: ${_licenseInfo.expiryDate!.toLocal().toString().split(" ").first}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.orange.shade900,
                                    ),
                                  )
                                else if (_licenseInfo.isValid &&
                                    _licenseInfo.expiryDate != null)
                                  Text(
                                    'تنتهي الصلاحية في: ${_licenseInfo.expiryDate!.toLocal().toString().split(" ").first} (متبقي ${_licenseInfo.daysRemaining} يوماً)',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.green.shade800,
                                    ),
                                  )
                                else if (_licenseInfo.errorMessage != null)
                                  Text(
                                    _licenseInfo.errorMessage!,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.red.shade800,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          'كود هذا الجهاز (Machine ID): ',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        SelectableText(
                          _licenseInfo.machineId,
                          style: const TextStyle(
                            fontFamily: 'Consolas',
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: Colors.indigo,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // System Clock Integrity Card
              CustomCardWidget(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          color: AppTheme.primaryColor,
                          size: 22,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'سلامة ساعة النظام',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'التطبيق يعمل Offline بلا خادم NTP. تُرصد أي رجوع أو قفزة في ساعة الجهاز، '
                      'ولا يُسمح بتجاوز القيود الزمنية الحساسة (منع تكرار محاولات الدخول) برجوع الساعة.',
                      style: TextStyle(fontSize: 12.5, color: Colors.grey),
                    ),
                    const SizedBox(height: 14),
                    FutureBuilder<ClockIntegrityReport>(
                      future: di.sl<ClockIntegrityService>().checkClock(),
                      builder: (context, snapshot) {
                        final report = snapshot.data;
                        final trusted = di
                            .sl<ClockIntegrityService>()
                            .lastTrustedTime;
                        final anomalies = di.sl<ClockIntegrityService>();

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildClockRow(
                              'الوقت الموثوق (لا يتراجع):',
                              trusted == null
                                  ? 'غير محدد بعد'
                                  : '${trusted.year}-${trusted.month.toString().padLeft(2, '0')}-${trusted.day.toString().padLeft(2, '0')} '
                                        '${trusted.hour.toString().padLeft(2, '0')}:${trusted.minute.toString().padLeft(2, '0')}',
                              Colors.teal.shade800,
                            ),
                            const SizedBox(height: 8),
                            _buildClockRow(
                              'حالة الساعة:',
                              report == null
                                  ? 'جارٍ الفحص...'
                                  : (report.anomalyDetected
                                        ? 'تم رصد انحراف ⚠️'
                                        : 'سليمة ✅'),
                              (report?.anomalyDetected ?? false)
                                  ? Colors.orange.shade900
                                  : Colors.green.shade800,
                            ),
                            const SizedBox(height: 14),
                            OutlinedButton.icon(
                              onPressed: () async {
                                await anomalies.trustCurrentTime();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        '✅ تم اعتماد وقت النظام الحالي كوقت موثوق',
                                      ),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                  setState(() {});
                                }
                              },
                              icon: const Icon(
                                Icons.verified_rounded,
                                size: 18,
                              ),
                              label: const Text('اعتماد الوقت الحالي'),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Thermal Receipt Printer & Cash Drawer Card
              const ThermalPrinterCard(),

              const SizedBox(height: 24),

              // User Accounts & Permissions Card
              const UserManagementCard(),

              const SizedBox(height: 24),

              // Audit Log Card
              CustomCardWidget(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.receipt_long_rounded,
                          color: AppTheme.primaryColor,
                          size: 22,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'سجل العمليات الحساسة (Audit Log)',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'تتبّع العمليات التي قد تؤثر على البيانات (حذف أعضاء/دفعات، استعادة نسخ احتياطية).',
                      style: TextStyle(fontSize: 12.5, color: Colors.grey),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _showAuditLogDialog,
                      icon: const Icon(Icons.visibility_rounded, size: 18),
                      label: const Text('عرض سجل العمليات'),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Backup and Restore Management Card
              CustomCardWidget(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'إدارة النسخ الاحتياطية',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _showBackupsHistoryDialog,
                          icon: const Icon(Icons.history, size: 18),
                          label: Text(
                            'سجل النسخ المحفوظة (${_localBackups.length})',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.blue.withValues(alpha: 0.1),
                        child: const Icon(
                          Icons.backup_rounded,
                          color: Colors.blue,
                        ),
                      ),
                      title: const Text(
                        'إنشاء نسخة احتياطية فورية الآن',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: const Text(
                        'أخذ لقطة فورية من قاعدة البيانات وحفظها في مجلد النسخ التلقائي',
                      ),
                      trailing: ElevatedButton(
                        onPressed: _isLoading ? null : _createQuickBackup,
                        child: const Text('نسخ الآن'),
                      ),
                    ),
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.indigo.withValues(alpha: 0.1),
                        child: const Icon(Icons.key_rounded, color: Colors.indigo),
                      ),
                      title: const Text(
                        'مفتاح تشفير النسخ الاحتياطية',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: const Text(
                        'انسخ المفتاح أو استورده عند نقل النسخة لجهاز آخر — النسخ مش هتتفك بدونه',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'عرض/نسخ المفتاح',
                            icon: const Icon(Icons.visibility_outlined),
                            onPressed: _showEncryptionKey,
                          ),
                          IconButton(
                            tooltip: 'استيراد مفتاح',
                            icon: const Icon(Icons.file_upload_outlined),
                            onPressed: _importEncryptionKey,
                          ),
                        ],
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.green.withValues(alpha: 0.1),
                        child: const Icon(
                          Icons.usb_rounded,
                          color: Colors.green,
                        ),
                      ),
                      title: const Text(
                        'نسخ احتياطي بنقرة واحدة على فلاشة USB ⚡',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: const Text(
                        'يكشف الفلاشات المتصلة ويأخذ نسخة كاملة فوراً في gym_backups على الفلاشة — حماية كاملة عند تعطل القرص الصلب',
                      ),
                      trailing: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green.shade700,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.eject_rounded, size: 16),
                        label: const Text('نسخ على USB'),
                        onPressed: _isLoading ? null : _backupToUsb,
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.purple.withValues(alpha: 0.1),
                        child: const Icon(
                          Icons.drive_folder_upload_rounded,
                          color: Colors.purple,
                        ),
                      ),
                      title: const Text(
                        'تصدير نسخة احتياطية إلى مجلد خارجي أو فلاشة (Export)',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: const Text(
                        'حفظ نسخة كاملة من البيانات في مجلد تختاره بنفسك',
                      ),
                      trailing: OutlinedButton(
                        onPressed: _isLoading ? null : _exportBackupToFolder,
                        child: const Text('اختيار المجلد'),
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.orange.withValues(alpha: 0.1),
                        child: const Icon(
                          Icons.restore_page_rounded,
                          color: Colors.orange,
                        ),
                      ),
                      title: const Text(
                        'استعادة من ملف نسخة احتياطية خارجي (.db)',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: const Text(
                        'استرجاع بيانات المشتركين والعمليات من ملف نسخة سابقة',
                      ),
                      trailing: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.orange.shade800,
                        ),
                        onPressed: _isLoading ? null : _restoreFromCustomFile,
                        child: const Text('اختيار ملف'),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Audio Feedback Preferences Card
              CustomCardWidget(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'التنبيهات الصوتية للبوابة والباركود 🔊',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'نغمات صوتية فورية تميز 4 حالات الدخول عند تمرير الباركود أو تسجيل الحضور:',
                      style: TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '1️⃣ دخول سليم: نغمة ترحيبية صاعدة\n2️⃣ اشتراك أوشك على الانتهاء (1-3 أيام): تنبيه لطيف مكرر\n3️⃣ اشتراك منتهي أو مجمد: نغمة رفض منخفضة\n4️⃣ تكرار الدخول في نفس اليوم: 3 نقرات قصيرة',
                      style: TextStyle(
                        color: Colors.black87,
                        fontSize: 12,
                        height: 1.8,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: CircleAvatar(
                        backgroundColor: AudioFeedbackService.isMuted
                            ? Colors.grey.withValues(alpha: 0.1)
                            : Colors.blue.withValues(alpha: 0.1),
                        child: Icon(
                          AudioFeedbackService.isMuted
                              ? Icons.volume_off
                              : Icons.volume_up,
                          color: AudioFeedbackService.isMuted
                              ? Colors.grey
                              : Colors.blue,
                        ),
                      ),
                      title: const Text(
                        'تفعيل الأصوات التنبيهية',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        AudioFeedbackService.isMuted
                            ? 'الأصوات مكتومة حالياً'
                            : '٤ نغمات حسب حالة الدخول: سليم / قريب الانتهاء / منتهي-مجمد / مكرر',
                      ),
                      value: !AudioFeedbackService.isMuted,
                      onChanged: (enabled) {
                        setState(() {
                          AudioFeedbackService.isMuted = !enabled;
                        });
                        if (enabled) {
                          AudioFeedbackService.playSuccess();
                        }
                      },
                    ),
                    const Divider(),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.green.shade700,
                            side: BorderSide(color: Colors.green.shade300),
                          ),
                          icon: const Icon(
                            Icons.check_circle_outline,
                            color: Colors.green,
                            size: 16,
                          ),
                          label: const Text('دخول سليم'),
                          onPressed: () => AudioFeedbackService.playSuccess(),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.blue.shade800,
                            side: BorderSide(color: Colors.blue.shade200),
                          ),
                          icon: const Icon(
                            Icons.schedule,
                            color: Colors.blue,
                            size: 16,
                          ),
                          label: const Text('أوشك على الانتهاء'),
                          onPressed: () =>
                              AudioFeedbackService.playExpiringSoon(),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red.shade800,
                            side: BorderSide(color: Colors.red.shade200),
                          ),
                          icon: const Icon(
                            Icons.block_flipped,
                            color: Colors.red,
                            size: 16,
                          ),
                          label: const Text('منتهي / مجمد'),
                          onPressed: () => AudioFeedbackService.playRejection(),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.orange.shade800,
                            side: BorderSide(color: Colors.orange.shade300),
                          ),
                          icon: const Icon(
                            Icons.repeat_rounded,
                            color: Colors.orange,
                            size: 16,
                          ),
                          label: const Text('تكرار الدخول'),
                          onPressed: () => AudioFeedbackService.playDuplicate(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // System Preferences Card
              CustomCardWidget(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'تخصيص النظام',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: theme.colorScheme.primary.withValues(
                          alpha: 0.1,
                        ),
                        child: Icon(
                          Icons.language,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      title: const Text('اللغة'),
                      trailing: const Text(
                        'العربية (افتراضي)',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'اللغة الحالية: العربية - التطبيق مصمم للعمل باللغة العربية بشكل كامل',
                            ),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                    ),
                    const Divider(),
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.indigo.withValues(alpha: 0.1),
                        child: const Icon(
                          Icons.dark_mode_outlined,
                          color: Colors.indigo,
                        ),
                      ),
                      title: const Text('الوضع الليلي (Dark Mode)'),
                      subtitle: const Text(
                        'دعم الثيم الداكن سيتم تفعيله تلقائياً في التحديث القادم',
                      ),
                      trailing: Switch(
                        value: false,
                        onChanged: (v) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'الوضع الليلي قيد التجهيز وسيتاح قريباً',
                              ),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_isLoading)
            const Positioned.fill(
              child: ColoredBox(
                color: Color(0x33000000),
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
        ],
      ),
    );
  }
}
