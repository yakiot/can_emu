import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_libserialport/flutter_libserialport.dart';

/// USB serial link to the CAN_EMU_HW ESP32 firmware (115200 baud,
/// newline-terminated text commands).
class SerialService {
  SerialPort? _port;
  SerialPortReader? _reader;
  StreamSubscription<Uint8List>? _sub;
  String _rxBuf = '';

  final _connectedController = StreamController<bool>.broadcast();
  final _notifyController = StreamController<String>.broadcast();

  Stream<bool> get connected => _connectedController.stream;
  Stream<String> get notifications => _notifyController.stream;
  bool get isConnected => _port != null;

  static List<String> get ports => SerialPort.availablePorts;

  /// Ports that look like USB-serial adapters.
  static List<String> candidatePorts() {
    return SerialPort.availablePorts.where((p) {
      final n = p.toLowerCase();
      return n.contains('usbserial') ||
          n.contains('usbmodem') ||
          n.contains('ttyusb') ||
          n.contains('ttyacm') ||
          n.contains('wchusb');
    }).toList();
  }

  /// Open [path] briefly, send `WHO`, return the `ID=<name>` the
  /// firmware reports, or null if it doesn't answer like our emulator.
  static Future<String?> probePort(String path) async {
    final p = SerialPort(path);
    if (!p.openReadWrite()) return null;
    try {
      final cfg = SerialPortConfig();
      cfg.baudRate = 115200;
      p.config = cfg;
      cfg.dispose();

      final reader = SerialPortReader(p);
      String? reply;
      final found = Completer<String?>();
      late StreamSubscription<Uint8List> sub;
      String buf = '';
      sub = reader.stream.listen(
        (bytes) {
          buf += utf8.decode(bytes, allowMalformed: true);
          final m = RegExp(r'ID=([^\r\n]+)').firstMatch(buf);
          if (m != null && !found.isCompleted) found.complete(m.group(1));
        },
        onError: (_) {},
        onDone: () {
          if (!found.isCompleted) found.complete(null);
        },
      );

      p.write(utf8.encode('WHO\n'));
      reply = await found.future.timeout(
        const Duration(milliseconds: 800),
        onTimeout: () => null,
      );
      await sub.cancel();
      reader.close();
      return reply;
    } catch (_) {
      return null;
    } finally {
      p.close();
    }
  }

  /// Find a port whose firmware reports [deviceName]. If [deviceName]
  /// is empty, returns the first port that answers `WHO` at all.
  /// Falls back to the first candidate port if none answered.
  static Future<String?> autoDetectPort({String deviceName = ''}) async {
    final candidates = candidatePorts();
    for (final path in candidates) {
      final id = await probePort(path);
      if (id == null) continue;
      if (deviceName.isEmpty || id.toUpperCase() == deviceName.toUpperCase()) {
        return path;
      }
    }
    return deviceName.isEmpty && candidates.isNotEmpty
        ? candidates.first
        : null;
  }

  /// Open the serial port. If [deviceName] is set, the port is resolved
  /// by probing each candidate with `WHO` for a matching `ID=` name;
  /// otherwise [port] is used directly or auto-detected.
  Future<void> connect({String? port, String deviceName = ''}) async {
    String? path;
    if (port != null && port.isNotEmpty) {
      path = port;
    } else {
      path = await autoDetectPort(deviceName: deviceName);
    }
    if (path == null) {
      throw Exception(
        deviceName.isEmpty
            ? 'No USB serial port found'
            : 'Emulator $deviceName not found',
      );
    }

    final p = SerialPort(path);
    if (!p.openReadWrite()) {
      throw Exception('Cannot open $path: ${SerialPort.lastError}');
    }
    final cfg = SerialPortConfig();
    cfg.baudRate = 115200;
    cfg.bits = 8;
    cfg.stopBits = 1;
    cfg.parity = SerialPortParity.none;
    p.config = cfg;
    cfg.dispose();

    _port = p;
    _reader = SerialPortReader(p);
    _sub = _reader!.stream.listen(_onData, onError: (_) {}, onDone: _closed);
    _connectedController.add(true);
  }

  void _onData(Uint8List bytes) {
    _rxBuf += utf8.decode(bytes, allowMalformed: true);
    int idx;
    while ((idx = _rxBuf.indexOf('\n')) >= 0) {
      final line = _rxBuf.substring(0, idx).trim();
      _rxBuf = _rxBuf.substring(idx + 1);
      if (line.isNotEmpty) _notifyController.add(line);
    }
  }

  void _closed() {
    _sub?.cancel();
    _sub = null;
    _reader?.close();
    _reader = null;
    _port?.close();
    _port = null;
    _connectedController.add(false);
  }

  Future<void> disconnect() async {
    _closed();
  }

  Future<void> _send(String cmd) async {
    final p = _port;
    if (p == null) return;
    p.write(utf8.encode('$cmd\n'));
  }

  Future<void> setRpm(double rpm) => _send('RPM:${rpm.toStringAsFixed(0)}');
  Future<void> setSpeed(double kmh) => _send('SPD:${kmh.toStringAsFixed(1)}');
  Future<void> setVin(String vin) => _send('VIN:$vin');
  Future<void> setFuelLevel(double percent) =>
      _send('FUEL:${percent.toStringAsFixed(1)}');
  Future<void> setKeyVoltage(double volts) =>
      _send('KEYV:${volts.toStringAsFixed(2)}');
  Future<void> setOdometer(double km) => _send('ODO:${km.toStringAsFixed(3)}');
  Future<void> setEngineHours(double hours) =>
      _send('HOURS:${hours.toStringAsFixed(3)}');
  Future<void> stop() => _send('STOP');

  void dispose() {
    _closed();
    _connectedController.close();
    _notifyController.close();
  }
}
