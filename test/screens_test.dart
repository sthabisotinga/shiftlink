import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftlink/app.dart';
import 'package:shiftlink/data/models.dart';
import 'package:shiftlink/data/sample_repository.dart';
import 'package:shiftlink/services/face_scan_service.dart';
import 'package:shiftlink/state/app_controller.dart';
import 'package:shiftlink/widgets/tiles.dart';

/// Returns a sample scan straight away; the camera can't run in tests.
class _FakeFaceScanner extends FaceScanService {
  const _FakeFaceScanner();
  @override
  Future<FaceScan?> scan(BuildContext context, {required String title, required bool allowSample}) async =>
      FaceScan(capturedAt: DateTime(2026, 11, 27, 5, 50), livenessPassed: false, simulated: true);
}

/// Drives every screen at phone size so layout overflows and runtime errors
/// fail the build.
void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('en_ZA');
  });

  Future<AppController> pumpApp(WidgetTester tester, DateTime now, {bool signedIn = true}) async {
    tester.view.physicalSize = const Size(402 * 3, 874 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(signedIn ? {'sample.session': 'SEC002'} : {});
    final prefs = await SharedPreferences.getInstance();
    final app = AppController(repository: SampleOfficerRepository(prefs, clock: () => now), prefs: prefs, faceScanner: const _FakeFaceScanner(), clock: () => now);
    await tester.runAsync(app.bootstrap);
    await tester.pumpWidget(ShiftLinkOfficerApp(controller: app));
    await tester.pump(const Duration(milliseconds: 400));
    return app;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder.first);
    await settle(tester);
    await tester.tap(finder.first);
    await settle(tester);
  }

  Future<void> back(WidgetTester tester) async {
    await tester.pageBack();
    await settle(tester);
  }

  testWidgets('sign-in screen renders and fills the sample officer', (tester) async {
    await pumpApp(tester, DateTime(2026, 11, 27, 5, 30), signedIn: false);
    expect(find.text('Officer sign in'), findsOneWidget);
    await tap(tester, find.text('Fill in sample officer'));
    await tester.pump();
    expect(find.text('SEC002'), findsOneWidget);
  });

  for (final hour in [5, 9, 17]) {
    testWidgets('every tab and detail page renders at $hour:00', (tester) async {
      final app = await pumpApp(tester, DateTime(2026, 11, 27, hour, 30));

      // Home
      expect(find.textContaining(app.officer.firstName), findsWidgets);
      expect(find.text('Report\nincident'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Notices'), 300);
      await settle(tester);

      // Secondary pages from Home
      await tap(tester, find.text('Duty tasks'));
      await settle(tester);
      expect(find.text('Duty tasks'), findsWidgets);
      await tap(tester, find.text('Start-of-shift handover'));
      await settle(tester);
      expect(find.text('Instructions'), findsOneWidget);
      await back(tester);
      await back(tester);

      await tester.scrollUntilVisible(find.byTooltip('Announcements'), -300);
      await tap(tester, find.byTooltip('Announcements'));
      await settle(tester);
      expect(find.text('Announcements'), findsWidgets);
      await tap(tester, find.textContaining('moved to Melrose Arch').first);
      await settle(tester);
      expect(find.text('View the updated shift'), findsOneWidget);
      await tap(tester, find.text('View the updated shift'));
      await settle(tester);
      expect(find.text('Shift details'), findsOneWidget);
      await back(tester);
      await back(tester);
      await back(tester);

      // Attendance
      app.tab.value = 1;
      await settle(tester);
      expect(find.text('Your site'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('History'), 300);
      await settle(tester);

      // Shifts — week and month
      app.tab.value = 2;
      await settle(tester);
      expect(find.text('My Shifts'), findsWidgets);
      await tap(tester, find.text('Month'));
      await settle(tester);
      await tester.scrollUntilVisible(find.text('Coming up'), 300);
      await settle(tester);

      // Occurrences + form + detail
      app.tab.value = 3;
      await settle(tester);
      expect(find.text('Occurrence Book'), findsOneWidget);
      await tap(tester, find.byType(OccurrenceTile).hitTestable());
      await settle(tester);
      expect(find.text('WHAT HAPPENED'), findsOneWidget);
      await back(tester);
      await tap(tester, find.text('New entry'));
      await settle(tester);
      expect(find.text('New OB entry'), findsOneWidget);
      await tap(tester, find.text('Incident'));
      await settle(tester);
      expect(find.text('Severity'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Add more details'), 200, scrollable: find.descendant(of: find.byType(Form), matching: find.byType(Scrollable)).first);
      await tap(tester, find.text('Add more details'));
      expect(find.text('Site'), findsWidgets);
      await tap(tester, find.byTooltip('Close'));
      await settle(tester);

      // Profile
      app.tab.value = 4;
      await settle(tester);
      expect(find.text(app.officer.fullName), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Sign out'), 300);
      await settle(tester);
    });
  }

  testWidgets('clock-in sheet verifies location and clocks in', (tester) async {
    final app = await pumpApp(tester, DateTime(2026, 11, 27, 5, 50));
    await tap(tester, find.text('Clock in').hitTestable());
    await settle(tester);
    expect(find.textContaining('You\'re at Sandton'), findsOneWidget);
    expect(find.text('Scan face to clock in'), findsOneWidget);
    await tap(tester, find.text('Scan face to clock in'));
    await settle(tester);
    expect(find.textContaining('Clocked in at'), findsOneWidget);
    expect(find.text('Sample face scan'), findsOneWidget);
    expect(app.openRecord!.clockIn.faceScan!.simulated, isTrue);
    expect(app.onDuty, isTrue);
    await tap(tester, find.text('Done'));
    await settle(tester);
    expect(find.text('Clock out'), findsWidgets);
  });

  testWidgets('face scan screen offers a labelled sample scan when there is no camera', (tester) async {
    await pumpApp(tester, DateTime(2026, 11, 27, 5, 50));
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    FaceScan? result;
    nav.push(MaterialPageRoute<void>(builder: (context) => Builder(builder: (context) {
      return TextButton(
        onPressed: () async => result = await FaceScanService(findCameras: () async => const []).scan(context, title: 'Face scan to clock in', allowSample: true),
        child: const Text('open scan'),
      );
    })));
    await settle(tester);
    await tap(tester, find.text('open scan'));
    await settle(tester);
    expect(find.text('Face scan to clock in'), findsOneWidget);
    expect(find.text('No front camera'), findsOneWidget);
    await tap(tester, find.text('Use sample scan'));
    await settle(tester);
    expect(result?.simulated, isTrue);
    expect(result?.livenessPassed, isFalse);
  });
}
