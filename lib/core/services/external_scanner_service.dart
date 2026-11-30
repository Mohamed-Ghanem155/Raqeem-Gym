import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_bluetooth_serial_plus/flutter_bluetooth_serial_plus.dart';
import 'package:serial_port_win32/serial_port_win32.dart';
import 'device_allowlist_service.dart';

/// كل جهاز (COM أو Bluetooth) ليه buffer مستقل عشان ما يضربوش بعض.
class _DeviceLink {
  _DeviceLink({required this.name, required this.id, this.serial, this.bt});

  final String name;
  final String id;
  final SerialPort? serial;
  final BluetoothConnection? bt;
  StreamSubscription<Uint8List>? btSub;
  final StringBuffer buffer = StringBuffer();
  bool closed = false;
}

/// جسر موحّد للأجهزة الخارجية (ماسح + ميزان):
///  - ويندوز: منافذ COM المسموح بها (أو كلها لو القائمة فارغة).
///  - أندرويد: أجهزة Bluetooth المقترنة المسموح بها (أو كلها لو القائمة فارغة).
///  - iOS: HID keyboard + كاميرا (مفيش SPP عام بدون MFi).
///
/// كل سطر وارد بيُصنَّف تلقائيًا:
///  - كود باركود → [codes]
///  - رقم وزن (`ST,+00123.45` / `75.3 kg`) → [weights]
/// فالماسح والميزان يقدروا يتوصلوا في نفس الوقت على منافذ مختلفة.
class ExternalScannerService {
  final StreamController<String> _codes = StreamController<String>.broadcast();
  Stream<String> get codes => _codes.stream;

  final StreamController<double> _weights = StreamController<double>.broadcast();
  Stream<double> get weights => _weights.stream;

  final List<_DeviceLink> _links = <_DeviceLink>[];
  List<String> get connectedDevices =>
      _links.map((l) => l.name).toList(growable: false);
  List<String> get deviceIds => _links.map((l) => l.id).toList(growable: false);

  bool _started = false;
  double? _lastWeight;
  int _lastWeightMs = 0;
  final DeviceAllowlistService _allowlist;

  ExternalScannerService({DeviceAllowlistService? allowlist})
      : _allowlist = allowlist ?? DeviceAllowlistService();

  Future<void> start() async {
    if (_started) return;
    _started = true;

    if (Platform.isWindows) {
      await _startWindowsSerial();
    } else if (Platform.isAndroid) {
      await _startAndroidBluetooth();
    }
  }

  Future<void> _startWindowsSerial() async {
    try {
      final allowed = await _allowlist.allowedComPorts();
      final strict = await _allowlist.strictMode();
      final ports = SerialPort.getAvailablePorts()
          .toSet()
          .where((p) => strict
              ? allowed.contains(p.toUpperCase())
              : (allowed.isEmpty || allowed.contains(p.toUpperCase())))
          .toList();
      if (ports.isEmpty) {
        debugPrint('[ExternalScanner] No COM ports found.');
        return;
      }
      for (final portName in ports) {
        try {
          final port = SerialPort(portName, openNow: false);
          await port.open();
          final link = _DeviceLink(name: portName, id: portName, serial: port);
          _links.add(link);
          _readSerialLoop(link); // لا ننتظره — كل منفذ له حلقة مستقلة
          debugPrint('[ExternalScanner] COM open: $portName');
        } catch (e) {
          debugPrint('[ExternalScanner] COM $portName skipped: $e');
        }
      }
    } catch (e) {
      debugPrint('[ExternalScanner] Serial enumeration failed: $e');
    }
  }

  Future<void> _readSerialLoop(_DeviceLink link) async {
    while (_started && !link.closed && link.serial != null) {
      try {
        final bytes = await link.serial!.readBytes(
          128,
          timeout: const Duration(milliseconds: 150),
        );
        if (bytes.isNotEmpty) _pushBytes(link, bytes);
      } catch (_) {
        await Future.delayed(const Duration(milliseconds: 250));
      }
      await Future.delayed(const Duration(milliseconds: 10));
    }
  }

  Future<void> _startAndroidBluetooth() async {
    try {
      final bt = FlutterBluetoothSerial.instance;
      if (!(await bt.isEnabled ?? false)) return;
      final allowed = await _allowlist.allowedBluetoothAddresses();
      final strict = await _allowlist.strictMode();
      final bonded = (await bt.getBondedDevices())
          .where((d) => strict
              ? allowed.contains(d.address.toUpperCase())
              : (allowed.isEmpty ||
                  allowed.contains(d.address.toUpperCase())))
          .toList();
      if (bonded.isEmpty) return;

      for (final device in bonded) {
        try {
          final connection = await BluetoothConnection.toAddress(device.address);
          final link = _DeviceLink(
            name: device.name ?? device.address,
            id: device.address,
            bt: connection,
          );
          link.btSub = connection.input.listen((data) => _pushBytes(link, data));
          _links.add(link);
          debugPrint('[ExternalScanner] BT connected: ${link.name}');
        } catch (e) {
          debugPrint('[ExternalScanner] BT ${device.name} skipped: $e');
        }
      }
    } catch (e) {
      debugPrint('[ExternalScanner] Bluetooth enumeration failed: $e');
    }
  }

  void _pushBytes(_DeviceLink link, Uint8List bytes) {
    link.buffer.write(utf8.decode(bytes, allowMalformed: true));

    // الباركود/الوزن بينتهي بـ CR أو LF (أو الاتنين).
    while (true) {
      final match = RegExp(r'[\r\n]').firstMatch(link.buffer.toString());
      if (match == null) break;
      final raw = link.buffer.toString();
      final line = raw.substring(0, match.start).trim();
      link.buffer.clear();
      link.buffer.write(raw.substring(match.end));
      if (line.isEmpty) continue;

      final weight = _parseWeight(line);
      if (weight != null) {
        // الميزان بيكرّر نفس القراءة كتير — نمنع فيضان الأحداث.
        final now = DateTime.now().millisecondsSinceEpoch;
        if (_lastWeight == weight && now - _lastWeightMs < 400) continue;
        _lastWeight = weight;
        _lastWeightMs = now;
        if (!_weights.isClosed) _weights.add(weight);
      } else if (!_codes.isClosed) {
        _codes.add(line);
      }
    }
  }

  /// صيغ الميزان الشائعة: `ST,+00123.45`، `00075.3 kg`، `73,6` إلخ.
  /// يرجع null لو السطر باركود مش وزن.
  double? _parseWeight(String line) {
    final lower = line.toLowerCase();
    final hasUnit = RegExp(
      r'(?:^|\s)(kg|g|كجم|جم)(?:\s|$)',
      caseSensitive: false,
    ).hasMatch(line);
    final hasDecimal = line.contains('.') || line.contains(',');
    final hasScalePrefix = lower.startsWith('st') ||
        lower.startsWith('wt') ||
        lower.startsWith('net');
    if (!hasUnit && !hasDecimal && !hasScalePrefix) return null;

    final match = RegExp(r'([+-]?\d+(?:[.,]\d+)?)').firstMatch(line);
    if (match == null) return null;
    final value = double.tryParse(match.group(1)!.replaceAll(',', '.'));
    if (value == null || value < 0 || value > 500) return null;
    return value;
  }

  Future<void> stop() async {
    _started = false;
    for (final link in _links) {
      link.closed = true;
      await link.btSub?.cancel();
      try {
        await link.bt?.close();
      } catch (_) {}
      try {
        link.serial?.close();
      } catch (_) {}
    }
    _links.clear();
  }
}
