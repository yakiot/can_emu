import 'package:flutter/material.dart';

import '../state/app_state.dart';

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
  late final TextEditingController _bleMac;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    final s = widget.state;
    _hours =
        TextEditingController(text: s.totalEngineHours.toStringAsFixed(2));
    _distance =
        TextEditingController(text: s.totalDistanceKm.toStringAsFixed(1));
    _vin = TextEditingController(text: s.vin);
    _bleMac = TextEditingController(text: s.bleMac);
  }

  @override
  void dispose() {
    _hours.dispose();
    _distance.dispose();
    _vin.dispose();
    _bleMac.dispose();
    super.dispose();
  }

  void _save() {
    final hours = double.tryParse(_hours.text);
    final dist = double.tryParse(_distance.text);
    final vin = _vin.text.trim();
    if (vin.length > 17) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('VIN must be 17 characters or less')));
      return;
    }
    widget.state.setTotals(
        hours: hours,
        distanceKm: dist,
        newVin: vin,
        newBleMac: _bleMac.text.trim());
    setState(() => _dirty = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Settings saved')));
  }

  void _markDirty([Object? _]) => setState(() => _dirty = true);

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Stored Values',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                TextField(
                  controller: _hours,
                  onChanged: _markDirty,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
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
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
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
                  controller: _bleMac,
                  onChanged: _markDirty,
                  decoration: const InputDecoration(
                    labelText: 'BLE MAC Address',
                    hintText: 'AA:BB:CC:DD:EE:FF',
                    helperText:
                        'Leave at default to connect to any ECUEMU device',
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
          'Values are stored in phone local storage. The VIN is sent to the '
          'emulator when a BLE connection is active.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
