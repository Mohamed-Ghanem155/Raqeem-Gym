import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../utils/input_validators.dart';

class GymProfile {
  final String gymName;
  final String phone;
  final String address;
  final String slogan;
  final String currency;

  const GymProfile({
    required this.gymName,
    required this.phone,
    required this.address,
    required this.slogan,
    required this.currency,
  });

  GymProfile copyWith({
    String? gymName,
    String? phone,
    String? address,
    String? slogan,
    String? currency,
  }) {
    return GymProfile(
      gymName: gymName ?? this.gymName,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      slogan: slogan ?? this.slogan,
      currency: currency ?? this.currency,
    );
  }

  factory GymProfile.fromMap(Map<String, dynamic> map) {
    return GymProfile(
      gymName: map['gymName'] as String? ?? 'Raqeem Gym',
      phone: map['phone'] as String? ?? '01000000000',
      address: map['address'] as String? ?? 'الفرع الرئيسي',
      slogan: map['slogan'] as String? ?? 'صحتك ولياقتك أولويتنا 💪',
      currency: map['currency'] as String? ?? 'ج.م',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'gymName': gymName,
      'phone': phone,
      'address': address,
      'slogan': slogan,
      'currency': currency,
    };
  }
}

class GymProfileService {
  final Database database;
  late final ValueNotifier<GymProfile> profileNotifier;

  GymProfileService({required this.database}) {
    profileNotifier = ValueNotifier<GymProfile>(
      const GymProfile(
        gymName: 'Raqeem Gym',
        phone: '01000000000',
        address: 'الفرع الرئيسي',
        slogan: 'صحتك ولياقتك أولويتنا 💪',
        currency: 'ج.م',
      ),
    );
    loadProfile();
  }

  GymProfile get current => profileNotifier.value;
  GymProfile get profile => profileNotifier.value;

  Future<GymProfile> loadProfile() async {
    try {
      final rows = await database.query('gym_profile', where: 'id = 1');
      if (rows.isNotEmpty) {
        final profile = GymProfile.fromMap(rows.first);
        profileNotifier.value = profile;
        return profile;
      }
    } catch (e) {
      debugPrint('[GymProfileService] Error loading profile: $e');
    }
    return current;
  }

  Future<void> updateProfile(GymProfile newProfile) async {
    if (newProfile.gymName.trim().isEmpty) {
      throw ArgumentError('اسم الجيم مطلوب');
    }
    final phoneErr = InputValidators.phoneError(newProfile.phone);
    if (phoneErr != null) throw ArgumentError(phoneErr);
    try {
      await database.update('gym_profile', newProfile.toMap(), where: 'id = 1');
      profileNotifier.value = newProfile;
      debugPrint('[GymProfileService] Profile updated: ${newProfile.gymName}');
    } catch (e) {
      debugPrint('[GymProfileService] Error updating profile: $e');
      rethrow;
    }
  }
}
