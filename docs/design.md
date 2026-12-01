# CAN Emulator App Design

## Overview

Flutter companion app for the `CAN_EMU_HW` ESP32 firmware. Two pages behind a
bottom `NavigationBar` — connects directly to the configured BLE remoteId
(MAC on Android/Linux, OS UUID on iOS/macOS) with no scanning:

- **Main** — BLE connect/disconnect indicator, START/STOP ENGINE button,
  RPM +/- (±100 rpm) and speed +/- (±5 km/h) controls, live total engine
  hours and total distance readouts.
- **Settings** — editable total engine hours, total distance (km), VIN, and
  target BLE MAC address; persisted to `SharedPreferences`.

## State & Persistence (`lib/state/app_state.dart`, `lib/constants.dart`)

- `AppState` (ChangeNotifier) holds rpm, speed, engineOn, BLE status and the
  persisted totals.
- Defaults come from `AppConstants` when local storage is unset:
  hours `0.0`, distance `0.0`, VIN `1XPWD40X1ED215307`, BLE MAC
  `D8:13:2A:34:DA:6E`. A previously stored all-zeros MAC is migrated to the
  new default; an empty MAC means "connect to any ECUEMU device".
- The app auto-starts the BLE scan/connect after loading preferences.
- While the engine is on, a 1-second ticker accumulates engine hours
  (dt/3600) and distance (speed·dt/3600) and saves them.
- Changing the VIN while connected pushes `VIN:` to the firmware.

## BLE Layer (`lib/services/ble_service.dart`)

- Package: `flutter_blue_plus` **1.35.5** — pinned to the last MIT-licensed
  major version; 2.x requires a paid license for commercial use.
- Connects **directly** to a known device — no BLE scanning.
  Android: `remoteId` = configured MAC. iOS/macOS: real MACs are never
  exposed, so the device must have been connected at least once and is
  looked up via `systemDevices` filtered by service UUID
  `6E400001-...`
  (RX write `6E400002-...`, TX notify `6E400003-...`).
- Commands sent to firmware: `RPM:<n>`, `SPD:<n>`, `VIN:<17>`, `STOP`.

## Platform Permissions

- Android: `BLUETOOTH_SCAN`/`BLUETOOTH_CONNECT` (+ legacy BLE/location perms
  ≤ API 30) in `AndroidManifest.xml`.
- iOS: `NSBluetoothAlwaysUsageDescription` in `Info.plist`.
- macOS: `com.apple.security.device.bluetooth` entitlement (sandboxed app)
  and `NSBluetoothAlwaysUsageDescription` in `macos/Runner/Info.plist`.
