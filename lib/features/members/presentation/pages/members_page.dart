import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../core/utils/export_directory.dart';
import 'package:intl/intl.dart';
import '../../../../injection_container.dart';
import '../../../../core/utils/platform_utils.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../core/services/pdf_export_service.dart';
import '../../../../core/services/dialog_bus.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../domain/entities/member.dart';
import '../bloc/members_bloc.dart';
import '../bloc/members_event.dart';
import '../bloc/members_state.dart';
import '../widgets/members_filter_widget.dart';
import '../widgets/members_header_widget.dart';
import '../widgets/members_table_widget.dart';
import '../widgets/mobile_member_card_widget.dart';
import '../widgets/add_member_dialog.dart';
import '../widgets/ledger_transfer_dialog.dart';
import '../widgets/edit_member_dialog.dart';
import '../widgets/member_profile_dialog.dart';

class MembersPage extends StatefulWidget {
  const MembersPage({super.key});

  @override
  State<MembersPage> createState() => _MembersPageState();
}

class _MembersPageState extends State<MembersPage> {
  String _currentQuery = '';
  String _currentFilter = 'الكل';

  @override
  void initState() {
    super.initState();
    // تحميل القائمة مرة واحدة عند فتح التبويب (الـ Bloc مشترك/دائم).
    sl<MembersBloc>().add(LoadMembersEvent());
    // F2 من أي صفحة → نافذة الإضافة تُفتح فور ظهور هذا التبويب
    DialogBus().addMemberRequest.addListener(_onAddRequest);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onAddRequest());
  }

  @override
  void dispose() {
    DialogBus().addMemberRequest.removeListener(_onAddRequest);
    super.dispose();
  }

  void _onAddRequest() {
    if (!mounted) return;
    if (DialogBus().consumeAddMemberRequest()) {
      _openAddMemberDialog();
    }
  }

  void _openAddMemberDialog() {
    showDialog(
      context: context,
      builder: (_) => AddMemberDialog(
        onAdd: (member) {
          // الوصول عبر sl — سياقنا هنا أعلى من BlocProvider بداخل الصفحة؛
          // context.read من هنا كان يرمي ProviderNotFoundException بصمت في Release.
          sl<MembersBloc>().add(AddMemberEvent(member: member));
        },
      ),
    );
  }

  void _openLedgerTransferDialog() {
    showDialog(context: context, builder: (_) => const LedgerTransferDialog());
  }

  void _dispatchSearch(BuildContext context) {
    if (_currentFilter == 'الكل' && _currentQuery.isEmpty) {
      context.read<MembersBloc>().add(LoadMembersEvent());
    } else {
      context.read<MembersBloc>().add(
        SearchMembersEvent(query: _currentQuery, filter: _currentFilter),
      );
    }
  }

  Future<void> _exportMembersToCsv(
    BuildContext context,
    List<Member> members,
  ) async {
    try {
      String? selectedDir = await pickExportDirectory(
        dialogTitle: 'اختر مجلد حفظ قائمة الأعضاء',
      );
      if (selectedDir == null) return;

      final buffer = StringBuffer();
      // UTF-8 BOM for Microsoft Excel Arabic support
      buffer.write('\uFEFF');
      buffer.writeln(
        'كود العضو,اسم العضو,رقم الهاتف,نوع الاشتراك,تاريخ البداية,تاريخ الانتهاء,الحالة,الطول,الوزن,البرنامج التدريبي,ملاحظات',
      );

      for (final m in members) {
        final code = m.code ?? m.id?.toString() ?? '';
        buffer.writeln(
          '"$code","${m.name}","${m.phone ?? ''}","${m.subscriptionType}","${m.startDate}","${m.endDate}","${m.status}",${m.height ?? ''},${m.weight ?? ''},"${m.trainingProgram ?? ''}","${m.notes ?? ''}"',
        );
      }

      final nowStr = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final filePath = exportFilePath(selectedDir, 'قائمة_الأعضاء_$nowStr.csv');
      final file = File(filePath);
      await file.writeAsString(buffer.toString());

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✅ تم تصدير بيانات ${members.length} عضو بنجاح إلى ملف Excel/CSV',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('[MembersPage] CSV export failed: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ تعذّر تصدير الملف، حاول مرة أخرى'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// تصدير كشف الأعضاء إلى PDF.
  Future<void> _exportMembersToPdf(
    BuildContext context,
    List<Member> members,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final profile = sl<GymProfileService>().profile;
      final service = PdfExportService(
        gymName: profile.gymName,
        gymAddress: profile.address,
        gymPhone: profile.phone,
        slogan: profile.slogan,
        currency: profile.currency,
      );

      final bytes = await service.buildMembersReportPdf(
        members: members
            .map(
              (m) => {
                'code': m.code ?? m.id?.toString() ?? '—',
                'name': m.name,
                'phone': m.phone ?? '—',
                'subscriptionType': m.subscriptionType,
                'endDate': m.endDate,
                'status': m.status,
              },
            )
            .toList(),
      );

      if (!context.mounted) return;
      final nowStr = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName = 'كشف_الأعضاء_$nowStr.pdf';

      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Row(
            children: [
              Icon(Icons.picture_as_pdf_rounded, color: Colors.redAccent),
              SizedBox(width: 8),
              Text('تم إنشاء كشف الأعضاء'),
            ],
          ),
          content: Text(
            'عدد الأعضاء في الكشف: ${members.length}',
            style: const TextStyle(fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'cancel'),
              child: const Text('إلغاء'),
            ),
            TextButton.icon(
              onPressed: () => Navigator.pop(ctx, 'save'),
              icon: const Icon(Icons.save_alt_rounded, size: 18),
              label: const Text('حفظ ملف PDF'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
              ),
              onPressed: () => Navigator.pop(ctx, 'print'),
              icon: const Icon(Icons.print_rounded, size: 18),
              label: const Text('طباعة'),
            ),
          ],
        ),
      );

      if (choice == 'print') {
        await service.printPdf(bytes, fileName);
      } else if (choice == 'save') {
        final dir = await pickExportDirectory(
          dialogTitle: 'اختر مجلد حفظ كشف الأعضاء',
        );
        if (dir == null) return;
        final saved = await service.savePdfToFile(
          bytes,
          exportFilePath(dir, fileName),
        );
        messenger.showSnackBar(
          SnackBar(
            content: Text('✅ تم حفظ الكشف بنجاح: ${saved.path}'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('[MembersPage] PDF export failed: $e');
      messenger.showSnackBar(
        const SnackBar(
          content: Text('❌ تعذّر تصدير ملف PDF، حاول مرة أخرى'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// كارت خطأ واضح مع زر إعادة المحاولة (بدل استبدال الجدول بنص أحمر).
  Widget _buildErrorCard({
    required String message,
    required VoidCallback onRetry,
  }) {
    return CustomCardWidget(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 52, color: Colors.red.shade300),
            const SizedBox(height: 12),
            Text(
              'حدث خطأ',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.red.shade700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('إعادة المحاولة'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// جدول الأعضاء مع كل إجراءاته (عرض/تعديل/حذف).
  Widget _buildMembersTable(BuildContext context, List<Member> members) {
    return MembersTableWidget(
      members: members,
      onViewProfile: (member) {
        showDialog(
          context: context,
          builder: (_) => MemberProfileDialog(
            member: member,
            onRenewed: () {
              context.read<MembersBloc>().add(LoadMembersEvent());
            },
          ),
        );
      },
      onEdit: (member) {
        showDialog(
          context: context,
          builder: (_) => EditMemberDialog(
            member: member,
            onEdit: (updatedMember) {
              context.read<MembersBloc>().add(
                UpdateMemberEvent(member: updatedMember),
              );
            },
          ),
        );
      },
      onDelete: (member) {
        // الحذف من صلاحية المدير فقط
        if (!(sl<AuthService>().currentUser?.canDeleteMembers ?? false)) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('⛔ حذف الأعضاء متاح للمدير فقط'),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }
        showDialog(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('تأكيد الحذف'),
            content: Text(
              'هل أنت متأكد من حذف العضو "${member.name}"؟\nسيتم حذف جميع بياناته بشكل نهائي.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  context.read<MembersBloc>().add(
                    DeleteMemberEvent(id: member.id!),
                  );
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text('حذف', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        );
      },
    );
  }

  /// عرض الأعضاء: جدول لسطح المكتب، وبطاقات عصرية للهاتف
  Widget _buildMembersView(BuildContext context, List<Member> members) {
    if (!PlatformUtils.isMobile) {
      return _buildMembersTable(context, members);
    }

    if (members.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.people_outline_rounded,
              size: 48.r,
              color: Colors.grey.shade400,
            ),
            SizedBox(height: 8.h),
            Text(
              'لا يوجد أعضاء مطابقين للبحث',
              style: TextStyle(fontSize: 13.5.sp, color: Colors.grey.shade600),
            ),
          ],
        ),
      );
    }

    final isAdmin = sl<AuthService>().currentUser?.canDeleteMembers ?? false;

    return ListView.separated(
      itemCount: members.length,
      separatorBuilder: (_, __) => SizedBox(height: 10.h),
      itemBuilder: (context, index) {
        final member = members[index];
        return MobileMemberCardWidget(
          member: member,
          onViewProfile: () {
            showDialog(
              context: context,
              builder: (_) => MemberProfileDialog(
                member: member,
                onRenewed: () {
                  context.read<MembersBloc>().add(LoadMembersEvent());
                },
              ),
            );
          },
          onEdit: () {
            showDialog(
              context: context,
              builder: (_) => EditMemberDialog(
                member: member,
                onEdit: (updatedMember) {
                  context.read<MembersBloc>().add(
                    UpdateMemberEvent(member: updatedMember),
                  );
                },
              ),
            );
          },
          onDelete: isAdmin
              ? () {
                  showDialog(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('تأكيد الحذف'),
                      content: Text(
                        'هل أنت متأكد من حذف العضو "${member.name}"؟',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('إلغاء'),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            Navigator.pop(dialogContext);
                            context.read<MembersBloc>().add(
                              DeleteMemberEvent(id: member.id!),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                          ),
                          child: const Text(
                            'حذف',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  );
                }
              : null,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = PlatformUtils.isMobile;

    return BlocProvider<MembersBloc>.value(
      value: sl<MembersBloc>(),
      child: Builder(
        builder: (context) => BlocListener<MembersBloc, MembersState>(
          listener: (context, state) {
            if (state is MembersActionSuccess) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: Colors.green,
                ),
              );
            } else if (state is MembersActionError) {
              debugPrint(
                '[MembersPage] members action error: ${state.message}',
              );
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('تعذّر تنفيذ العملية على بيانات العضو'),
                  backgroundColor: Colors.red,
                ),
              );
            } else if (state is MembersError) {
              debugPrint('[MembersPage] members load error: ${state.message}');
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('تعذّر تحميل بيانات الأعضاء، حاول مرة أخرى'),
                  backgroundColor: Colors.red,
                ),
              );
            }
          },
          child: Padding(
            padding: EdgeInsets.all(isMobile ? 12.w : 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BlocBuilder<MembersBloc, MembersState>(
                  builder: (context, state) {
                    int count = 0;
                    List<Member> loadedMembers = [];
                    if (state is MembersLoaded) {
                      count = state.members.length;
                      loadedMembers = state.members;
                    } else if (state is MembersActionSuccess) {
                      count = state.members.length;
                      loadedMembers = state.members;
                    } else if (state is MembersActionError) {
                      count = state.members.length;
                      loadedMembers = state.members;
                    }
                    return Row(
                      children: [
                        Expanded(
                          child: MembersHeaderWidget(
                            memberCount: count,
                            onExportPressed: loadedMembers.isEmpty
                                ? null
                                : () => _exportMembersToCsv(
                                    context,
                                    loadedMembers,
                                  ),
                            onExportPdfPressed: loadedMembers.isEmpty
                                ? null
                                : () => _exportMembersToPdf(
                                    context,
                                    loadedMembers,
                                  ),
                            onAddPressed: _openAddMemberDialog,
                            onLedgerTransferPressed: _openLedgerTransferDialog,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.refresh_rounded),
                          tooltip: 'تحديث',
                          onPressed: () => context.read<MembersBloc>().add(
                            LoadMembersEvent(),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                SizedBox(height: isMobile ? 14.h : 32),
                MembersFilterWidget(
                  onSearch: (query) {
                    _currentQuery = query;
                    _dispatchSearch(context);
                  },
                  onFilterChanged: (filter) {
                    _currentFilter = filter;
                    _dispatchSearch(context);
                  },
                ),
                SizedBox(height: isMobile ? 12.h : 24),
                Expanded(
                  child: BlocBuilder<MembersBloc, MembersState>(
                    builder: (context, state) {
                      if (state is MembersError) {
                        return _buildErrorCard(
                          message:
                              'تعذّر تحميل قائمة الأعضاء من قاعدة البيانات',
                          onRetry: () => _dispatchSearch(context),
                        );
                      }

                      final List<Member> members;
                      if (state is MembersLoaded) {
                        members = state.members;
                      } else if (state is MembersLoading) {
                        members = state.members;
                      } else if (state is MembersActionSuccess) {
                        members = state.members;
                      } else if (state is MembersActionError) {
                        members = state.members;
                      } else {
                        return const Center(child: CircularProgressIndicator());
                      }

                      if (members.isEmpty && state is MembersLoading) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      return _buildMembersView(context, members);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
