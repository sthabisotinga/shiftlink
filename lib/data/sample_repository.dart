import 'dart:convert';

import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'officer_repository.dart';

/// Sample company data for running the officer app before a live backend is
/// commissioned. Names, sites and contract numbers match the ShiftLink
/// dashboard's sample company so both apps tell the same story.
///
/// The roster is generated relative to "now" so the app always opens on a
/// meaningful shift. Anything the officer does (clock events, OB entries,
/// task progress, read announcements, contacts) is stored on the device and
/// layered on top of the seed.
class SampleOfficerRepository implements OfficerRepository {
  @override
  Future<List<Payslip>> payslips() async => const [];

  @override
  Future<List<ClockDispute>> clockDisputes() async => const [];

  @override
  Future<void> reportMissedClock(MissedClockDraft draft) async {}

  SampleOfficerRepository(this._prefs, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final SharedPreferences _prefs;
  final DateTime Function() _clock;

  static const sampleEmployeeNumber = 'SEC002';
  static const samplePin = '2468';

  static const _kSession = 'sample.session';
  static const _kAttendance = 'sample.attendance';
  static const _kOccurrences = 'sample.occurrences';
  static const _kTasks = 'sample.taskProgress';
  static const _kRead = 'sample.readAnnouncements';
  static const _kContacts = 'sample.contacts';

  static const _latency = Duration(milliseconds: 350);

  static const company = Company(
    id: '11111111-1111-4111-8111-111111111111',
    name: 'ShiftLink Security',
    psiraNumber: 'PSIRA 2045871',
    controlRoomPhone: '+27 11 555 0100',
    hrEmail: 'hr@shiftlink.demo',
    hrPhone: '+27 11 555 0123',
    headOffice: '12 Rivonia Road, Sandton, 2196',
  );

  static const sandton = Site(
    id: '33333333-3333-4333-8333-333333333331',
    code: 'SAN',
    name: 'Sandton City Office Park',
    client: 'Sandton City Office Park',
    address: 'Rivonia Rd, Sandton, Johannesburg',
    branch: 'Johannesburg (JHB)',
    latitude: -26.1076,
    longitude: 28.0567,
    radiusM: 200,
    contractNumber: '4500123456',
    accessNotes: 'Report to the guard house at the Rivonia Road main gate. Radio channel 3. Keys and the panic button are signed for at handover.',
  );

  static const melrose = Site(
    id: '33333333-3333-4333-8333-333333333333',
    code: 'MEL',
    name: 'Melrose Arch Retail Precinct',
    client: 'Melrose Arch Properties',
    address: 'Melrose Blvd, Melrose North, Johannesburg',
    branch: 'Johannesburg (JHB)',
    latitude: -26.1324,
    longitude: 28.0679,
    radiusM: 180,
    contractNumber: '4500123512',
    accessNotes: 'Enter through the security office on Melrose Square, level P1. Collect a precinct radio from the control room.',
  );

  static const _supervisors = {
    'SAN': ('Thabo Nkosi', '+27 82 555 0141'),
    'MEL': ('Bongani Zulu', '+27 83 555 0178'),
  };

  @override
  bool get isSample => true;

  @override
  Future<String?> restoreSession() async => _prefs.getString(_kSession);

  @override
  Future<void> signIn({required String employeeNumber, required String pin}) async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (employeeNumber.trim().toUpperCase() != sampleEmployeeNumber || pin.trim() != samplePin) {
      throw const SignInException('That employee number and PIN do not match. Check both and try again.');
    }
    await _prefs.setString(_kSession, sampleEmployeeNumber);
  }

  @override
  Future<void> signOut() async => _prefs.remove(_kSession);

  @override
  Future<OfficerSnapshot> load() async {
    await Future<void>.delayed(_latency);
    final now = _clock();
    final shifts = _roster(now);
    final attendance = _attendance(shifts, now);
    final current = _todaysShift(shifts, now);
    final previous = shifts.lastWhere((s) => s.end.isBefore(current.start), orElse: () => current);
    return OfficerSnapshot(
      company: company,
      officer: _officer(),
      sites: {sandton.id: sandton, melrose.id: melrose},
      shifts: shifts,
      attendance: attendance,
      occurrences: _occurrences(previous),
      tasks: _tasks(current, previous),
      announcements: _announcements(shifts, now),
    );
  }

  // ---------------------------------------------------------------- officer

  Officer _officer() {
    final stored = _prefs.getString(_kContacts);
    final contacts = stored == null
        ? const [
            EmergencyContact(id: 'ec-1', name: 'Mpho Mokoena', relationship: 'Mother', phone: '+27 72 555 0193'),
            EmergencyContact(id: 'ec-2', name: 'Thandi Sithole', relationship: 'Sister', phone: '+27 61 555 0127'),
          ]
        : (jsonDecode(stored) as List).map((e) => EmergencyContact.fromJson((e as Map).cast())).toList();
    return Officer(
      id: '44444444-4444-4444-8444-444444444442',
      firstName: 'Lerato',
      lastName: 'Mokoena',
      employeeNumber: sampleEmployeeNumber,
      psiraGrade: 'C',
      psiraNumber: '3412678',
      psiraExpiry: DateTime(2027, 6, 30),
      jobTitle: 'Security Officer',
      branch: 'Johannesburg (JHB)',
      homeSiteId: sandton.id,
      employmentStart: DateTime(2024, 6, 15),
      phone: '+27 82 555 0142',
      email: 'lerato.mokoena@shiftlink.demo',
      idNumberMasked: '•••••••• 0861',
      address: '45 Louis Botha Ave, Orange Grove, 2192',
      emergencyContacts: contacts,
    );
  }

  // ----------------------------------------------------------------- roster

  /// A 4-on / 4-off rotation of 12-hour shifts, alternating day and night
  /// blocks. Today's block is a day block until 16:00, then a night block.
  List<Shift> _roster(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final todayKind = now.hour < 16 ? ShiftKind.day : ShiftKind.night;
    final shifts = <Shift>[];
    var reliefPlaced = false;
    for (var d = -35; d <= 42; d++) {
      final phase = ((d + 1) % 8 + 8) % 8;
      if (phase >= 4) continue;
      final block = ((d + 1) / 8).floor();
      final kind = block.isEven ? todayKind : (todayKind == ShiftKind.day ? ShiftKind.night : ShiftKind.day);
      final date = DateTime(today.year, today.month, today.day + d);
      final start = DateTime(date.year, date.month, date.day, kind == ShiftKind.day ? 6 : 18);
      final end = start.add(const Duration(hours: 12));
      // The second shift of the next block is a relief shift at Melrose Arch.
      final relief = !reliefPlaced && block == 1 && phase == 1;
      if (relief) reliefPlaced = true;
      final site = relief ? melrose : sandton;
      final supervisor = _supervisors[site.code]!;
      shifts.add(Shift(
        id: 'alloc-${DateFormat('yyyyMMdd').format(date)}-${kind.name}',
        siteId: site.id,
        start: start,
        end: end,
        kind: kind,
        post: relief ? 'Precinct foot patrol — Zone B' : (kind == ShiftKind.day ? 'Main gate — Access control' : 'Main gate — Night access & patrol'),
        role: relief ? 'Patrol officer' : 'Access control',
        supervisorName: supervisor.$1,
        supervisorPhone: supervisor.$2,
        bookingReference: relief ? 'BK-2026-031' : 'BK-2026-014',
        lineNumber: relief ? '20' : '10',
        instructions: relief
            ? const [
                'Collect a precinct radio and body camera from the control room.',
                'Patrol Zone B (Melrose Square to the Gautrain bus stop) every 45 minutes.',
                'Log every patrol and any incident in the OB.',
              ]
            : kind == ShiftKind.day
                ? const [
                    'Verify every visitor against the access list and issue a visitor badge.',
                    'Contractors need a signed work permit from building management.',
                    'Delivery vehicles go through the loading-bay boom only.',
                  ]
                : const [
                    'Main gate is pedestrian-closed from 20:00 — tenants use access cards only.',
                    'Patrol the perimeter and parking levels every two hours.',
                    'Call the control room before letting any after-hours contractor in.',
                  ],
        changeNote: relief ? 'Moved from Sandton City Office Park to Melrose Arch to cover a relief booking.' : null,
      ));
    }
    return shifts;
  }

  Shift _todaysShift(List<Shift> shifts, DateTime now) =>
      shifts.firstWhere((s) => s.end.isAfter(now), orElse: () => shifts.last);

  // ------------------------------------------------------------- attendance

  List<AttendanceRecord> _attendance(List<Shift> shifts, DateTime now) {
    final device = _deviceAttendance();
    final past = shifts.where((s) => s.end.isBefore(now)).toList()..sort((a, b) => b.start.compareTo(a.start));
    final records = <AttendanceRecord>[];
    for (final (i, shift) in past.indexed) {
      if (device.containsKey(shift.id)) continue;
      final site = shift.siteId == melrose.id ? melrose : sandton;
      final jitter = (shift.start.day * 7 + shift.start.month) % 9;
      final late = i == 3;
      final inAt = late ? shift.start.add(const Duration(minutes: 7)) : shift.start.subtract(Duration(minutes: 3 + jitter));
      final outAt = shift.end.add(Duration(minutes: 1 + jitter % 4));
      ClockEvent event(ClockType type, DateTime at, double distance) => ClockEvent(
            type: type,
            at: at,
            latitude: site.latitude + 0.00012,
            longitude: site.longitude + 0.00009,
            accuracyM: 8 + jitter.toDouble(),
            distanceM: distance,
            withinGeofence: true,
            simulated: true,
            faceScan: FaceScan(capturedAt: at, livenessPassed: false, simulated: true),
          );
      records.add(AttendanceRecord(
        id: 'att-${shift.id}',
        shiftId: shift.id,
        siteId: site.id,
        clockIn: event(ClockType.clockIn, inAt, 14.0 + jitter * 2),
        clockOut: event(ClockType.clockOut, outAt, 19.0 + jitter),
        review: i < 2 ? ReviewStatus.pending : ReviewStatus.approved,
      ));
    }
    records.addAll(device.values);
    records.sort((a, b) => b.clockIn.at.compareTo(a.clockIn.at));
    return records;
  }

  Map<String, AttendanceRecord> _deviceAttendance() {
    final raw = _prefs.getString(_kAttendance);
    if (raw == null) return {};
    final list = (jsonDecode(raw) as List).map((e) => AttendanceRecord.fromJson((e as Map).cast()));
    return {for (final r in list) r.shiftId: r};
  }

  Future<void> _saveDeviceRecord(AttendanceRecord record) async {
    final all = _deviceAttendance()..[record.shiftId] = record;
    await _prefs.setString(_kAttendance, jsonEncode(all.values.map((r) => r.toJson()).toList()));
  }

  @override
  Future<AttendanceRecord> clockIn({required Shift shift, required ClockEvent event}) async {
    await Future<void>.delayed(_latency);
    final record = AttendanceRecord(
      id: 'att-${shift.id}',
      shiftId: shift.id,
      siteId: shift.siteId,
      clockIn: event,
      review: event.withinGeofence ? ReviewStatus.pending : ReviewStatus.flagged,
    );
    await _saveDeviceRecord(record);
    return record;
  }

  @override
  Future<AttendanceRecord> clockOut({required AttendanceRecord record, required ClockEvent event}) async {
    await Future<void>.delayed(_latency);
    final updated = record.copyWith(
      clockOut: event,
      review: record.review == ReviewStatus.flagged || !event.withinGeofence ? ReviewStatus.flagged : ReviewStatus.pending,
    );
    await _saveDeviceRecord(updated);
    return updated;
  }

  // ------------------------------------------------------------ occurrences

  List<Occurrence> _deviceOccurrences() {
    final raw = _prefs.getString(_kOccurrences);
    if (raw == null) return [];
    return (jsonDecode(raw) as List).map((e) => Occurrence.fromJson((e as Map).cast())).toList();
  }

  static const _seedObNumber = 412;

  List<Occurrence> _occurrences(Shift previous) {
    final base = previous.start;
    Occurrence seed(int n, OccurrenceType type, Severity? severity, String title, String description, Duration after,
            {String location = 'Main gate', String people = '', String action = '', String police = ''}) =>
        Occurrence(
          id: 'ob-seed-$n',
          reference: 'OB-SAN-${n.toString().padLeft(4, '0')}',
          type: type,
          severity: severity,
          title: title,
          description: description,
          occurredAt: base.add(after),
          submittedAt: base.add(after).add(const Duration(minutes: 6)),
          siteId: sandton.id,
          location: location,
          peopleInvolved: people,
          actionTaken: action,
          policeReference: police,
          photoPaths: const [],
          status: OccurrenceStatus.acknowledged,
          acknowledgedBy: 'Thabo Nkosi',
          createdOnDevice: false,
        );
    final seeded = [
      seed(_seedObNumber, OccurrenceType.handover, null, 'Shift handover — all posts secure',
          'Took over from the outgoing officer. 4 radios, 1 panic button and the main-gate key set counted and signed for. No open items from the previous shift.',
          const Duration(minutes: 4), location: 'Guard house', action: 'Handover register signed by both officers.'),
      seed(_seedObNumber - 1, OccurrenceType.visitor, Severity.medium, 'Delivery vehicle arrived without a gate pass',
          'White Isuzu truck (reg. ND 452-113) arrived for Block C with no gate pass. Driver stated the delivery was booked by the tenant on level 4.',
          const Duration(hours: 3, minutes: 12), location: 'Loading-bay boom', people: 'Driver: S. Mahlangu (ID sighted)',
          action: 'Vehicle held at the boom. Tenant contacted, who confirmed the booking by email. Pass issued and vehicle logged in.'),
      seed(_seedObNumber - 2, OccurrenceType.hazard, Severity.low, 'Lighting fault on parking level P2',
          'Three ceiling lights out between bays 40 and 52 on P2. Area is noticeably dark.',
          const Duration(hours: 7, minutes: 40), location: 'Parking level P2',
          action: 'Reported to building management (ticket FM-20931). Added the area to patrol route until repaired.'),
      seed(_seedObNumber - 3, OccurrenceType.incident, Severity.high, 'Person loitering at the north fence',
          'Male in a grey hoodie seen on CCTV testing the north perimeter fence near the generator yard. Left on foot towards Rivonia Rd when approached.',
          const Duration(hours: -60), location: 'North fence — generator yard', people: 'Unknown male, approx. 30 years, grey hoodie',
          action: 'Approached with the patrol officer, person left. Control room informed and SAPS Sandton notified.', police: 'CAS 214/11/2026'),
    ];
    return [..._deviceOccurrences(), ...seeded]..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
  }

  @override
  Future<Occurrence> submitOccurrence(OccurrenceDraft draft) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final existing = _deviceOccurrences();
    final site = draft.siteId == melrose.id ? melrose : sandton;
    final number = _seedObNumber + existing.length + 1;
    final now = _clock();
    final entry = Occurrence(
      id: 'ob-${now.microsecondsSinceEpoch}',
      reference: 'OB-${site.code}-${number.toString().padLeft(4, '0')}',
      type: draft.type,
      severity: draft.severity,
      title: draft.title,
      description: draft.description,
      occurredAt: draft.occurredAt,
      submittedAt: now,
      siteId: draft.siteId,
      location: draft.location,
      peopleInvolved: draft.peopleInvolved,
      actionTaken: draft.actionTaken,
      policeReference: draft.policeReference,
      photoPaths: draft.photoPaths,
      status: OccurrenceStatus.submitted,
      acknowledgedBy: null,
      createdOnDevice: true,
    );
    await _prefs.setString(_kOccurrences, jsonEncode([entry, ...existing].map((e) => e.toJson()).toList()));
    return entry;
  }

  // ------------------------------------------------------------------ tasks

  Map<String, TaskProgress> _progress() {
    final raw = _prefs.getString(_kTasks);
    if (raw == null) return {};
    return (jsonDecode(raw) as Map).map((k, v) => MapEntry(k as String, TaskProgress.fromJson((v as Map).cast())));
  }

  List<DutyTask> _tasks(Shift current, Shift previous) {
    final progress = _progress();
    List<DutyTask> forShift(Shift s, {required bool done}) {
      final night = s.kind == ShiftKind.night;
      final supervisor = s.supervisorName;
      DutyTask task(String key, String title, String summary, List<String> steps, TaskCategory category, Duration due,
          {bool high = false, bool report = false}) {
        final id = '${s.id}-$key';
        final seeded = done
            ? TaskProgress(
                status: TaskStatus.done,
                startedAt: s.start.add(due).subtract(const Duration(minutes: 25)),
                completedAt: s.start.add(due).subtract(const Duration(minutes: 4)),
                completionNote: report ? 'Completed as instructed. Nothing further to report.' : null,
              )
            : const TaskProgress(status: TaskStatus.todo);
        return DutyTask(
          id: id,
          shiftId: s.id,
          siteId: s.siteId,
          title: title,
          summary: summary,
          steps: steps,
          category: category,
          dueAt: s.start.add(due),
          highPriority: high,
          requiresReport: report,
          assignedBy: supervisor,
          status: TaskStatus.todo,
        ).withProgress(progress[id] ?? seeded);
      }

      return [
        task('handover', 'Start-of-shift handover', 'Take over the post from the outgoing officer and confirm all equipment.', const [
          'Meet the outgoing officer at the guard house.',
          'Count and sign for keys, radios and the panic button.',
          'Read the last shift\'s OB entries for anything still open.',
          'Test your radio on channel 3 with the control room.',
        ], TaskCategory.inspection, const Duration(minutes: 20), high: true),
        task('patrol', night ? 'Night perimeter patrol' : 'Perimeter patrol — north fence & loading bay',
            'Walk the full perimeter and confirm the fence, gates and loading bay are secure.', const [
          'Start at the guard house and walk clockwise to the generator yard.',
          'Check the north fence for cuts, gaps or climbing aids.',
          'Confirm the loading-bay roller doors are locked.',
          'Photograph anything damaged and note it in your report.',
        ], TaskCategory.patrol, const Duration(hours: 2), report: true),
        task('register', 'Visitor & contractor register audit',
            'Make sure every visitor and contractor on site is signed in with a badge number.', const [
          'Compare the visitor register with the badges issued.',
          'Confirm each contractor has a signed work permit.',
          'Follow up on anyone not signed out from the previous day.',
        ], TaskCategory.access, const Duration(hours: 4)),
        task('fire', 'Fire equipment inspection — Block C',
            'Monthly visual check of the extinguishers and hose reels in Block C.', const [
          'Check each extinguisher\'s pressure gauge is in the green.',
          'Confirm seals and inspection tags are intact and in date.',
          'Make sure hose reels and fire exits are not obstructed.',
          'Report anything missing or damaged.',
        ], TaskCategory.inspection, const Duration(hours: 6), high: true, report: true),
        task('summary', 'End-of-shift OB summary', 'Summarise the shift in the Occurrence Book before handover.', const [
          'List every incident and its status.',
          'Note equipment handed over to the next officer.',
          'Flag anything the next shift must follow up.',
        ], TaskCategory.report, const Duration(hours: 11, minutes: 30), report: true),
      ];
    }

    return [
      ...forShift(current, done: false),
      if (previous.id != current.id) ...forShift(previous, done: true),
    ];
  }

  @override
  Future<void> saveTaskProgress(String taskId, TaskProgress progress) async {
    await Future<void>.delayed(_latency);
    final all = _progress()..[taskId] = progress;
    await _prefs.setString(_kTasks, jsonEncode(all.map((k, v) => MapEntry(k, v.toJson()))));
  }

  // ---------------------------------------------------------- announcements

  List<Announcement> _announcements(List<Shift> shifts, DateTime now) {
    final read = (_prefs.getStringList(_kRead) ?? const []).toSet();
    final relief = shifts.firstWhere((s) => s.changeNote != null, orElse: () => shifts.last);
    final reliefDay = DateFormat('EEEE d MMMM', 'en_ZA').format(relief.start);
    final reliefTime = '${DateFormat('HH:mm').format(relief.start)}–${DateFormat('HH:mm').format(relief.end)}';
    final payMonth = DateFormat('MMMM', 'en_ZA').format(now);
    Announcement a(String id, String title, String body, AnnouncementCategory category, Duration ago, String author,
            {bool important = false, bool readByDefault = false, String? shiftId}) =>
        Announcement(
          id: id,
          title: title,
          body: body,
          category: category,
          postedAt: now.subtract(ago),
          author: author,
          important: important,
          read: readByDefault || read.contains(id),
          shiftId: shiftId,
        );
    return [
      a('ann-relief', 'Your $reliefDay shift has moved to Melrose Arch',
          'To cover a relief booking, your $reliefDay shift ($reliefTime) is now at Melrose Arch Retail Precinct, Zone B foot patrol. '
              'Report to the security office on Melrose Square (level P1) 15 minutes early to collect a precinct radio and body camera.\n\n'
              'Your supervisor for this shift is Bongani Zulu. Your other shifts this week are unchanged.',
          AnnouncementCategory.shiftChange, const Duration(hours: 3), 'Palesa Dube · Operations Manager',
          important: true, shiftId: relief.id),
      a('ann-loadshedding', 'Load-shedding: Sandton main gate procedure',
          'Eskom has announced Stage 2 load-shedding for the rest of the week. When the power goes off at the main gate:\n\n'
              '1. The boom switches to battery and stays closed — open it with the manual key in the guard house only after verifying access.\n'
              '2. Record each manual opening in the OB with the vehicle registration.\n'
              '3. Call the control room if the generator has not started within 2 minutes.',
          AnnouncementCategory.operations, const Duration(hours: 20), 'Thabo Nkosi · Site Supervisor', important: true),
      a('ann-heat', 'Heat advisory for day shifts',
          'Temperatures above 32°C are forecast for Johannesburg this week. Keep your water bottle with you, use the shaded post rotation agreed '
              'with your supervisor, and report dizziness or headaches to the control room immediately.',
          AnnouncementCategory.safety, const Duration(days: 1, hours: 4), 'Health & Safety Office'),
      a('ann-pay', '$payMonth pay dates and timesheet cut-off',
          'Timesheets for $payMonth close on the 20th. Make sure every shift has a clock-in and clock-out — shifts with missing clock events '
              'are held for supervisor review and may only be paid in the next cycle. Payslips will be available on the 25th.',
          AnnouncementCategory.company, const Duration(days: 2), 'Payroll · ShiftLink Security'),
      a('ann-psira', 'PSIRA renewals — check your expiry date',
          'Officers whose PSIRA registration expires in the next 90 days must start their renewal now. Your expiry date is shown on your profile. '
              'HR can help with the paperwork.',
          AnnouncementCategory.company, const Duration(days: 5), 'HR · ShiftLink Security', readByDefault: true),
      a('ann-register', 'New visitor register at Sandton main gate',
          'From Monday the main gate uses the new numbered visitor register. Every visitor gets a numbered badge that must be returned on exit. '
              'Unreturned badges must be recorded in the OB.',
          AnnouncementCategory.operations, const Duration(days: 8), 'Thabo Nkosi · Site Supervisor', readByDefault: true),
    ];
  }

  @override
  Future<void> markAnnouncementsRead(Iterable<String> ids) async {
    final read = (_prefs.getStringList(_kRead) ?? const []).toSet()..addAll(ids);
    await _prefs.setStringList(_kRead, read.toList());
  }

  @override
  Future<void> saveEmergencyContacts(List<EmergencyContact> contacts) async {
    await Future<void>.delayed(_latency);
    await _prefs.setString(_kContacts, jsonEncode(contacts.map((c) => c.toJson()).toList()));
  }

  @override
  Future<void> resetSampleData() async {
    for (final key in [_kAttendance, _kOccurrences, _kTasks, _kRead, _kContacts]) {
      await _prefs.remove(key);
    }
  }
}
