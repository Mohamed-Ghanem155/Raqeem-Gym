import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_bluetooth_serial_plus/flutter_bluetooth_serial_plus.dart';
import 'package:serial_port_win32/serial_port_win32.dart';

/// جسر موحّد لأي ماسح خارجي:
///  - ويندوز: منفذ COM (Serial / USB-to-Serial).
///  - أندرويد: Bluetooth SPP.
///  - iOS: مفيش SPP عام — الماسح بيشتغل ككيبورد (HID) أو بالكاميرا.
/// كل ماسح بيطلع نفس شكل الكود في [codes]، فالصفحات تتعامل معاه زي
/// ماسح الكيبورد الموجود بالظبط.
class ExternalScannerService {
  final StreamController<String> _codes = StreamController<String>.broadcast();
  Stream<String> get codes => _codes.stream;

  bool _started = false;
  SerialPort? _serial;
  BluetoothConnection? _bluetooth;
  StreamSubscription<Uint8List>? _bluetoothSub;
  final StringBuffer _buffer = StringBuffer();

  Future<void> start() async {
    if (_started) return;
    _started = true;

    if (Platform.isWindows) {
      await _startWindowsSerial();
    } else if (Platform.isAndroid) {
      await _startAndroidBluetooth();
    }
    // iOS: HID keyboard + camera فقط (مفيش SPP عام بدون MFi).
  }

  Future<void> _startWindowsSerial() async {
    try {
      final ports = SerialPort.getAvailablePorts();
      if (ports.isEmpty) {
        debugPrint('[ExternalScanner] No COM ports found.');
        return;
      }
      _serial = SerialPort(ports.first, openNow: false);
      await _serial!.open();
      debugPrint('[ExternalScanner] Listening on ${ports.first}');
      _readSerialLoop();
    } catch (e) {
      debugPrint('[ExternalScanner] Serial start failed: $e');
    }
  }

  Future<void> _readSerialLoop() async {
    while (_started && _serial != null) {
      try {
        final bytes = await _serial!.readBytes(
          128,
          timeout: const Duration(milliseconds: 150),
        );
        if (bytes.isNotEmpty) {
          _pushBytes(bytes);
        }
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
      final bonded = await bt.getBondedDevices();
      if (bonded.isEmpty) return;

      _bluetooth = await BluetoothConnection.toAddress(bonded.first.address);
      _bluetoothSub = _bluetooth!.input.listen(_pushBytes);
      debugPrint('[ExternalScanner] BT connected: ${bonded.first.name}');
    } catch (e) {
      debugPrint('[ExternalScanner] Bluetooth start failed: $e');
    }
  }

  void _pushBytes(Uint8List bytes) {
    _buffer.write(utf8.decode(bytes, allowMalformed: true));

    // الباركود بينتهي بـ CR أو LF (أو الاتنين).
    while (true) {
      final match = RegExp(r'[\r\n]').firstMatch(_buffer.toString());
      if (match == null) break;
      final raw = _buffer.toString();
      final code = raw.substring(0, match.start).trim();
      _buffer.clear();
      _buffer.write(raw.substring(match.end));
      if (code.isNotEmpty && !_codes.isClosed) _codes.add(code);
    }
  }

  Future<void> stop() async {
    _started = false;
    await _bluetoothSub?.cancel();
    await _bluetooth?.close();
    _serial?.close();
  }
}
