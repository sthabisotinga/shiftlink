import 'package:flutter/material.dart';

import '../state/site_controller.dart';
import 'clock_screen.dart';
import 'enrol_screen.dart';
import 'scanner_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final app = SiteScope.of(context);
    return Scaffold(
      body: IndexedStack(index: _tab, children: const [ClockScreen(), EnrolScreen(), ScannerScreen()]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.fingerprint), label: 'Clock'),
          NavigationDestination(
            icon: Badge(isLabelVisible: app.requests.isNotEmpty, label: Text('${app.requests.length}'), child: const Icon(Icons.how_to_reg_outlined)),
            label: 'Enrol',
          ),
          NavigationDestination(
            icon: Badge(isLabelVisible: app.scanner != ScannerState.ready, smallSize: 8, child: const Icon(Icons.usb_rounded)),
            label: 'Scanner',
          ),
        ],
      ),
    );
  }
}
