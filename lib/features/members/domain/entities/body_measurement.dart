class BodyMeasurement {
  final int? id;
  final int memberId;
  final String date;
  final double weight;
  final double? height;
  final double? bodyFatPercentage;
  final double? muscleMass;
  final double? waterPercentage;
  final double? chest;
  final double? waist;
  final double? arms;
  final double? thighs;
  final double? bmi;
  final double? bmr;
  final String? notes;

  const BodyMeasurement({
    this.id,
    required this.memberId,
    required this.date,
    required this.weight,
    this.height,
    this.bodyFatPercentage,
    this.muscleMass,
    this.waterPercentage,
    this.chest,
    this.waist,
    this.arms,
    this.thighs,
    this.bmi,
    this.bmr,
    this.notes,
  });

  /// Calculate Body Mass Index: weight (kg) / (height in meters)^2
  static double calculateBmi(double weightKg, double heightCm) {
    if (heightCm <= 0) return 0;
    final heightM = heightCm / 100.0;
    return weightKg / (heightM * heightM);
  }

  /// Calculate Basal Metabolic Rate using Mifflin-St Jeor equation
  static double calculateBmr({
    required double weightKg,
    required double heightCm,
    int age = 25,
    bool isMale = true,
  }) {
    if (heightCm <= 0 || weightKg <= 0) return 0;
    final base = (10 * weightKg) + (6.25 * heightCm) - (5 * age);
    return isMale ? base + 5 : base - 161;
  }

  String get bmiCategory {
    final b = bmi ?? (height != null && height! > 0 ? calculateBmi(weight, height!) : 0);
    if (b <= 0) return 'غير محدد';
    if (b < 18.5) return 'نحافة (Underweight)';
    if (b < 25.0) return 'وزن مثالي متناسق (Normal)';
    if (b < 30.0) return 'وزن زائد (Overweight)';
    if (b < 35.0) return 'سمنة درجة 1 (Obese I)';
    return 'سمنة مفرطة (Obese II)';
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'memberId': memberId,
      'date': date,
      'weight': weight,
      'height': height,
      'bodyFatPercentage': bodyFatPercentage,
      'muscleMass': muscleMass,
      'waterPercentage': waterPercentage,
      'chest': chest,
      'waist': waist,
      'arms': arms,
      'thighs': thighs,
      'bmi': bmi ?? (height != null && height! > 0 ? calculateBmi(weight, height!) : null),
      'bmr': bmr ?? (height != null && height! > 0 ? calculateBmr(weightKg: weight, heightCm: height!) : null),
      'notes': notes,
    };
  }

  factory BodyMeasurement.fromMap(Map<String, dynamic> map) {
    return BodyMeasurement(
      id: map['id'] as int?,
      memberId: map['memberId'] as int,
      date: map['date'] as String,
      weight: (map['weight'] as num).toDouble(),
      height: (map['height'] as num?)?.toDouble(),
      bodyFatPercentage: (map['bodyFatPercentage'] as num?)?.toDouble(),
      muscleMass: (map['muscleMass'] as num?)?.toDouble(),
      waterPercentage: (map['waterPercentage'] as num?)?.toDouble(),
      chest: (map['chest'] as num?)?.toDouble(),
      waist: (map['waist'] as num?)?.toDouble(),
      arms: (map['arms'] as num?)?.toDouble(),
      thighs: (map['thighs'] as num?)?.toDouble(),
      bmi: (map['bmi'] as num?)?.toDouble(),
      bmr: (map['bmr'] as num?)?.toDouble(),
      notes: map['notes'] as String?,
    );
  }
}
