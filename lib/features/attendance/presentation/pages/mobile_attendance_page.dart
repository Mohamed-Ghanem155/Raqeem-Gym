import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/platform_utils.dart';
import '../../../../injection_container.dart';
import '../../../../core/services/external_scanner_service.dart';
import '../../domain/entities/attendance_record.dart';
import '../bloc/attendance_bloc.dart';
import '../bloc/attendance_event.dart';
import '../bloc/attendance_state.dart';
import '../widgets/mobile_attendance_card_widget.dart';

/// صفحة الحضور للموبايل فقط.
/// زر المسح يفتح كاميرا الباركود، مع إدخال يدوي كبديل.
/// الكاميرا محجوبة تمامًا على الديسكتوب عبر PlatformUtils.isMobile.
class MobileAttendancePage extends StatefulWidget {
  const MobileAttendancePage({super.key});

  @override
  State<MobileAttendancePage> createState() => _MobileAttendancePageState();
}

class _MobileAttendancePageState extends State<MobileAttendancePage> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  int _lastScan = 0;
  StreamSubscription<String>? _externalSub;
  late final AttendanceBloc _bloc;

  @override
  void initState() {
    super.initState();
    _bloc = sl<AttendanceBloc>()..add(LoadTodayAttendanceEvent());
    _externalSub = sl<ExternalScannerService>().codes.listen((code) {
      if (!mounted) return;
      _bloc.add(RegisterAttendanceEvent(identifier: code));
    });
  }

  @override
  void dispose() {
    _externalSub?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _register() {
    final value = _controller.text.trim();
    if (value.isEmpty) {
      _focus.requestFocus();
      return;
    }
    _bloc.add(RegisterAttendanceEvent(identifier: value));
    _controller.clear();
  }

  /// شاشة مسح بالكاميرا — تُفتح على الموبايل فقط.
  void _openScanner() {
    if (!PlatformUtils.isMobile) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            title: const Text('مسح باركود الحضور'),
          ),
          body: Stack(
            children: [
              MobileScanner(
                onDetect: (capture) {
                  final code = capture.barcodes.firstOrNull?.rawValue?.trim();
                  if (code == null || code.isEmpty) return;
                  final now = DateTime.now().millisecondsSinceEpoch;
                  if (now - _lastScan < 2000) return; // منع التكرار
                  _lastScan = now;
                  Navigator.of(context).pop();
                  if (!mounted) return;
                  _bloc.add(RegisterAttendanceEvent(identifier: code));
                },
              ),
              const Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: EdgeInsets.only(bottom: 28),
                  child: Text(
                    'وجّه الكاميرا نحو باركود العضو',
                    style: TextStyle(color: Colors.white, fontSize: 14),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _bloc,
      child: BlocListener<AttendanceBloc, AttendanceState>(
        listener: (context, state) {
          if (state is AttendanceRegisteredSuccess) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: state.isWarning ? Colors.orange.shade800 : Colors.green.shade700,
              ),
            );
          } else if (state is AttendanceError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.message), backgroundColor: Colors.red.shade700),
            );
          }
        },
        child: BlocBuilder<AttendanceBloc, AttendanceState>(
          builder: (context, state) {
            final records = state is AttendanceLoaded ? state.records : <AttendanceRecord>[];

            return Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(12.w, 12.h, 12.w, 8.h),
                  child: Column(
                    children: [
                      InkWell(
                        onTap: _openScanner,
                        borderRadius: BorderRadius.circular(22.r),
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(vertical: 22.h),
                          decoration: BoxDecoration(
                            gradient: AppTheme.accentGradient,
                            borderRadius: BorderRadius.circular(22.r),
                          ),
                          child: Column(
                            children: [
                              Icon(Icons.qr_code_scanner_rounded, size: 44.r, color: Colors.white),
                              SizedBox(height: 8.h),
                              Text(
                                'امسح الباركود أو أدخل كود العضو',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(height: 3.h),
                              Text(
                                'اضغط لفتح الكاميرا، أو اكتب الكود في الحقل للإدخال اليدوي',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 10.5.sp,
                                  color: Colors.white.withValues(alpha: 0.82),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: 10.h),
                      // سحب الحقل لأعلى = تسجيل حضور (بالإضافة للزر والـ Enter).
                      Dismissible(
                        key: const ValueKey('att_swipe_register'),
                        direction: DismissDirection.up,
                        background: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.green.shade700,
                            borderRadius: BorderRadius.circular(14.r),
                          ),
                          child: const Icon(Icons.login_rounded, color: Colors.white),
                        ),
                        confirmDismiss: (_) async {
                          _register();
                          return false; // الحقل يفضله ظاهرًا
                        },
                        child: TextField(
                          controller: _controller,
                          focusNode: _focus,
                          onSubmitted: (_) => _register(),
                          textInputAction: TextInputAction.go,
                          decoration: InputDecoration(
                            hintText: 'كود العضو أو رقم الهاتف...',
                            prefixIcon: const Icon(Icons.fingerprint_rounded),
                            filled: true,
                            fillColor: Colors.white,
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.check_circle_rounded),
                              color: AppTheme.accentColor,
                              onPressed: _register,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14.r),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14.w),
                  child: Row(
                    children: [
                      Text(
                        'حضور اليوم',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${records.length} سجل',
                        style: TextStyle(fontSize: 11.sp, color: AppTheme.textLightColor),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 6.h),
                Expanded(
                  child: state is AttendanceLoading
                      ? Center(child: CircularProgressIndicator(color: AppTheme.accentColor))
                      : state is AttendanceError
                          ? Center(child: Text(state.message))
                          : records.isEmpty
                              ? const Center(child: Text('لا توجد سجلات حضور اليوم'))
                              : ListView.separated(
                                  padding: EdgeInsets.fromLTRB(12.w, 4.h, 12.w, 20.h),
                                  itemCount: records.length,
                                  separatorBuilder: (_, __) => SizedBox(height: 8.h),
                                  itemBuilder: (context, i) {
                                    final record = records[i];
                                    if (record.id == null) {
                                      return MobileAttendanceCardWidget(record: record);
                                    }
                                    return Dismissible(
                                      key: ValueKey('att_${record.id}'),
                                      direction: DismissDirection.endToStart,
                                      background: Container(
                                        alignment: Alignment.centerLeft,
                                        padding: EdgeInsets.symmetric(horizontal: 18.w),
                                        decoration: BoxDecoration(
                                          color: Colors.red.shade700,
                                          borderRadius: BorderRadius.circular(16.r),
                                        ),
                                        child: Icon(Icons.delete_rounded, color: Colors.white),
                                      ),
                                      onDismissed: (_) {
                                        context.read<AttendanceBloc>().add(
                                              DeleteAttendanceEvent(id: record.id!),
                                            );
                                      },
                                      child: MobileAttendanceCardWidget(
                                        record: record,
                                        onDelete: () => context.read<AttendanceBloc>().add(
                                              DeleteAttendanceEvent(id: record.id!),
                                            ),
                                      ),
                                    );
                                  },
                                ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
