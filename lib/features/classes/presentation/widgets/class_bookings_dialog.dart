import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/fitness_class_service.dart';
import '../../../../core/services/gym_profile_service.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/fitness_class.dart';
import '../../domain/entities/class_booking.dart';
import 'package:gym/core/utils/platform_utils.dart';
import 'package:gym/core/utils/external_launcher.dart';

class ClassBookingsDialog extends StatefulWidget {
  final FitnessClass fitnessClass;
  final String bookingDate;
  final VoidCallback? onUpdated;

  const ClassBookingsDialog({
    super.key,
    required this.fitnessClass,
    required this.bookingDate,
    this.onUpdated,
  });

  @override
  State<ClassBookingsDialog> createState() => _ClassBookingsDialogState();
}

class _ClassBookingsDialogState extends State<ClassBookingsDialog> {
  List<ClassBooking> _bookings = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadBookings();
  }

  Future<void> _loadBookings() async {
    final list = await sl<FitnessClassService>().getClassBookings(
      widget.fitnessClass.id!,
      widget.bookingDate,
    );
    if (mounted) {
      setState(() {
        _bookings = list;
        _isLoading = false;
      });
    }
  }

  Future<void> _markAttended(int bookingId) async {
    await sl<FitnessClassService>().markAttendance(bookingId);
    await _loadBookings();
    widget.onUpdated?.call();
  }

  Future<void> _cancelBooking(ClassBooking booking) async {
    final price = widget.fitnessClass.pricePerSession;
    final currency = sl<GymProfileService>().profile.currency;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إلغاء الحجز'),
        content: Text(
          price > 0
              ? 'هيتلغي حجز ${booking.memberName} وهيترد له ${price.toStringAsFixed(2)} $currency بنفس طريقة الدفع اللي دفع بيها.'
              : 'هيتلغي حجز ${booking.memberName}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('تراجع'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تأكيد الإلغاء'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final refunded =
        await sl<FitnessClassService>().cancelBooking(booking.id!);
    await _loadBookings();
    widget.onUpdated?.call();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(refunded > 0
              ? 'اتلغى الحجز واترد ${refunded.toStringAsFixed(2)} $currency للعضو ✅'
              : 'اتلغى الحجز ✅'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _sendReminder(ClassBooking booking) async {
    final phone = (booking.memberPhone ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (phone.isEmpty) return;

    final fc = widget.fitnessClass;
    final msg = '''مرحباً كابتن ${booking.memberName} 🌹
نود تذكيرك بموعد حصة *${fc.title}* اليوم (${fc.dayOfWeek}) الساعة *${fc.startTime}* في ${fc.room} مع الكابتن ${fc.instructor}.
ننتظرك بكل نشاط! 🏋️''';

    final fullPhone = phone.startsWith('0') ? '2$phone' : phone;
    final urlStr = 'whatsapp://send?phone=$fullPhone&text=${Uri.encodeComponent(msg)}';
    await ExternalLauncher.openUrl(urlStr);
  }

  @override
  Widget build(BuildContext context) {
    final fc = widget.fitnessClass;
    final activeCount = _bookings.where((b) => !b.isCancelled).length;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: PlatformUtils.dialogWidth(context, 600),
        constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.86,
        maxWidth: 640,
      ),
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.accentColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.people_outline, color: AppTheme.accentColor, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'كشف حضور حصة: ${fc.title}',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${fc.dayOfWeek} • ${fc.startTime} - ${fc.endTime} • الكابتن: ${fc.instructor}',
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.blue.shade200),
                  ),
                  child: Text(
                    '$activeCount / ${fc.capacity} مشترك',
                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue.shade800, fontSize: 12),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Attendees List
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _bookings.isEmpty
                      ? const Center(
                          child: Text('لا توجد حجوزات مسجلة لهذه الحصة اليوم بعد', style: TextStyle(color: Colors.grey)),
                        )
                      : ListView.separated(
                          itemCount: _bookings.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final b = _bookings[index];
                            return _buildBookingTile(b);
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBookingTile(ClassBooking booking) {
    Color statusColor;
    String statusText;

    if (booking.isAttended) {
      statusColor = Colors.green;
      statusText = 'حاضر ✅';
    } else if (booking.isCancelled) {
      statusColor = Colors.red;
      statusText = 'ملغي ❌';
    } else {
      statusColor = Colors.blue;
      statusText = 'مؤكد ⏳';
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.15)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: statusColor.withValues(alpha: 0.1),
            child: Text(
              booking.memberName.isNotEmpty ? booking.memberName[0] : '?',
              style: TextStyle(fontWeight: FontWeight.bold, color: statusColor),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  booking.memberName,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    decoration: booking.isCancelled ? TextDecoration.lineThrough : null,
                  ),
                ),
                if (booking.memberPhone != null && booking.memberPhone!.isNotEmpty)
                  Text(
                    booking.memberPhone!,
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              statusText,
              style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 11),
            ),
          ),
          const SizedBox(width: 8),
          if (!booking.isCancelled && !booking.isAttended) ...[
            IconButton(
              icon: const Icon(Icons.check_circle_outline, color: Colors.green),
              tooltip: 'تسجيل الحضور',
              onPressed: () => _markAttended(booking.id!),
            ),
            IconButton(
              icon: const Icon(Icons.chat, color: Color(0xFF25D366)),
              tooltip: 'تذكير واتساب',
              onPressed: () => _sendReminder(booking),
            ),
            IconButton(
              icon: const Icon(Icons.cancel_outlined, color: Colors.red),
              tooltip: 'إلغاء الحجز',
              onPressed: () => _cancelBooking(booking),
            ),
          ],
        ],
      ),
    );
  }
}
