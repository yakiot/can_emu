import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:can_emu/main.dart';

void main() {
  testWidgets('App shell builds with bottom navigation',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.runAsync(() async {
      await tester.pumpWidget(const CanEmuApp());
      await tester.pump();
      expect(find.text('CAN Emulator'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);

      // Unmount so HomeShell disposes its AppState timer.
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });
  });
}
