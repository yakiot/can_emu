import 'package:flutter/material.dart';

import '../state/app_state.dart';

class MainPage extends StatelessWidget {
  final AppState state;
  const MainPage({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // BLE connection indicator / toggle
            Card(
              child: ListTile(
                leading: Icon(
                  state.bleConnected
                      ? Icons.bluetooth_connected
                      : Icons.bluetooth_disabled,
                  color: state.bleConnected ? Colors.green : Colors.grey,
                ),
                title: Text(state.bleConnected
                    ? 'BLE Connected'
                    : 'BLE Disconnected'),
                subtitle: state.bleStatus.isEmpty
                    ? null
                    : Text(state.bleStatus),
                trailing: FilledButton.tonal(
                  onPressed: state.scanning ? null : state.toggleBle,
                  child: Text(state.scanning
                      ? 'Scanning…'
                      : (state.bleConnected ? 'Disconnect' : 'Connect')),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Engine start/stop
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            state.engineOn ? Colors.red : Colors.green,
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: state.toggleEngine,
                      icon: Icon(state.engineOn
                          ? Icons.stop
                          : Icons.play_arrow),
                      label: Text(
                          state.engineOn ? 'STOP ENGINE' : 'START ENGINE'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),

            // RPM + Speed controls side by side
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _ControlCard(
                    title: 'Engine RPM',
                    value: state.rpm.toStringAsFixed(0),
                    unit: 'rpm',
                    enabled: state.engineOn,
                    onDec: () => state.bumpRpm(-100),
                    onInc: () => state.bumpRpm(100),
                  ),
                ),
                Expanded(
                  child: _ControlCard(
                    title: 'Vehicle Speed',
                    value: state.speed.toStringAsFixed(1),
                    unit: 'km/h',
                    enabled: state.engineOn,
                    onDec: () => state.bumpSpeed(-5),
                    onInc: () => state.bumpSpeed(5),
                  ),
                ),
              ],
            ),

            // Totals
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _Stat(
                      label: 'Engine Hours',
                      value: state.totalEngineHours.toStringAsFixed(2),
                      unit: 'h',
                    ),
                    _Stat(
                      label: 'Total Distance',
                      value: state.totalDistanceKm.toStringAsFixed(1),
                      unit: 'km',
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ControlCard extends StatelessWidget {
  final String title;
  final String value;
  final String unit;
  final bool enabled;
  final VoidCallback onDec;
  final VoidCallback onInc;

  const _ControlCard({
    required this.title,
    required this.value,
    required this.unit,
    required this.enabled,
    required this.onDec,
    required this.onInc,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(value,
                    style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(width: 4),
                Text(unit),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filledTonal(
                  onPressed: enabled ? onDec : null,
                  icon: const Icon(Icons.remove),
                ),
                const SizedBox(width: 24),
                IconButton.filledTonal(
                  onPressed: enabled ? onInc : null,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final String unit;

  const _Stat({required this.label, required this.value, required this.unit});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        Text('$value $unit',
            style: Theme.of(context).textTheme.headlineSmall),
      ],
    );
  }
}
