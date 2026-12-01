import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../state/app_state.dart';

/// BLE scan page — lists nearby emulators; tap one to connect and
/// remember it for future scan-free connects.
class ScanPage extends StatefulWidget {
  final AppState state;
  const ScanPage({super.key, required this.state});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  bool _scanning = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() => _scanning = true);
    try {
      await widget.state.ble.startScan();
    } catch (_) {}
    await Future.delayed(const Duration(seconds: 10));
    if (mounted) setState(() => _scanning = false);
  }

  @override
  void dispose() {
    widget.state.ble.stopScan();
    super.dispose();
  }

  String _name(ScanResult r) {
    if (r.advertisementData.advName.isNotEmpty) {
      return r.advertisementData.advName;
    }
    if (r.device.platformName.isNotEmpty) return r.device.platformName;
    return '(unknown)';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _scanning ? 'Scanning…' : 'Scan finished',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: _scanning ? null : _start,
                icon: const Icon(Icons.refresh),
                label: const Text('Rescan'),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<List<ScanResult>>(
            stream: widget.state.ble.scanResults,
            initialData: const [],
            builder: (context, snapshot) {
              final results = snapshot.data ?? [];
              if (results.isEmpty) {
                return const Center(child: Text('No devices found'));
              }
              return ListView.builder(
                itemCount: results.length,
                itemBuilder: (context, i) {
                  final r = results[i];
                  return ListTile(
                    leading: const Icon(Icons.bluetooth),
                    title: Text(_name(r)),
                    subtitle: Text(
                        '${r.device.remoteId.str}  •  ${r.rssi} dBm'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        widget.state.connectFromScan(r.device),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
