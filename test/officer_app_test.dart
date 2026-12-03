import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftlink/data/models.dart';
import 'package:shiftlink/data/officer_repository.dart';
import 'package:shiftlink/data/sample_repository.dart';
import 'package:shiftlink/services/location_service.dart';
import 'package:shiftlink/state/app_controller.dart';

final _face = FaceScan(capturedAt: DateTime(2026, 11, 27, 5, 55), photoPath: '/tmp/face.jpg', livenessPassed: true, simulated: false);

Future<AppController> _signedIn(DateTime now) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final app = AppController(repository: SampleOfficerRepository(prefs, clock: () => now), prefs: prefs, clock: () => now);
  await app.signIn(SampleOfficerRepository.sampleEmployeeNumber, SampleOfficerRepository.samplePin);
  return app;
}

void main() {
  setUpAll(() => initializeDateFormatting('en_ZA'));

  group('Geo', () {
    test('offset and distance round-trip', () {
      final (lat, lon) = Geo.offset(-26.1076, 28.0567, 250, 90);
      expect(Geo.distanceM(-26.1076, 28.0567, lat, lon), closeTo(250, 0.5));
      expect(Geo.bearingDeg(-26.1076, 28.0567, lat, lon), closeTo(90, 0.5));
    });

    test('geofence allows for GPS accuracy, capped at 50 m', () {
      GeofenceCheck check(double distance, double accuracy) => GeofenceCheck(
            site: SampleOfficerRepository.sandton,
            fix: GeoFix(latitude: 0, longitude: 0, accuracyM: accuracy, simulated: true),
            distanceM: distance,
            bearingDeg: 0,
          );
      expect(check(190, 5).within, isTrue);
      expect(check(230, 40).within, isTrue);
      expect(check(300, 500).within, isFalse);
    });
  });

  group('Sign in', () {
    test('rejects a wrong PIN', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = SampleOfficerRepository(await SharedPreferences.getInstance());
      expect(() => repo.signIn(employeeNumber: 'SEC002', pin: '0000'), throwsA(isA<SignInException>()));
    });
  });

  group('Roster', () {
    test('morning: today is a day shift ready to clock in', () async {
      final app = await _signedIn(DateTime(2026, 11, 27, 5, 30));
      final shift = app.focusShift;
      expect(shift.kind, ShiftKind.day);
      expect(shift.start, DateTime(2026, 11, 27, 6));
      expect(app.phaseOf(shift), ShiftPhase.clockInOpen);
      expect(app.canClockIn(shift), isTrue);
      expect(app.onDuty, isFalse);
    });

    test('evening: today is a night shift ending tomorrow', () async {
      final app = await _signedIn(DateTime(2026, 11, 27, 17));
      final shift = app.focusShift;
      expect(shift.kind, ShiftKind.night);
      expect(shift.end, DateTime(2026, 11, 28, 6));
    });

    test('past shifts carry attendance history and exactly one relief shift is flagged as changed', () async {
      final app = await _signedIn(DateTime(2026, 11, 27, 9));
      expect(app.attendance, isNotEmpty);
      expect(app.attendance.every((r) => !r.open), isTrue);
      expect(app.shifts.where((s) => s.changeNote != null), hasLength(1));
      expect(app.announcementForShift(app.shifts.firstWhere((s) => s.changeNote != null).id), isNotNull);
    });

    test('late when not clocked in five minutes after the start', () async {
      final app = await _signedIn(DateTime(2026, 11, 27, 6, 20));
      expect(app.phaseOf(app.focusShift), ShiftPhase.late);
    });
  });

  group('Clocking', () {
    test('clock in at site, then clock out, records hours and review state', () async {
      final now = DateTime(2026, 11, 27, 5, 55);
      final app = await _signedIn(now);
      final shift = app.focusShift;
      final check = await app.location.check(app.siteOf(shift.siteId), LocationMode.demoAtSite);
      expect(check.within, isTrue);

      final record = await app.clockIn(shift, check, face: _face);
      expect(record.review, ReviewStatus.pending);
      expect(app.onDuty, isTrue);
      expect(app.phaseOf(shift), ShiftPhase.onDuty);
      expect(app.canClockIn(shift), isFalse);

      final out = await app.clockOut(app.openRecord!, check, face: _face);
      expect(out.clockOut, isNotNull);
      expect(app.onDuty, isFalse);
      expect(app.phaseOf(shift), ShiftPhase.completed);
    });

    test('clock in away from site is flagged and keeps the reason', () async {
      final app = await _signedIn(DateTime(2026, 11, 27, 5, 55));
      final shift = app.focusShift;
      final check = await app.location.check(app.siteOf(shift.siteId), LocationMode.demoAway);
      expect(check.within, isFalse);
      final record = await app.clockIn(shift, check, face: _face, reason: 'Posted at the second gate');
      expect(record.review, ReviewStatus.flagged);
      expect(record.clockIn.exceptionReason, 'Posted at the second gate');
      expect(record.hasGeofenceException, isTrue);
    });

    test('clock events survive a reload from storage', () async {
      final now = DateTime(2026, 11, 27, 5, 55);
      final app = await _signedIn(now);
      final shift = app.focusShift;
      await app.clockIn(shift, await app.location.check(app.siteOf(shift.siteId), LocationMode.demoAtSite), face: _face);
      final again = AppController(repository: SampleOfficerRepository(app.prefs, clock: () => now), prefs: app.prefs, clock: () => now);
      await again.bootstrap();
      expect(again.auth, AuthState.signedIn);
      expect(again.onDuty, isTrue);
      final scan = again.openRecord!.clockIn.faceScan!;
      expect(scan.photoPath, '/tmp/face.jpg');
      expect(scan.livenessPassed, isTrue);
      expect(scan.simulated, isFalse);
    });
  });

  group('Occurrence book and tasks', () {
    test('new OB entry gets the next site reference', () async {
      final app = await _signedIn(DateTime(2026, 11, 27, 9));
      final entry = await app.submitOccurrence(OccurrenceDraft(
        type: OccurrenceType.incident,
        severity: Severity.medium,
        title: 'Gate left open',
        description: 'Pedestrian gate found open during patrol.',
        occurredAt: DateTime(2026, 11, 27, 8, 40),
        siteId: SampleOfficerRepository.sandton.id,
        location: 'Pedestrian gate',
        peopleInvolved: '',
        actionTaken: 'Closed and locked the gate.',
        policeReference: '',
        photoPaths: const [],
      ));
      expect(entry.reference, 'OB-SAN-0413');
      expect(app.occurrences.first.id, entry.id);
      expect(entry.status, OccurrenceStatus.submitted);
    });

    test('task moves through start and complete', () async {
      final app = await _signedIn(DateTime(2026, 11, 27, 9));
      expect(app.currentTasks, hasLength(5));
      final task = app.currentTasks.first;
      await app.startTask(task);
      expect(app.taskById(task.id).status, TaskStatus.inProgress);
      await app.completeTask(app.taskById(task.id), note: 'All equipment signed for.');
      final done = app.taskById(task.id);
      expect(done.status, TaskStatus.done);
      expect(done.completionNote, 'All equipment signed for.');
      expect(app.openTaskCount, 4);
    });

    test('marking announcements read lowers the unread count', () async {
      final app = await _signedIn(DateTime(2026, 11, 27, 9));
      final before = app.unreadCount;
      expect(before, greaterThan(0));
      await app.markRead([app.announcements.firstWhere((a) => !a.read).id]);
      expect(app.unreadCount, before - 1);
    });
  });
}
