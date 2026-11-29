import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// قائمة صريحة بالأجهزة المسموحة للقراءة (COM / Bluetooth).
/// القائمة الفارغة تعني «السماح للكل» للتوافق مع التثبيتات القديمة.
class DeviceAllowlistService {
  static const String _comKey = 'allowed_com_ports';
  static const String _btKey = 'allowed_bluetooth_addresses';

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
}
