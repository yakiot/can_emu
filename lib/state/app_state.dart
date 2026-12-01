import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants.dart';
import '../services/ble_service.dart';

class AppState extends ChangeNotifier {
  static const _kHours = 'total_engine_hours';
  static const _kDistance = 'total_distance_km';
  static const _kVin = 'vin';
  static const _kBleMac = 'ble_mac';

  final BleService ble = BleService();

  double rpm = 0;
  double speed = 0; // km/h
  bool engineOn = false;
  bool bleConnected = false;
  bool scanning = false;
  String bleStatus = '';

  double totalEngineHours = AppConstants.defaultEngineHours;
  double totalDistanceKm = AppConstants.defaultDistanceKm;
  String vin = AppConstants.defaultVin;
  String bleMac = AppConstants.defaultBleMac;

  Timer? _accumTimer;
  DateTime _lastTick = DateTime.now();
  Timer? _retryTimer;
  bool _wantConnected = false;

  AppState() {
    _load().then((_) {
      // Auto-connect to the configured emulator on app start.
      _wantConnected = true;
      toggleBle();
    });
    ble.connected.listen((c) {
      bleConnected = c;
      notifyListeners();
      if (c) {
        _pushAll();
      } else if (_wantConnected && !scanning) {
        _scheduleRetry();
      }
    });
    _accumTimer =
        Timer.periodic(const Duration(seconds: 1), (_) => _accumulate());
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    totalEngineHours = p.getDouble(_kHours) ?? AppConstants.defaultEngineHours;
    totalDistanceKm =
        p.getDouble(_kDistance) ?? AppConstants.defaultDistanceKm;
    vin = p.getString(_kVin) ?? AppConstants.defaultVin;
    bleMac = p.getString(_kBleMac) ?? AppConstants.defaultBleMac;
    if (bleMac == '00:00:00:00:00:00') bleMac = AppConstants.defaultBleMac;
    notifyListeners();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setDouble(_kHours, totalEngineHours);
    await p.setDouble(_kDistance, totalDistanceKm);
    await p.setString(_kVin, vin);
    await p.setString(_kBleMac, bleMac);
  }

  void _accumulate() {
    final now = DateTime.now();
    final dt = now.difference(_lastTick).inMilliseconds / 1000.0;
    _lastTick = now;
    if (!engineOn) return;
    totalEngineHours += dt / 3600.0;
    totalDistanceKm += speed * dt / 3600.0;
    _save();
    notifyListeners();
  }

  /// Push current emulation values to the firmware after (re)connect.
  Future<void> _pushAll() async {
    if (vin.isNotEmpty) await ble.setVin(vin);
    if (engineOn) {
      await ble.setRpm(rpm);
      await ble.setSpeed(speed);
    } else {
      await ble.stop();
    }
  }

  Future<void> toggleBle() async {
    if (bleConnected || ble.isConnected) {
      _wantConnected = false;
      _retryTimer?.cancel();
      await ble.disconnect();
      bleConnected = false;
      bleStatus = '';
    } else {
      _wantConnected = true;
      _retryTimer?.cancel();
      scanning = true;
      bleStatus = 'Connecting…';
      notifyListeners();
      try {
        await ble.connect(
            targetMac: bleMac.isEmpty ? null : bleMac);
        bleConnected = true;
        bleStatus = 'Connected';
      } catch (e) {
        bleConnected = false;
        bleStatus = '$e';
        _scheduleRetry();
      } finally {
        scanning = false;
      }
    }
    notifyListeners();
  }

  void _scheduleRetry() {
    _retryTimer?.cancel();
    bleStatus =
        '${bleStatus.isEmpty ? 'Disconnected' : bleStatus} · retrying in ${AppConstants.reconnectDelay.inSeconds}s…';
    notifyListeners();
    _retryTimer = Timer(AppConstants.reconnectDelay, () {
      if (_wantConnected && !bleConnected && !scanning) toggleBle();
    });
  }

  Future<void> toggleEngine() async {
    engineOn = !engineOn;
    if (!engineOn) {
      rpm = 0;
      speed = 0;
      await ble.stop();
    } else {
      rpm = 800;
      speed = 0;
      await ble.setRpm(rpm);
      await ble.setSpeed(speed);
    }
    _lastTick = DateTime.now();
    notifyListeners();
  }

  void bumpRpm(double delta) {
    if (!engineOn) return;
    rpm = (rpm + delta).clamp(0, 8000);
    ble.setRpm(rpm);
    notifyListeners();
  }

  void bumpSpeed(double delta) {
    if (!engineOn) return;
    speed = (speed + delta).clamp(0, 250);
    ble.setSpeed(speed);
    notifyListeners();
  }

  void setTotals(
      {double? hours,
      double? distanceKm,
      String? newVin,
      String? newBleMac}) {
    if (hours != null) totalEngineHours = hours;
    if (distanceKm != null) totalDistanceKm = distanceKm;
    if (newVin != null) {
      vin = newVin;
      if (bleConnected) ble.setVin(vin);
    }
    if (newBleMac != null) bleMac = newBleMac;
    _save();
    notifyListeners();
  }

  @override
  void dispose() {
    _accumTimer?.cancel();
    _retryTimer?.cancel();
    ble.dispose();
    super.dispose();
  }
}
