import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_bluetooth_serial_plus/flutter_bluetooth_serial_plus.dart';
import 'package:serial_port_win32/serial_port_win32.dart';

/// جسر موحّد للأجهزة الخارجية (ماسح + ميزان):
///  - ويندوز: منفذ COM (Serial / USB-to-Serial).
///  - أندرويد: Bluetooth SPP.
///  - iOS: مفيش SPP عام — الماسح بيشتغل ككيبورد (HID) أو بالكاميرا.
///
/// منفذ واحد بس بيُفتح لكل الأجهزة، والسطر الوارد بيُصنَّف تلقائيًا:
///  - كود باركود → [codes]
///  - رقم وزن (مثلاً `ST,+00123.45` أو `75.3 kg`) → [weights]
/// فمفيش تضارب بين الماسح والميزان على نفس الـ COM/Bluetooth.
class ExternalScannerService {
  final StreamController<String> _codes = StreamController<String>.broadcast();
  Stream<String> get codes => _codes.stream;

  final StreamController<double> _weights = StreamController<double>.broadcast();
  Stream<double> get weights => _weights.stream;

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
      if (code.isEmpty) continue;

      final weight = _parseWeight(code);
      if (weight != null) {
        if (!_weights.isClosed) _weights.add(weight);
      } else if (!_codes.isClosed) {
        _codes.add(code);
      }
    }
  }

  /// صيغ الميزان الشائعة: `ST,+00123.45`، `00075.3 kg`، `73,6` إلخ.
  /// يرجع null لو السعر barcode مش وزن.
  double? _parseWeight(String code) {
    final lower = code.toLowerCase();
    final hasUnit = RegExp(
      r'(?:^|\s)(kg|g|كجم|جم)(?:\s|$)',
      caseSensitive: false,
    ).hasMatch(code);
    final hasDecimal = code.contains('.') || code.contains(',');
    final hasScalePrefix =
        lower.startsWith('st') || lower.startsWith('wt') || lower.startsWith('net');
    if (!hasUnit && !hasDecimal && !hasScalePrefix) return null;

    final match = RegExp(r'([+-]?\d+(?:[.,]\d+)?)').firstMatch(code);
    if (match == null) return null;
    final value = double.tryParse(match.group(1)!.replaceAll(',', '.'));
    if (value == null || value < 0 || value > 500) return null;
    return value;
  }

  Future<void> stop() async {
    _started = false;
    await _bluetoothSub?.cancel();
    await _bluetooth?.close();
    _serial?.close();
  }
}
