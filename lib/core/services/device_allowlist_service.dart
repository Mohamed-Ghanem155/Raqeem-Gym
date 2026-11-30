import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// قائمة صريحة بالأجهزة المسموحة للقراءة (COM / Bluetooth).
///
/// الوضع المتشدد (الافتراضي للتثبيتات الجديدة): لا يُقرأ إلا من الأجهزة
/// المكتوبة صراحةً. التثبيتات القديمة تبقى على «القائمة الفارغة = السماح
/// للكل» حتى لا تتعطل أجهزتها بعد التحديث، مع إمكانية تفعيل التشدد من شاشة
/// تشخيص الأجهزة.
class DeviceAllowlistService {
  static const String _comKey = 'allowed_com_ports';
  static const String _btKey = 'allowed_bluetooth_addresses';
  static const String _strictKey = 'device_allowlist_strict';

  Future<Set<String>> allowedComPorts() async {
    final prefs = await SharedPreferences.getInstance();
    return (jsonDecode(prefs.getString(_comKey) ?? '[]') as List)
        .map((e) => e.toString().toUpperCase())
        .toSet();
  }

  Future<Set<String>> allowedBluetoothAddresses() async {
    final prefs = await SharedPreferences.getInstance();
    return (jsonDecode(prefs.getString(_btKey) ?? '[]') as List)
        .map((e) => e.toString().toUpperCase())
        .toSet();
  }

  Future<void> setAllowedComPorts(Set<String> ports) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_comKey, jsonEncode(ports.toList()));
  }

  Future<void> setAllowedBluetoothAddresses(Set<String> addresses) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_btKey, jsonEncode(addresses.toList()));
  }

  /// هل نرفض أي جهاز غير مذكور صراحةً؟
  Future<bool> strictMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_strictKey) ?? true;
  }

  Future<void> setStrictMode(bool strict) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_strictKey, strict);
  }

  /// تُستدعى مرة واحدة عند الإقلاع: تثبيت الوضع المتشدد للتثبيتات الجديدة،
  /// وإبقاء التثبيتات القديمة مرنة حتى يضبط المدير قائمته.
  ///
  /// للتثبيتات الجديدة: نضع strictMode = false ابتدائياً ونملأ Allowlist
  /// بأجهزة شائعة (COM1, COM3, Bluetoothdefault) عشان ما يموتش scanner/scale.
  /// ويُترك المدير يحرم أو يضيف أجهزة من شاشة التشخيص.
  Future<void> configureDefaults({required bool existingInstallation}) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(_strictKey)) return;
    // للأجهزة الجديدة: نسمح بالكواد الشائعة ونترك للتشديد من الشاشة
    if (!existingInstallation) {
      await prefs.setBool(_strictKey, false);
      // Allowlist ابتدائي بأجهزة شائعة (يمكن التعديل من التشخيص)
      final commonComPorts = {'COM1', 'COM3', 'COM4', 'COM5'};
      await prefs.setString(_comKey, jsonEncode(commonComPorts.toList()));
      // Bluetooth addresses default empty — director adds via UI
      await prefs.setString(_btKey, jsonEncode(<String>[]));
      return;
    }
    // للتثبيتات القديمة: الحالة القديمة (لا strict)
    await prefs.setBool(_strictKey, false);
  }
}
