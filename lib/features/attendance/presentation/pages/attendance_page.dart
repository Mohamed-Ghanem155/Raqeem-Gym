import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../injection_container.dart';
import '../../../../core/services/external_scanner_service.dart';
import '../../../../core/utils/platform_utils.dart';
import '../bloc/attendance_bloc.dart';
import '../bloc/attendance_event.dart';
import '../bloc/attendance_state.dart';
import '../widgets/attendance_input_widget.dart';
import '../widgets/attendance_table_widget.dart';
import '../widgets/mobile_attendance_card_widget.dart';
import '../../../../core/widgets/custom_header_widget.dart';
import '../../../../core/widgets/custom_card_widget.dart';
import '../../../../core/services/audio_feedback_service.dart';
import '../../../../core/utils/scanner_burst_detector.dart';
import '../../../pt/data/datasources/pt_local_data_source.dart';

class AttendancePage extends StatefulWidget {
  const AttendancePage({super.key});

  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage> {
  /// البلوك يُنشأ في الـ State حتى تتشارك المستمرة فيه المستمع (الماسح) والصفحة.
  late final AttendanceBloc _bloc;
  late final ScannerBurstDetector _scanner;
  StreamSubscription<String>? _externalSub;
  String? _lastIdentifier;

  @override
  void initState() {
    super.initState();
    _bloc = sl<AttendanceBloc>()..add(LoadTodayAttendanceEvent());
    // مستمع عالمي للماسح: البطاقة تُقرأ بدون لمس الفأرة حتى لو المؤشر خارج الحقل
    _scanner = ScannerBurstDetector(
      onComplete: (code) {
        _lastIdentifier = code;
        if (mounted) _bloc.add(RegisterAttendanceEvent(identifier: code));
      },
    );
    HardwareKeyboard.instance.addHandler(_scanner.handleKeyEvent);

    // ماسح Serial/Bluetooth الخارجي يبعت نفس شكل الكود.
    _externalSub = sl<ExternalScannerService>().codes.listen((code) {
      _lastIdentifier = code;
      if (mounted) _bloc.add(RegisterAttendanceEvent(identifier: code));
    });
  }

  @override
  void dispose() {
    _externalSub?.cancel();
    HardwareKeyboard.instance.removeHandler(_scanner.handleKeyEvent);
    _scanner.dispose();
    _bloc.close();
    super.dispose();
  }

  /// كارت خطأ واضح مع زر إعادة المحاولة (بدل spinner لا ينتهي).
  Widget _buildErrorCard({required String message, required VoidCallback onRetry}) {
    return CustomCardWidget(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 52, color: Colors.red.shade300),
            const SizedBox(height: 12),
            Text(
              'حدث خطأ',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.red.shade700),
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
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _handleAttendanceAudio(String message) {
    if (message.contains('حضوره') && message.contains('بالفعل')) {
      AudioFeedbackService.playDuplicate(); // تكرار الدخول في نفس الوردية/اليوم
      return;
    }
    if (message.contains('سينتهي خلال')) {
      AudioFeedbackService.playExpiringSoon(); // أوشك على الانتهاء
      return;
    }
    if (message.startsWith('⚠️') || message.startsWith('❄️')) {
      AudioFeedbackService.playRejection(); // منتهي أو مجمد
      return;
    }
    AudioFeedbackService.playSuccess();
  }

  void _showDuplicateDialog(String message, String? identifier) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.person_off_rounded, color: Colors.orange, size: 26),
            SizedBox(width: 8),
            Text('تسجيل دخول مكرر'),
          ],
        ),
        content: Text(
          '$message\n\nهل تؤكد تسجيل دخول جديد للعضو اليوم؟',
          style: const TextStyle(fontSize: 13, height: 1.7),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton.icon(
            icon: const Icon(Icons.login_rounded, size: 18),
            label: const Text('تأكيد دخول جديد'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange.shade800, foregroundColor: Colors.white),
            onPressed: () {
              Navigator.pop(ctx);
              // نستخدم كود العضو الذي ظهر له الحوار نفسه، لا آخر كود
              // قد يصل من الماسح أثناء فتح الحوار.
              if (identifier != null) {
                _bloc.add(
                  RegisterAttendanceEvent(identifier: identifier, force: true),
                );
              }
            },
          ),
        ],
      ),
    );
  }


  Future<void> _checkAndPromptPtSession(String identifier) async {
    try {
      final ds = sl<PtLocalDataSource>();
      final ptSub = await ds.findActivePtSubscription(identifier);
      if (ptSub != null && mounted) {
        final ptEntity = ptSub.toEntity();
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Row(
              children: [
                Icon(Icons.fitness_center_rounded, color: Colors.deepPurple, size: 26),
                SizedBox(width: 8),
                Text('تسجيل حصة تدريب خاص (PT)'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'المشترك "${ptEntity.memberName}" لديه اشتراك تدريب خاص نشط مع كابتن "${ptEntity.trainerName}"!',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Text(
                  'الرصيد: متبقي ${ptEntity.remainingSessions} من أصل ${ptEntity.totalSessions} حصة (باقة ${ptEntity.packageType}).',
                  style: const TextStyle(color: Colors.deepPurple, fontSize: 12),
                ),
                const SizedBox(height: 12),
                const Text('هل تريد تسجيل حضور حصة تدريب خاص وخصمها من رصيده الآن؟', style: TextStyle(fontSize: 13)),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('حضور عام فقط (بدون حصة)'),
              ),
              ElevatedButton.icon(
                icon: const Icon(Icons.check_circle_outline, size: 18),
                label: const Text('تسجيل حصة PT (-1)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  Navigator.pop(ctx);
                  try {
                    await ds.deductPtSession(ptEntity.id!, 'تم تسجيل الحصة عند الحضور بالاستقبال');
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('تم خصم حصة PT بنجاح للعضو ${ptEntity.memberName} مع كابتن ${ptEntity.trainerName} 💪 (المتبقي: ${ptEntity.remainingSessions - 1} حصة)'),
                          backgroundColor: Colors.deepPurple,
                        ),
                      );
                    }
                  } catch (_) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('تعذّر خصم حصة التدريب الخاص — لم يتم خصمها، حاول من صفحة PT'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        );
      }
    } catch (_) {}
  }

  bool _isDuplicateMessage(String message) =>
      message.contains('مسجل حضوره اليوم بالفعل') || message.contains('في هذه الوردية بالفعل');

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _bloc,
      child: BlocListener<AttendanceBloc, AttendanceState>(
        listener: (context, state) {
          if (state is AttendanceError) {
            _handleAttendanceAudio(state.message);
            final msg = state.message;
            if (_isDuplicateMessage(msg)) {
              _showDuplicateDialog(msg, _lastIdentifier); // دخول غير ممنوع — قرار الموظف فقط
              return;
            }
            debugPrint('[AttendancePage] attendance error: ${state.message}');
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  state.message.isNotEmpty ? state.message : 'تعذّر تنفيذ العملية على سجل الحضور',
                ),
                backgroundColor: Colors.red,
              ),
            );
          } else if (state is AttendanceRegisteredSuccess) {
            _handleAttendanceAudio(state.message);
            if (_lastIdentifier != null) {
              _checkAndPromptPtSession(_lastIdentifier!);
            }
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: state.isWarning ? Colors.orange[800] : Colors.green,
                duration: Duration(seconds: state.isWarning ? 4 : 2),
              ),
            );
          }
        },
        child: Padding(
          padding: EdgeInsets.all(PlatformUtils.isMobile ? 12.w : 24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BlocBuilder<AttendanceBloc, AttendanceState>(
                builder: (context, state) {
                  final count = state is AttendanceLoaded ? state.records.length : 0;
                  return CustomHeaderWidget(
                    title: 'سجل الحضور اليومي',
                    subtitle: 'إدارة وتسجيل حضور الأعضاء ($count عضو اليوم) — امسح البطاقة بدون لمس الفأرة',
                    actions: [
                      IconButton(
                        icon: const Icon(Icons.refresh_rounded),
                        tooltip: 'تحديث',
                        onPressed: () =>
                            context.read<AttendanceBloc>().add(LoadTodayAttendanceEvent()),
                      ),
                    ],
                  );
                },
              ),
              SizedBox(height: PlatformUtils.isMobile ? 14.h : 32),
              Builder(
                builder: (context) => AttendanceInputWidget(
                  onRegister: (identifier) {
                    _lastIdentifier = identifier;
                    context.read<AttendanceBloc>().add(RegisterAttendanceEvent(identifier: identifier));
                  },
                ),
              ),
              SizedBox(height: PlatformUtils.isMobile ? 12.h : 24),
              Expanded(
                child: BlocBuilder<AttendanceBloc, AttendanceState>(
                  buildWhen: (previous, current) =>
                      current is AttendanceLoaded ||
                      current is AttendanceLoading ||
                      current is AttendanceError,
                  builder: (context, state) {
                    if (state is AttendanceLoading) {
                      return const Center(child: CircularProgressIndicator());
                    } else if (state is AttendanceError) {
                      return _buildErrorCard(
                        message: 'تعذّر تحميل سجل الحضور من قاعدة البيانات',
                        onRetry: () =>
                            context.read<AttendanceBloc>().add(LoadTodayAttendanceEvent()),
                      );
                    } else if (state is AttendanceLoaded) {
                      if (PlatformUtils.isMobile) {
                        if (state.records.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.how_to_reg_outlined, size: 48.r, color: Colors.grey.shade400),
                                SizedBox(height: 8.h),
                                Text(
                                  'لم يتم تسجيل أي حضور اليوم',
                                  style: TextStyle(fontSize: 13.5.sp, color: Colors.grey.shade600),
                                ),
                              ],
                            ),
                          );
                        }
                        return ListView.separated(
                          itemCount: state.records.length,
                          separatorBuilder: (_, __) => SizedBox(height: 8.h),
                          itemBuilder: (context, index) {
                            final record = state.records[index];
                            return MobileAttendanceCardWidget(
                              record: record,
                              onDelete: record.id != null
                                  ? () {
                                      context.read<AttendanceBloc>().add(DeleteAttendanceEvent(id: record.id!));
                                    }
                                  : null,
                            );
                          },
                        );
                      }
                      return AttendanceTableWidget(
                        records: state.records,
                        onDelete: (id) {
                          context.read<AttendanceBloc>().add(DeleteAttendanceEvent(id: id));
                        },
                      );
                    }
                    return const SizedBox();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
