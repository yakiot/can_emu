import 'package:flutter/material.dart';

import 'pages/main_page.dart';
import 'pages/scan_page.dart';
import 'pages/settings_page.dart';
import 'state/app_state.dart';

void main() {
  runApp(const CanEmuApp());
}

class CanEmuApp extends StatelessWidget {
  const CanEmuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CAN Emulator',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final AppState _state = AppState();
  int _tab = 0;

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const titles = ['CAN Emulator', 'Devices', 'Settings'];
    final pages = [
      MainPage(state: _state),
      ScanPage(state: _state),
      SettingsPage(state: _state),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_tab]),
      ),
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.speed), label: 'Main'),
          NavigationDestination(
              icon: Icon(Icons.bluetooth_searching), label: 'Devices'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}
