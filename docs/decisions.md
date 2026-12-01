# Decision Records

## [2026-11-30] Request BLE runtime permissions on Android

- Added `permission_handler:11.4.0` (14.x's Kotlin-DSL gradle script is
  incompatible with this project's build). `BleService.connect` now requests
  `bluetoothScan`, `bluetoothConnect`, and `locationWhenInUse` at runtime
  on Android (12+) before connecting. FBP does not request permissions
  itself and the app previously only declared them in the manifest, which
  caused connects to fail on Android.
- Throws a clear error pointing the user to app settings when denied.
- Affected files: `lib/services/ble_service.dart`, `pubspec.yaml`

## [2026-11-30] Auto-reconnect retry loop (adopted from Peko_demo CanBleClient)

- `AppState` now retries the BLE connect every
  `AppConstants.reconnectDelay` (3 s) after a connect failure or an
  unexpected drop, matching Peko_demo's `fail() → postDelayed(retry)`
  pattern.
- A `_wantConnected` flag distinguishes manual disconnect (no retry) from
  dropouts (retry until connected); the retry timer is cancelled on
  manual disconnect and on success.
- Status text shows `<error> · retrying in 3s…`.
- Affected files: `lib/state/app_state.dart`, `lib/constants.dart`

## [2026-11-30] Remove scan page; direct connect everywhere

- Removed `lib/pages/scan_page.dart` and the Devices tab; the bottom nav
  is back to Main + Settings.
- `BleService` no longer exposes scan APIs. `connect()` always goes
  direct: saved remoteId (MAC on Android/Linux, OS UUID on iOS/macOS)
  first, `systemDevices` fallback on Apple platforms.
- Removed `AppState.connectFromScan`; stored `bleMac` remains the single
  source of the target device.
- Affected files: `lib/main.dart`, `lib/services/ble_service.dart`,
  `lib/state/app_state.dart`

## [2026-11-30] Fix concurrent connect killing live session

- Log showed connect + service discovery succeed, then an immediate
  `disconnect`. Cause: the startup auto-connect was still in flight when
  the user connected via the scan page; its `systemDevices` fallback
  then found the now-connected device and re-ran `_attach`, whose
  pre-connect `disconnect()` tore down the fresh session.
- Added a `_connecting` mutex / `_rxChar != null` early-return in
  `_attach` so a concurrent attach never disturbs an established
  connection.
- Also adopted `can_emulator`'s `fbp_bt_service.dart` patterns:
  disconnect + 500 ms before connect, `autoConnect: false`,
  write-with-response, `withKeywords`/`androidUsesFineLocation` on scan.
- Affected file: `lib/services/ble_service.dart`

## [2026-11-30] Add Devices scan page; keep direct connect for known devices

- New `ScanPage` tab (`lib/pages/scan_page.dart`) lists live scan results
  filtered by the emulator service UUID; tapping a device calls
  `AppState.connectFromScan`, which connects via
  `BleService.connectTo` and persists `device.remoteId` as `bleMac` for
  future scan-free connects.
- On iOS/macOS this page is the one-time discovery step required before
  direct connect can work (remoteId = OS UUID); on Android it also
  allows switching the target MAC.
- `main.dart` now uses an `IndexedStack` (three tabs: Main, Devices,
  Settings) so tab state survives switching.
- `BleService.startScan`/`stopScan` added; scan calls are wrapped against
  `UnsupportedError` for BLE-less platforms (unit tests, desktop shells).
- Affected files: `lib/pages/scan_page.dart`, `lib/main.dart`,
  `lib/services/ble_service.dart`, `lib/state/app_state.dart`

## [2026-11-30] Replace BLE scanning with direct connect

- `BleService.connect` no longer scans. Android connects directly via
  `BluetoothDevice(remoteId: <MAC>)`. iOS/macOS cannot connect by MAC
  (remoteId is an OS UUID), so they use `systemDevices` filtered by the
  service UUID — which only returns peripherals previously connected on
  that machine.
- Caveat: on macOS/iOS the very first connection to a brand-new device
  still requires the OS to have seen it once (e.g. via another app or
  pairing); after that the UUID lookup works with no scan.
- Affected file: `lib/services/ble_service.dart`

## [2026-11-30] Harden BLE auto-connect: adapter wait, service-UUID match, error surface

- `BleService.connect` now waits up to 5 s for the Bluetooth adapter to
  power on before scanning (first-run permission prompts delay it).
- Device matching also accepts the advertised service UUID
  `6E400001-...`, since the `ECUEMU` name may live in the scan-response
  packet and not appear in macOS scan results.
- `AppState.bleStatus` records the last connection error and the main
  page shows it as a subtitle, so failures are no longer silent.
- Affected files: `lib/services/ble_service.dart`,
  `lib/state/app_state.dart`, `lib/pages/main_page.dart`

## [2026-11-30] Fix BLE auto-connect on macOS

- Added `com.apple.security.device.bluetooth` to both macOS entitlements
  files (sandbox blocks all BLE access without it) and
  `NSBluetoothAlwaysUsageDescription` to `macos/Runner/Info.plist`.
- iOS/macOS never expose real BLE MAC addresses — `remoteId` is an
  OS-assigned UUID — so `BleService` only applies the configured MAC
  filter on Android; on Apple platforms it matches by the `ECUEMU-*`
  advertised name.
- Affected files: `lib/services/ble_service.dart`,
  `macos/Runner/*.entitlements`, `macos/Runner/Info.plist`

## [2026-11-30] Auto-connect BLE on app start; default MAC D8:13:2A:34:DA:6E

- `AppState` triggers `toggleBle()` once preferences load, so the app scans
  and connects to the emulator automatically at launch.
- `AppConstants.defaultBleMac` changed to `D8:13:2A:34:DA:6E`; stored
  all-zeros MACs are migrated to the new default. Empty MAC still means
  "match any ECUEMU device".
- Affected files: `lib/constants.dart`, `lib/state/app_state.dart`

## [2026-11-30] Initial app: Main + Settings pages with BLE control

- `main.dart` hosts a `NavigationBar` with two tabs: `MainPage` (BLE
  indicator, engine start/stop, RPM/speed +/-, totals) and `SettingsPage`
  (total engine hours, total distance km, VIN, target BLE MAC).
- `AppState` persists totals, VIN and BLE MAC via `shared_preferences`;
  `AppConstants` provides defaults when unset (hours 0, distance 0,
  VIN `1XPWD40X1ED215307`, BLE MAC `00:00:00:00:00:00` = match any
  `ECUEMU-*` device).
- Pinned `flutter_blue_plus` to `1.35.5` (last MIT-licensed release);
  2.x requires a paid commercial license.
- Added Android BLE permissions and iOS
  `NSBluetoothAlwaysUsageDescription`.
- Affected files: `lib/main.dart`, `lib/pages/*`, `lib/state/app_state.dart`,
  `lib/services/ble_service.dart`, `lib/constants.dart`, `pubspec.yaml`,
  `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`,
  `test/widget_test.dart`
