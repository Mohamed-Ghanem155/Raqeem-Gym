class FitnessClass {
  final int? id;
  final String title;
  final String instructor;
  final String dayOfWeek;
  final String startTime;
  final String endTime;
  final int capacity;
  final String room;
  final String colorHex;
  final String? notes;
  final double pricePerSession;
  final bool isActive;
  final int bookedCount;

  FitnessClass({
    this.id,
    required this.title,
    required this.instructor,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    this.capacity = 20,
    this.room = 'صالة 1',
    this.colorHex = '#FF7643',
    this.notes,
    this.pricePerSession = 0.0,
    this.isActive = true,
    this.bookedCount = 0,
  });

  bool get isFull => bookedCount >= capacity;
  int get spotsLeft => (capacity - bookedCount) > 0 ? (capacity - bookedCount) : 0;
  double get occupancyRate => capacity > 0 ? (bookedCount / capacity).clamp(0.0, 1.0) : 0.0;

  /// أسماء أيام الأسبوع المستخدمة في التطبيق (تبدأ بالسبت like the seed data).
  static const List<String> weekDays = [
    'السبت',
    'الأحد',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
  ];

  /// مرادفات مقبولة لأسماء الأيام (توحيد كتابة الاثنين).
  static const Map<String, String> _dayAliases = {
    'الاثنين': 'الاثنين',
    'الإثنين': 'الاثنين',
    'إثنين': 'الاثنين',
    'السبت': 'السبت',
    'الأحد': 'الأحد',
    'الثلاثاء': 'الثلاثاء',
    'الأربعاء': 'الأربعاء',
    'الخميس': 'الخميس',
    'الجمعة': 'الجمعة',
  };

  /// يحوّل رقم اليوم (1=السبت) إلى اسمه العربي، أو يحافظ على النص إن كان نصًا.
  static String resolveDayOfWeek(dynamic raw) {
    if (raw == null) return weekDays.first;
    if (raw is int) {
      final idx = raw - 1;
      return (idx >= 0 && idx < weekDays.length) ? weekDays[idx] : weekDays.first;
    }
    final text = raw.toString().trim();
    if (text.isEmpty) return weekDays.first;
    final asInt = int.tryParse(text);
    if (asInt != null) return resolveDayOfWeek(asInt);
    return _dayAliases[text] ?? text;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'instructor': instructor,
      'dayOfWeek': dayOfWeek,
      'startTime': startTime,
      'endTime': endTime,
      'capacity': capacity,
      'room': room,
      'colorHex': colorHex,
      'notes': notes,
      'pricePerSession': pricePerSession,
      'isActive': isActive ? 1 : 0,
    };
  }

  factory FitnessClass.fromMap(Map<String, dynamic> map, {int bookedCount = 0}) {
    return FitnessClass(
      id: map['id'] as int?,
      title: map['title'] as String? ?? '',
      instructor: (map['instructor'] as String?) ?? (map['trainerName'] as String?) ?? '',
      dayOfWeek: resolveDayOfWeek(map['dayOfWeek']),
      startTime: map['startTime'] as String? ?? '10:00',
      endTime: map['endTime'] as String? ?? '11:00',
      capacity: (map['capacity'] as num?)?.toInt() ?? (map['maxCapacity'] as num?)?.toInt() ?? 20,
      room: map['room'] as String? ?? 'صالة 1',
      colorHex: map['colorHex'] as String? ?? '#FF7643',
      notes: map['notes'] as String?,
      pricePerSession: (map['pricePerSession'] as num?)?.toDouble() ?? 0.0,
      isActive: ((map['isActive'] as num?)?.toInt() ?? 1) == 1,
      bookedCount: bookedCount,
    );
  }
}
