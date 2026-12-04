import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftlink/app.dart';
import 'package:shiftlink/data/models.dart';
import 'package:shiftlink/data/sample_repository.dart';
import 'package:shiftlink/state/app_controller.dart';

/// The sample officer, but not on any roster yet (a new login): CADRE sends no shifts.
/// With [withSites] false the officer also has no site at all.
class _NoRosterRepository extends SampleOfficerRepository {
  _NoRosterRepository(super.prefs, {super.clock, this.withSites = true});
  final bool withSites;

  @override
  Future<OfficerSnapshot> load() async {
    final full = await super.load();
    return OfficerSnapshot(
      company: full.company,
      officer: full.officer,
      sites: withSites ? {full.officer.homeSiteId: full.sites[full.officer.homeSiteId]!} : const {},
      shifts: const [],
      attendance: const [],
      occurrences: full.occurrences,
      tasks: const [],
      announcements: full.announcements,
    );
  }
}

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('en_ZA');
  });

  final now = DateTime(2026, 12, 4, 9, 30);

  Future<AppController> signedIn({bool withSites = true}) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final app = AppController(repository: _NoRosterRepository(prefs, clock: () => now, withSites: withSites), prefs: prefs, clock: () => now);
    await app.signIn(SampleOfficerRepository.sampleEmployeeNumber, SampleOfficerRepository.samplePin);
    return app;
  }

  group('Officer with no roster yet', () {
    test('gets an unrostered shift at their home site that they can clock in for', () async {
      final app = await signedIn();
      final shift = app.focusShift;
      expect(shift.siteId, app.officer.homeSiteId);
      expect(shift.post, 'Not on the roster yet');
      expect(app.canClockIn(shift), isTrue);
      expect(app.upcomingShifts(), isEmpty);
    });

    test('with no site at all, screens still work but clocking in is off', () async {
      final app = await signedIn(withSites: false);
      expect(app.siteOf(app.officer.homeSiteId).name, 'No site assigned');
      expect(app.canClockIn(app.focusShift), isFalse);
    });
  });

  for (final withSites in [true, false]) {
    testWidgets('every tab renders for an officer with no roster (site: $withSites)', (tester) async {
      tester.view.physicalSize = const Size(402 * 3, 874 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({'sample.session': 'SEC002'});
      final prefs = await SharedPreferences.getInstance();
      final app = AppController(repository: _NoRosterRepository(prefs, clock: () => now, withSites: withSites), prefs: prefs, clock: () => now);
      await tester.runAsync(app.bootstrap);
      await tester.pumpWidget(ShiftLinkOfficerApp(controller: app));
      for (var tab = 0; tab < 5; tab++) {
        app.tab.value = tab;
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        expect(tester.takeException(), isNull, reason: 'tab $tab');
      }
    });
  }
}
