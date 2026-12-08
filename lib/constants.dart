/// Default values used when phone local storage has no saved value.
class AppConstants {
  AppConstants._();

  static const double idleRpm = 800.0;
  static const double rpmPerKmh = 20.0;
  static const double defaultEngineHours = 0.0;
  static const double defaultDistanceKm = 0.0;
  static const double defaultFuelLevel = 50.0;
  static const double defaultKeyVoltage = 12.6;
  static const double maxDistanceKm = 20000000.0;
  static const double maxEngineHours = 200000000.0;
  static const String defaultSerialPort = ''; // empty = probe by name
  static const String defaultDeviceName = 'ECUEMU'; // firmware devId
  static const String defaultVin = '1XPWD40X1ED215307';
  static const Duration reconnectDelay = Duration(seconds: 3);
}
