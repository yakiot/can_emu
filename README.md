# CAN ECU Emulator App

An open-source CAN ECU emulator application supporting **SAE J1939 (heavy vehicles)** and **ISO 15765-4 CAN-based OBD-II (passenger vehicles)** through the companion **CAN_EMU_HW** firmware.

This Flutter/Dart desktop app controls an ESP32 CAN emulator over **USB serial**. The ESP32 firmware handles CAN communication; the app does not connect directly to a vehicle bus or transmit over BLE.

```text
can_emu app → USB serial → CAN_EMU_HW ESP32 → CAN bus → CAN reader / tester
```

The implemented protocols are subsets intended for isolated bench testing, not complete emulations of every vehicle ECU.

## Commands to build the Dart app

This is a Flutter application, so use `flutter build` rather than `dart compile`.

### Requirements

- Flutter with a Dart SDK compatible with `pubspec.yaml` (currently Dart `^3.11.0`).
- The Flutter desktop build tools for your operating system.
- macOS: Xcode command-line/build tools and CocoaPods.
- Linux/Windows: the corresponding desktop toolchain and serial backend prerequisites.

Run the following from the `can_emu` project directory:

```sh
flutter pub get
```

| Platform | Run for development | Build release app |
| --- | --- | --- |
| macOS | `flutter run -d macos` | `flutter build macos --release` |
| Linux | `flutter run -d linux` | `flutter build linux --release` |
| Windows | `flutter run -d windows` | `flutter build windows --release` |

Build for each platform on its supported host operating system. These instructions do not imply hardware verification on every platform.

The current USB backend is `flutter_libserialport`, targeting desktop macOS/Linux/Windows. Android and iOS USB support is not implemented in this app, and the web target cannot use this native serial transport.

## Required hardware

- An ESP32 development board running the companion CAN_EMU_HW firmware.
- An external CAN transceiver; the firmware currently uses an SN65HVD230 configuration.
- A USB **data** cable between the host computer and ESP32.
- A second CAN node, such as a Peko reader or CAN diagnostic tester.
- CANH/CANL wiring, a shared reference ground, and appropriate bus termination.

See **[CAN_EMU_HW hardware specifications and wiring](../CAN_EMU_HW/Readme.md)** for pin assignments, power requirements, termination, firmware builds, and protocol selection. This relative link assumes the two projects are checked out as sibling directories.

Flash CAN_EMU_HW with the mode matching your receiving device:

| Firmware environment | Protocol |
| --- | --- |
| `heavy_duty_j1939` | J1939, 250 kbit/s, extended 29-bit CAN IDs |
| `passenger_obd2` | ISO 15765-4 OBD-II subset, 500 kbit/s, standard 11-bit CAN IDs |

Settings has a **Protocol** toggle: off selects **J1939** (default), on selects **OBD-II**. The choice is saved locally immediately and displayed on Main. It is an app preference only, not a detected device mode: selecting the ESP32 protocol remains a firmware build choice, and the toggle does not switch CAN mode at runtime. Flash the matching firmware separately. Use an isolated bench network, not a live vehicle network.

## Using the app

1. Power the emulator and connect it to the computer using USB.
2. In **Settings**, use device name `ECUEMU`, or specify a serial-port override.
3. Set the VIN and starting engine hours/distance, then save.
4. On **Main**, connect and use the engine, RPM, speed, fuel, and voltage controls.

Close any serial monitor using the same port before connecting. The serial link runs at **115200 baud, 8N1**. Settings and accumulated totals are saved locally; current values are sent on connection and settings save.

### Main dashboard

- **Start Engine:** sets RPM to 800, speed to zero, and key voltage to 14.0 V.
- **Stop Engine:** available only at zero speed; sets RPM/speed to zero and restores key voltage to 12.6 V.
- **RPM:** adjustable in 100 RPM steps.
- **Speed:** adjustable in 5 km/h steps; each actual 5 km/h change also adjusts RPM by 100, bounded to 800–8000 during speed adjustments. This is a simple simulation, not a gearbox model.
- **Fuel level:** adjustable in 1 percentage-point steps, clamped to 0–100%.
- **Keyswitch voltage:** adjustable in 0.1 V steps, clamped to 0–60 V.
- **Engine hours / distance:** accumulate while the simulated engine runs and are sent to the firmware as they update.

Fuel/voltage adjustments save automatically, work while stopped or offline, and send updates when connected. A fresh app launch starts with the engine off and voltage reset to 12.6 V; reconnecting USB within the same session retains the current voltage.

## Supported readings

The following values can be controlled by the app and emitted by the matching CAN_EMU_HW firmware. Actual reception depends on the reader supporting those signals.

| Reading | J1939 output | Passenger OBD-II output |
| --- | --- | --- |
| Engine RPM | PGN 61444 / EEC1 | Mode 01 PID 0C |
| Vehicle speed | PGN 65265 / CCVS1 | Mode 01 PID 0D |
| Full 17-character VIN | PGN 65260 via BAM transport | Mode 09 PID 02 via ISO-TP |
| Fuel level | PGN 65276 / FEFC | Not implemented |
| Keyswitch voltage | PGN 65271 / FEF7 | Not implemented |
| Odometer | PGN 65217 / FEC1 | Not implemented |
| Engine hours | PGN 65253 / FEE5 | Not implemented |

J1939 values are broadcast periodically. OBD-II requires a tester to send requests; it does not periodically broadcast telemetry. Fuel, voltage, odometer, and engine-hours commands do not add passenger OBD-II support for those values.

With updated Peko J1939 firmware, these values can be relayed over Peko's BLE telemetry characteristic as `rpm=`, `speed=`, `v=`, `fuel=`, `keyv=`, `odo=`, and `hours=`. This app itself controls the emulator over USB and does not receive that BLE telemetry.

Fuel, voltage, distance, and hours have protocol encoding steps; the receiving display may round values further. The emulator retains the latest commanded totals rather than integrating them a second time.

## More information

- [Application design and verification notes](docs/design.md)
- [Decision records](docs/decisions.md)
- [Companion firmware and hardware documentation](../CAN_EMU_HW/Readme.md)
- [MIT License](LICENSE)
