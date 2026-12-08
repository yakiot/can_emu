import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../constants.dart';

class SettingsPage extends StatefulWidget {
  final AppState state;
  const SettingsPage({super.key, required this.state});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _hours;
  late final TextEditingController _distance;
  late final TextEditingController _vin;
  late final TextEditingController _port;
  late final TextEditingController _devName;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    final s = widget.state;
    _hours = TextEditingController(text: s.totalEngineHours.toStringAsFixed(2));
    _distance = TextEditingController(
      text: s.totalDistanceKm.toStringAsFixed(1),
    );
    _vin = TextEditingController(text: s.vin);
    _port = TextEditingController(text: s.serialPort);
    _devName = TextEditingController(text: s.deviceName);
  }

  @override
  void dispose() {
    _hours.dispose();
    _distance.dispose();
    _vin.dispose();
    _port.dispose();
    _devName.dispose();
    super.dispose();
  }

  void _save() {
    final hours = double.tryParse(_hours.text);
    final dist = double.tryParse(_distance.text);
    final vin = _vin.text.trim().toUpperCase();
    if (!RegExp(r'^[A-HJ-NPR-Z0-9]{17}$').hasMatch(vin)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('VIN requires 17 letters/digits, excluding I, O and Q'),
        ),
      );
      return;
    }
    if (hours == null ||
        !hours.isFinite ||
        hours < 0 ||
        hours > AppConstants.maxEngineHours ||
        dist == null ||
        !dist.isFinite ||
        dist < 0 ||
        dist > AppConstants.maxDistanceKm) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter valid nonnegative engine hours and total distance',
          ),
        ),
      );
      return;
    }
    widget.state.setTotals(
      hours: hours,
      distanceKm: dist,
      newVin: vin,
      newSerialPort: _port.text.trim(),
      newDeviceName: _devName.text.trim(),
    );
    setState(() => _dirty = false);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Settings saved')));
  }

  void _markDirty([Object? _]) => setState(() => _dirty = true);

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListenableBuilder(
            listenable: widget.state,
            builder: (context, _) => SwitchListTile(
              title: Text('Protocol: ${widget.state.protocolLabel}'),
              subtitle: const Text(
                'Off: J1939 · On: OBD-II. Saved locally immediately. '
                'Does not switch ESP32 firmware; flash the matching protocol.',
              ),
              value: widget.state.isObdII,
              onChanged: widget.state.setProtocol,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Stored Values',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _hours,
                  onChanged: _markDirty,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Total Engine Hours',
                    suffixText: 'h',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _distance,
                  onChanged: _markDirty,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Total Distance',
                    suffixText: 'km',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _vin,
                  onChanged: _markDirty,
                  maxLength: 17,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'VIN Number',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _devName,
                  onChanged: _markDirty,
                  decoration: const InputDecoration(
                    labelText: 'Device Name',
                    hintText: 'ECUEMU',
                    helperText: 'Firmware devId; empty matches any emulator',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _port,
                  onChanged: _markDirty,
                  decoration: const InputDecoration(
                    labelText: 'Serial Port (optional override)',
                    hintText: '/dev/cu.usbserial-XXXX',
                    helperText: 'Usually leave empty — device is found by name',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: _dirty ? _save : null,
          icon: const Icon(Icons.save),
          label: const Text('Save'),
        ),
        const SizedBox(height: 8),
        Text(
          'Values are stored locally and sent to the emulator over USB on '
          'connect and save. Engine hours and distance are also sent as they accumulate.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
