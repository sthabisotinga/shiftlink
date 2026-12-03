import 'package:flutter/material.dart';

import '../state/app_controller.dart';
import 'attendance/attendance_screen.dart';
import 'home/home_screen.dart';
import 'occurrences/occurrences_screen.dart';
import 'profile/profile_screen.dart';
import 'shifts/shifts_screen.dart';

/// Bottom navigation: Home, Attendance, My Shifts, Occurrences, Profile.
/// Tasks and Announcements open from Home as secondary pages.
class AppShell extends StatelessWidget {
  const AppShell({super.key});

  static const _pages = [HomeScreen(), AttendanceScreen(), ShiftsScreen(), OccurrencesScreen(), ProfileScreen()];

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return ValueListenableBuilder<int>(
      valueListenable: app.tab,
      builder: (context, index, _) => Scaffold(
        body: IndexedStack(index: index, children: _pages),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFE6E9EF)))),
          child: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: (i) => app.tab.value = i,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: [
              const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
              NavigationDestination(
                icon: Badge(isLabelVisible: app.onDuty, smallSize: 8, backgroundColor: const Color(0xFF00C875), child: const Icon(Icons.fingerprint_rounded)),
                selectedIcon: const Icon(Icons.fingerprint_rounded),
                label: 'Attendance',
              ),
              const NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month_rounded), label: 'My Shifts'),
              const NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book_rounded), label: 'Occurrences'),
              const NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Profile'),
            ],
          ),
        ),
      ),
    );
  }
}
