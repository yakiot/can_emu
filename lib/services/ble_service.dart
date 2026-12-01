import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

/// UART-style BLE service on the CAN_EMU_HW ESP32 firmware.
class BleService {
  static final Guid serviceUuid =
      Guid('6E400001-B5A3-F393-E0A9-E50E24DCCA9E');
  static final Guid rxCharUuid =
      Guid('6E400002-B5A3-F393-E0A9-E50E24DCCA9E'); // phone -> esp32
  static final Guid txCharUuid =
      Guid('6E400003-B5A3-F393-E0A9-E50E24DCCA9E'); // esp32 -> phone

  BluetoothDevice? _device;
  BluetoothCharacteristic? _rxChar;
  StreamSubscription<BluetoothConnectionState>? _connSub;
  bool _connecting = false;

  final _connectedController = StreamController<bool>.broadcast();
  final _notifyController = StreamController<String>.broadcast();

  Stream<bool> get connected => _connectedController.stream;
  Stream<String> get notifications => _notifyController.stream;
  bool get isConnected => _device != null;

  /// Connect directly to a known device — no scanning.
  ///
  /// On Android [targetMac] is the device MAC (remoteId). On iOS/macOS
  /// real MACs are never exposed (remoteId is an OS-assigned UUID), so
  /// the device must have been connected at least once; we look it up
  /// via `systemDevices` filtered by our service UUID.
  Future<void> connect({String? targetMac}) async {
    // Wait for the adapter to be powered on (permissions prompt can delay
    // this on first run).
    final adapterState = await FlutterBluePlus.adapterState
        .firstWhere((s) =>
            s == BluetoothAdapterState.on ||
            s == BluetoothAdapterState.off ||
            s == BluetoothAdapterState.unauthorized)
        .timeout(const Duration(seconds: 5),
            onTimeout: () => BluetoothAdapterState.unknown);
    if (adapterState != BluetoothAdapterState.on) {
      throw Exception('Bluetooth adapter not on: $adapterState');
    }

    // Android 12+ requires runtime permission grants; FBP does not
    // request them itself.
    if (Platform.isAndroid) {
      final statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.locationWhenInUse,
      ].request();
      final denied = statuses.values.any((s) =>
          s.isDenied || s.isPermanentlyDenied || s.isRestricted);
      if (denied) {
        throw Exception(
            'Bluetooth permission denied — enable Nearby devices/Location in app settings');
      }
    }

    // Try the saved remoteId directly — no scan needed.
    // Android/Linux: remoteId is a MAC (AA:BB:CC:DD:EE:FF).
    // iOS/macOS: remoteId is a 36-char OS-assigned UUID — a MAC-shaped
    // value would hang until timeout, so only attempt UUID-shaped ids.
    final isApple = Platform.isIOS || Platform.isMacOS;
    final looksLikeUuid =
        RegExp(r'^[0-9A-Fa-f-]{36}$').hasMatch(targetMac ?? '');
    if (targetMac != null && targetMac.isNotEmpty &&
        (!isApple || looksLikeUuid)) {
      final d = BluetoothDevice(remoteId: DeviceIdentifier(targetMac));
      try {
        await _attach(d);
        return;
      } catch (e) {
        if (!isApple) rethrow;
        // fall through to systemDevices on Apple platforms
      }
    }

    // Apple fallback: peripherals the OS already knows are connected.
    if (Platform.isIOS || Platform.isMacOS) {
      final known =
          await FlutterBluePlus.systemDevices([serviceUuid]);
      if (known.isNotEmpty) {
        await _attach(known.first);
        return;
      }
    }

    throw Exception('Emulator not known to this device');
  }

  /// Connect to an already-resolved device (public for completeness;
  /// prefer [connect]).
  Future<void> connectTo(BluetoothDevice device) => _attach(device);

  Future<void> _attach(BluetoothDevice device) async {
    // Already connected (or mid-connect) — don't disturb the session.
    // A concurrent auto-connect was observed killing a fresh connection
    // via the pre-connect disconnect below.
    if (_connecting || _rxChar != null) return;
    _connecting = true;

    // Force disconnect first to clear any stale connection state.
    try {
      await device.disconnect();
      await Future.delayed(const Duration(milliseconds: 500));
    } catch (_) {}

    _device = device;
    try {
      await _device!.connect(
          autoConnect: false, timeout: const Duration(seconds: 10));
      _connSub = _device!.connectionState.listen((s) {
        if (s == BluetoothConnectionState.disconnected) {
          _device = null;
          _rxChar = null;
          _connectedController.add(false);
        }
      });

      final services = await _device!.discoverServices();
      for (final s in services) {
        if (s.serviceUuid == serviceUuid) {
          for (final c in s.characteristics) {
            if (c.characteristicUuid == rxCharUuid) _rxChar = c;
            if (c.characteristicUuid == txCharUuid) {
              await c.setNotifyValue(true);
              c.onValueReceived.listen((v) {
                _notifyController.add(utf8.decode(v));
              });
            }
          }
        }
      }
      if (_rxChar == null) throw Exception('RX characteristic not found');
      _connectedController.add(true);
    } catch (e) {
      _connSub?.cancel();
      _connSub = null;
      try {
        await _device?.disconnect();
      } catch (_) {}
      _device = null;
      _rxChar = null;
      rethrow;
    } finally {
      _connecting = false;
    }
  }

  Future<void> disconnect() async {
    await _connSub?.cancel();
    _connSub = null;
    await _device?.disconnect();
    _device = null;
    _rxChar = null;
    _connectedController.add(false);
  }

  Future<void> _send(String cmd) async {
    final c = _rxChar;
    if (c == null) return;
    await c.write(utf8.encode(cmd), withoutResponse: false);
  }

  Future<void> setRpm(double rpm) => _send('RPM:${rpm.toStringAsFixed(0)}');
  Future<void> setSpeed(double kmh) => _send('SPD:${kmh.toStringAsFixed(1)}');
  Future<void> setVin(String vin) => _send('VIN:$vin');
  Future<void> stop() => _send('STOP');

  void dispose() {
    _connSub?.cancel();
    _connectedController.close();
    _notifyController.close();
  }
}
