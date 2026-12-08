import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants.dart';
import '../services/serial_service.dart';

class AppState extends ChangeNotifier {
  static const _kHours = 'total_engine_hours';
  static const _kDistance = 'total_distance_km';
  static const _kFuel = 'fuel_level';
  static const _kKeyVoltage = 'key_voltage';
  static const _kVin = 'vin';
  static const _kPort = 'serial_port';
  static const _kDevName = 'device_name';
  static const _kProtocol = 'protocol';

  final SerialService serial = SerialService();

  double rpm = 0;
  double speed = 0; // km/h
  bool engineOn = false;
  bool connected = false;
  bool connecting = false;
  String status = '';

  double totalEngineHours = AppConstants.defaultEngineHours;
  double totalDistanceKm = AppConstants.defaultDistanceKm;
  double fuelLevel = AppConstants.defaultFuelLevel;
  double keyVoltage = AppConstants.defaultKeyVoltage;
  String vin = AppConstants.defaultVin;
  String serialPort = AppConstants.defaultSerialPort;
  String deviceName = AppConstants.defaultDeviceName;
  bool isObdII = false;
  String get protocolLabel => isObdII ? 'OBD-II' : 'J1939';

  Future<void> setProtocol(bool obdII) async {
    await _loaded;
    isObdII = obdII;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kProtocol, obdII ? 'obdii' : 'j1939');
  }

  Timer? _accumTimer;
  DateTime _lastTick = DateTime.now();
  Timer? _retryTimer;
  StreamSubscription<bool>? _connSub;
  bool _wantConnected = false;

  late final Future<void> _loaded;

  AppState() {
    _loaded = _load();
    _connSub = serial.connected.listen((c) {
      connected = c;
      notifyListeners();
      if (c) {
        _pushAll();
      } else if (_wantConnected && !connecting) {
        _scheduleRetry();
      }
    });
    _accumTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _accumulate(),
    );
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    isObdII = p.getString(_kProtocol) == 'obdii';
    totalEngineHours = _storedNumber(
      p,
      _kHours,
      AppConstants.defaultEngineHours,
      AppConstants.maxEngineHours,
    );
    totalDistanceKm = _storedNumber(
      p,
      _kDistance,
      AppConstants.defaultDistanceKm,
      AppConstants.maxDistanceKm,
    );
    fuelLevel = _storedNumber(p, _kFuel, AppConstants.defaultFuelLevel, 100);
    keyVoltage = AppConstants.defaultKeyVoltage;
    await p.setDouble(_kKeyVoltage, keyVoltage);
    final savedVin = (p.getString(_kVin) ?? AppConstants.defaultVin)
        .trim()
        .toUpperCase();
    vin = RegExp(r'^[A-HJ-NPR-Z0-9]{17}$').hasMatch(savedVin)
        ? savedVin
        : AppConstants.defaultVin;
    serialPort = p.getString(_kPort) ?? AppConstants.defaultSerialPort;
    deviceName = p.getString(_kDevName) ?? AppConstants.defaultDeviceName;
    notifyListeners();
  }

  double _storedNumber(
    SharedPreferences prefs,
    String key,
    double fallback,
    double maximum,
  ) {
    final value = prefs.getDouble(key);
    return value != null && value.isFinite && value >= 0 && value <= maximum
        ? value
        : fallback;
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setDouble(_kHours, totalEngineHours);
    await p.setDouble(_kDistance, totalDistanceKm);
    await p.setDouble(_kFuel, fuelLevel);
    await p.setDouble(_kKeyVoltage, keyVoltage);
    await p.setString(_kVin, vin);
    await p.setString(_kPort, serialPort);
    await p.setString(_kDevName, deviceName);
  }

  void _accumulate() {
    final now = DateTime.now();
    final dt = now.difference(_lastTick).inMilliseconds / 1000.0;
    _lastTick = now;
    if (!engineOn) return;
    totalEngineHours = (totalEngineHours + dt / 3600.0)
        .clamp(0.0, AppConstants.maxEngineHours)
        .toDouble();
    totalDistanceKm = (totalDistanceKm + speed * dt / 3600.0)
        .clamp(0.0, AppConstants.maxDistanceKm)
        .toDouble();
    _pushTotals();
    _save();
    notifyListeners();
  }

  /// Push current emulation values to the firmware after (re)connect.
  Future<void> _pushAll() async {
    await _loaded;
    if (!serial.isConnected) return;
    if (vin.isNotEmpty) await serial.setVin(vin);
    await serial.setFuelLevel(fuelLevel);
    await serial.setKeyVoltage(keyVoltage);
    await _pushTotals();
    if (engineOn) {
      await serial.setRpm(rpm);
      await serial.setSpeed(speed);
    } else {
      await serial.stop();
    }
  }

  Future<void> _pushTotals() async {
    if (!serial.isConnected) return;
    await serial.setOdometer(totalDistanceKm);
    await serial.setEngineHours(totalEngineHours);
  }

  Future<void> toggleConnect() async {
    if (connected || serial.isConnected) {
      _wantConnected = false;
      _retryTimer?.cancel();
      await serial.disconnect();
      connected = false;
      status = '';
    } else {
      _wantConnected = true;
      _retryTimer?.cancel();
      connecting = true;
      status = 'Connecting…';
      notifyListeners();
      try {
        await serial.connect(port: serialPort, deviceName: deviceName);
        connected = true;
        status = 'Connected';
      } catch (e) {
        connected = false;
        status = '$e';
        _scheduleRetry();
      } finally {
        connecting = false;
      }
    }
    notifyListeners();
  }

  void setStatus(String s) {
    status = s;
    notifyListeners();
  }

  void _scheduleRetry() {
    _retryTimer?.cancel();
    status =
        '${status.isEmpty ? 'Disconnected' : status} · retrying in ${AppConstants.reconnectDelay.inSeconds}s…';
    notifyListeners();
    _retryTimer = Timer(AppConstants.reconnectDelay, () {
      if (_wantConnected && !connected && !connecting) toggleConnect();
    });
  }

  Future<void> toggleEngine() async {
    if (engineOn && speed > 0) return;
    engineOn = !engineOn;
    if (!engineOn) {
      rpm = 0;
      speed = 0;
      keyVoltage = AppConstants.defaultKeyVoltage;
      await serial.stop();
      await serial.setKeyVoltage(keyVoltage);
    } else {
      rpm = AppConstants.idleRpm;
      speed = 0;
      keyVoltage = 14.0;
      await serial.setKeyVoltage(keyVoltage);
      await serial.setRpm(rpm);
      await serial.setSpeed(speed);
    }
    await _save();
    _lastTick = DateTime.now();
    notifyListeners();
  }

  void bumpRpm(double delta) {
    if (!engineOn) return;
    rpm = (rpm + delta).clamp(0, 8000);
    serial.setRpm(rpm);
    notifyListeners();
  }

  void bumpSpeed(double delta) {
    if (!engineOn) return;
    final nextSpeed = (speed + delta).clamp(0.0, 250.0).toDouble();
    final speedChange = nextSpeed - speed;
    if (speedChange == 0) return;
    rpm = (rpm + speedChange * AppConstants.rpmPerKmh)
        .clamp(AppConstants.idleRpm, 8000.0)
        .toDouble();
    speed = nextSpeed;
    serial.setSpeed(speed);
    serial.setRpm(rpm);
    notifyListeners();
  }

  void setTotals({
    double? hours,
    double? distanceKm,
    double? fuelPercent,
    double? keyVolts,
    String? newVin,
    String? newSerialPort,
    String? newDeviceName,
  }) {
    if (hours != null && hours.isFinite) {
      totalEngineHours = hours
          .clamp(0.0, AppConstants.maxEngineHours)
          .toDouble();
    }
    if (distanceKm != null && distanceKm.isFinite) {
      totalDistanceKm = distanceKm
          .clamp(0.0, AppConstants.maxDistanceKm)
          .toDouble();
    }
    if (fuelPercent != null && fuelPercent.isFinite) {
      fuelLevel = fuelPercent.clamp(0.0, 100.0).toDouble();
    }
    if (keyVolts != null && keyVolts.isFinite) {
      keyVoltage = keyVolts.clamp(0.0, 60.0).toDouble();
    }
    if (newVin != null) {
      final normalized = newVin.trim().toUpperCase();
      if (RegExp(r'^[A-HJ-NPR-Z0-9]{17}$').hasMatch(normalized))
        vin = normalized;
    }
    if (connected) _pushAll();
    if (newSerialPort != null) serialPort = newSerialPort;
    if (newDeviceName != null) deviceName = newDeviceName;
    _save();
    notifyListeners();
  }

  @override
  void dispose() {
    _accumTimer?.cancel();
    _retryTimer?.cancel();
    _connSub?.cancel();
    serial.dispose();
    super.dispose();
  }
}
