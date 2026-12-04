import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models.dart';
import '../data/officer_repository.dart';
import '../services/location_service.dart';

enum ShiftPhase {
  upcoming('Upcoming'),
  clockInOpen('Ready to clock in'),
  late('Late — not clocked in'),
  onDuty('On duty'),
  completed('Completed'),
  missed('No attendance');

  const ShiftPhase(this.label);
  final String label;
}

enum AuthState { loading, signedOut, signedIn }

class AppSettings {
  const AppSettings({required this.locationMode, required this.shiftReminders, required this.announcementAlerts});

  final LocationMode locationMode;
  final bool shiftReminders;
  final bool announcementAlerts;

  AppSettings copyWith({LocationMode? locationMode, bool? shiftReminders, bool? announcementAlerts}) => AppSettings(
        locationMode: locationMode ?? this.locationMode,
        shiftReminders: shiftReminders ?? this.shiftReminders,
        announcementAlerts: announcementAlerts ?? this.announcementAlerts,
      );
}

/// Owns the signed-in officer's data and every action they can take.
class AppController extends ChangeNotifier {
  AppController({required this.repository, required this.prefs, this.location = const LocationService(), DateTime Function()? clock})
      : _clock = clock ?? DateTime.now,
        settings = AppSettings(
          locationMode: LocationMode.values.asNameMap()[prefs.getString('settings.locationMode')] ??
              (repository.isSample ? LocationMode.demoAtSite : LocationMode.device),
          shiftReminders: prefs.getBool('settings.shiftReminders') ?? true,
          announcementAlerts: prefs.getBool('settings.announcementAlerts') ?? true,
        );

  final OfficerRepository repository;
  final SharedPreferences prefs;
  final LocationService location;
  final DateTime Function() _clock;

  AuthState auth = AuthState.loading;
  OfficerSnapshot? _data;
  Object? loadError;
  AppSettings settings;

  /// Selected bottom-navigation tab.
  final tab = ValueNotifier<int>(0);

  DateTime get now => _clock();
  bool get isSample => repository.isSample;
  OfficerSnapshot get data => _data!;
  bool get hasData => _data != null;
  Officer get officer => data.officer;
  Company get company => data.company;
  /// The site with this id. Never fails: an officer with no site yet gets a "No site assigned" stand-in.
  Site siteOf(String id) => data.sites[id] ?? (data.sites.isNotEmpty ? data.sites.values.first : _noSite(id));

  static Site _noSite(String id) => Site(
        id: id,
        code: '',
        name: 'No site assigned',
        client: '',
        address: '',
        branch: '',
        latitude: 0,
        longitude: 0,
        radiusM: 150,
        contractNumber: '',
        accessNotes: 'Ask your supervisor to assign you to a site in CADRE.',
      );

  // ------------------------------------------------------------------ session

  Future<void> bootstrap() async {
    final session = await repository.restoreSession();
    if (session == null) {
      auth = AuthState.signedOut;
      notifyListeners();
      return;
    }
    await refresh();
    auth = AuthState.signedIn;
    notifyListeners();
  }

  Future<void> signIn(String employeeNumber, String pin) async {
    await repository.signIn(employeeNumber: employeeNumber, pin: pin);
    await refresh();
    tab.value = 0;
    auth = AuthState.signedIn;
    notifyListeners();
  }

  Future<void> signOut() async {
    await repository.signOut();
    _pending.clear();
    _data = null;
    auth = AuthState.signedOut;
    notifyListeners();
  }

  /// Clocks sent from this phone that CADRE hasn't finished processing yet, by shift id.
  /// They stay on screen until the server's copy arrives, so one tap is enough.
  final Map<String, (AttendanceRecord, DateTime)> _pending = {};

  void _keepPending() {
    final data = _data;
    if (data == null || _pending.isEmpty) return;
    final now = DateTime.now();
    _pending.removeWhere((shiftId, entry) {
      final (local, sentAt) = entry;
      // Give up after 15 minutes: CADRE turned it down or it never synced; the server's view wins.
      if (now.difference(sentAt) > const Duration(minutes: 15)) return true;
      final server = data.attendance.where((r) => r.shiftId == shiftId).firstOrNull;
      if (server == null) return false;
      return local.open || !server.open;
    });
    if (_pending.isEmpty) return;
    _data = OfficerSnapshot(
      company: data.company,
      officer: data.officer,
      sites: data.sites,
      shifts: data.shifts,
      attendance: [
        for (final (r, _) in _pending.values) r,
        for (final r in data.attendance)
          if (!_pending.containsKey(r.shiftId)) r,
      ],
      occurrences: data.occurrences,
      tasks: data.tasks,
      announcements: data.announcements,
    );
  }

  /// Checks back a few times while CADRE processes a clock, so the record turns from pending to confirmed.
  void _followUp() {
    for (final s in const [4, 10, 25]) {
      Future.delayed(Duration(seconds: s), () {
        if (auth == AuthState.signedIn && _pending.isNotEmpty) refresh();
      });
    }
  }

  Future<void> refresh() async {
    try {
      _data = await repository.load();
      _keepPending();
      loadError = null;
    } catch (e) {
      loadError = e;
    }
    notifyListeners();
  }

  // ------------------------------------------------------------------- shifts

  /// The officer's rostered shifts. Someone who isn't on a roster yet gets one unrostered shift at
  /// their home site, so every screen has a shift to show and they can still clock in (CADRE flags
  /// it for the supervisor). Without this every tab but Profile failed for officers with no roster.
  List<Shift> get shifts => data.shifts.isNotEmpty ? data.shifts : [_unrosteredShift()];

  Shift _unrosteredShift() {
    final open = openRecord;
    final t = now;
    // Starts a few minutes from now, so clock-in is open and the shift never shows as late.
    final start = open?.clockIn.at ?? DateTime(t.year, t.month, t.day, t.hour, t.minute).add(const Duration(minutes: 4));
    final day = '${start.year}-${start.month.toString().padLeft(2, '0')}-${start.day.toString().padLeft(2, '0')}';
    final siteId = open?.siteId ?? officer.homeSiteId;
    return Shift(
      id: open?.shiftId ?? 'unrostered|$siteId|$day',
      siteId: siteId,
      start: start,
      end: start.add(const Duration(hours: 12)),
      kind: start.hour >= 17 || start.hour < 5 ? ShiftKind.night : ShiftKind.day,
      post: 'Not on the roster yet',
      role: officer.jobTitle,
      supervisorName: '',
      supervisorPhone: company.controlRoomPhone,
      bookingReference: '',
      lineNumber: '',
      instructions: const ['You are not on a roster yet. You can still clock in at your home site; your supervisor will check it.'],
    );
  }

  /// The shift an open clock-in belongs to when it isn't on the roster (for example an unrostered clock-in).
  Shift _shiftForRecord(AttendanceRecord record) => Shift(
        id: record.shiftId,
        siteId: record.siteId,
        start: record.clockIn.at,
        end: record.clockIn.at.add(const Duration(hours: 12)),
        kind: record.clockIn.at.hour >= 17 || record.clockIn.at.hour < 5 ? ShiftKind.night : ShiftKind.day,
        post: 'Not on the roster',
        role: officer.jobTitle,
        supervisorName: '',
        supervisorPhone: company.controlRoomPhone,
        bookingReference: '',
        lineNumber: '',
        instructions: const [],
      );

  AttendanceRecord? recordFor(String shiftId) {
    for (final r in data.attendance) {
      if (r.shiftId == shiftId) return r;
    }
    return null;
  }

  AttendanceRecord? get openRecord {
    for (final r in data.attendance) {
      if (r.open) return r;
    }
    return null;
  }

  bool get onDuty => openRecord != null;

  ShiftPhase phaseOf(Shift s) {
    final record = recordFor(s.id);
    if (record != null) return record.open ? ShiftPhase.onDuty : ShiftPhase.completed;
    final t = now;
    if (t.isAfter(s.end)) return ShiftPhase.missed;
    if (t.isBefore(s.clockInOpensAt)) return ShiftPhase.upcoming;
    if (t.isAfter(s.start.add(const Duration(minutes: 5)))) return ShiftPhase.late;
    return ShiftPhase.clockInOpen;
  }

  /// The shift the officer should act on now: the one they are on duty for,
  /// otherwise the next one that has not been worked yet.
  Shift get focusShift {
    final open = openRecord;
    if (open != null) return shifts.firstWhere((s) => s.id == open.shiftId, orElse: () => _shiftForRecord(open));
    final t = now;
    return shifts.firstWhere((s) => s.end.isAfter(t) && recordFor(s.id) == null, orElse: () => shifts.last);
  }

  List<Shift> upcomingShifts({int? limit}) {
    final focus = focusShift;
    final t = now;
    final list = shifts.where((s) => s.start.isAfter(t) && s.id != focus.id).toList();
    return limit == null ? list : list.take(limit).toList();
  }

  List<Shift> get completedShifts {
    final t = now;
    return shifts.where((s) => recordFor(s.id)?.open == false || (s.end.isBefore(t) && recordFor(s.id) == null)).toList().reversed.toList();
  }

  List<Shift> shiftsOn(DateTime day) =>
      shifts.where((s) => s.start.year == day.year && s.start.month == day.month && s.start.day == day.day).toList();

  bool canClockIn(Shift s) {
    final t = now;
    // No site in CADRE yet (no home site and no roster): there is nowhere to clock in.
    if (!data.sites.containsKey(s.siteId)) return false;
    return openRecord == null && recordFor(s.id) == null && !t.isBefore(s.clockInOpensAt) && t.isBefore(s.end);
  }

  // --------------------------------------------------------------- attendance

  /// Newest clock-in first.
  List<AttendanceRecord> get attendance => [...data.attendance]..sort((a, b) => b.clockIn.at.compareTo(a.clockIn.at));

  Duration _sum(Iterable<AttendanceRecord> records, DateTime from) {
    final t = now;
    var total = Duration.zero;
    for (final r in records) {
      final end = r.clockOut?.at ?? t;
      if (!end.isAfter(from)) continue;
      final start = r.clockIn.at.isBefore(from) ? from : r.clockIn.at;
      total += end.difference(start);
    }
    return total;
  }

  Duration get hoursToday {
    final t = now;
    return _sum(attendance, DateTime(t.year, t.month, t.day));
  }

  DateTime get weekStart {
    final t = now;
    final today = DateTime(t.year, t.month, t.day);
    return today.subtract(Duration(days: today.weekday - DateTime.monday));
  }

  Duration get hoursThisWeek => _sum(attendance, weekStart);

  int get shiftsThisWeek => attendance.where((r) => !r.clockIn.at.isBefore(weekStart)).length;

  bool isLate(AttendanceRecord r) {
    final shift = shifts.where((s) => s.id == r.shiftId).firstOrNull;
    return shift != null && r.clockIn.at.isAfter(shift.start.add(const Duration(minutes: 5)));
  }

  Shift? shiftOf(AttendanceRecord r) => shifts.where((s) => s.id == r.shiftId).firstOrNull;

  Future<GeofenceCheck> verifyLocation(Site site) => location.check(site, settings.locationMode);

  FaceScan? _face(String? path) =>
      path == null ? null : FaceScan(capturedAt: now, livenessPassed: false, simulated: false, photoPath: path);

  Future<AttendanceRecord> clockIn(Shift shift, GeofenceCheck check, {String? reason, String? selfiePath}) async {
    final record = await repository.clockIn(shift: shift, event: check.toEvent(ClockType.clockIn, now, exceptionReason: reason, faceScan: _face(selfiePath)));
    _pending[record.shiftId] = (record, DateTime.now());
    await refresh();
    _followUp();
    return record;
  }

  Future<AttendanceRecord> clockOut(AttendanceRecord record, GeofenceCheck check, {String? reason, String? selfiePath}) async {
    final updated = await repository.clockOut(record: record, event: check.toEvent(ClockType.clockOut, now, exceptionReason: reason, faceScan: _face(selfiePath)));
    _pending[updated.shiftId] = (updated, DateTime.now());
    await refresh();
    _followUp();
    return updated;
  }

  // -------------------------------------------------------------- occurrences

  List<Occurrence> get occurrences => data.occurrences;

  Future<Occurrence> submitOccurrence(OccurrenceDraft draft) async {
    final entry = await repository.submitOccurrence(draft);
    await refresh();
    return entry;
  }

  // -------------------------------------------------------------------- tasks

  List<DutyTask> get tasks => data.tasks;

  List<DutyTask> get currentTasks {
    final id = focusShift.id;
    final open = openRecord?.shiftId;
    // Live tasks aren't tied to a shift: the open ones are current until they're done.
    return tasks.where((t) => t.shiftId == id || t.shiftId == open || (t.shiftId.isEmpty && t.status != TaskStatus.done)).toList()
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
  }

  List<DutyTask> get earlierTasks {
    final current = currentTasks.map((t) => t.id).toSet();
    return tasks.where((t) => !current.contains(t.id)).toList()..sort((a, b) => b.dueAt.compareTo(a.dueAt));
  }

  int get openTaskCount => currentTasks.where((t) => t.status != TaskStatus.done).length;

  DutyTask taskById(String id) => tasks.firstWhere((t) => t.id == id);

  Future<void> startTask(DutyTask task) async {
    await repository.saveTaskProgress(task.id, TaskProgress(status: TaskStatus.inProgress, startedAt: now));
    await refresh();
  }

  Future<void> completeTask(DutyTask task, {String? note, List<String> photos = const []}) async {
    await repository.saveTaskProgress(
      task.id,
      TaskProgress(status: TaskStatus.done, startedAt: task.startedAt ?? now, completedAt: now, completionNote: note, completionPhotos: photos),
    );
    await refresh();
  }

  Future<void> reopenTask(DutyTask task) async {
    await repository.saveTaskProgress(task.id, TaskProgress(status: TaskStatus.inProgress, startedAt: task.startedAt ?? now));
    await refresh();
  }

  // ------------------------------------------------------------ announcements

  List<Announcement> get announcements => [...data.announcements]..sort((a, b) => b.postedAt.compareTo(a.postedAt));

  int get unreadCount => data.announcements.where((a) => !a.read).length;

  Future<void> markRead(Iterable<String> ids) async {
    final set = ids.toSet();
    if (set.isEmpty) return;
    _data = OfficerSnapshot(
      company: data.company,
      officer: data.officer,
      sites: data.sites,
      shifts: data.shifts,
      attendance: data.attendance,
      occurrences: data.occurrences,
      tasks: data.tasks,
      announcements: [for (final a in data.announcements) set.contains(a.id) ? a.asRead() : a],
    );
    notifyListeners();
    await repository.markAnnouncementsRead(set);
  }

  Announcement? announcementForShift(String shiftId) => data.announcements.where((a) => a.shiftId == shiftId).firstOrNull;

  // ------------------------------------------------------------------ profile

  Future<void> saveContacts(List<EmergencyContact> contacts) async {
    await repository.saveEmergencyContacts(contacts);
    await refresh();
  }

  Future<void> updateSettings(AppSettings next) async {
    settings = next;
    notifyListeners();
    await prefs.setString('settings.locationMode', next.locationMode.name);
    await prefs.setBool('settings.shiftReminders', next.shiftReminders);
    await prefs.setBool('settings.announcementAlerts', next.announcementAlerts);
  }

  Future<void> resetSampleData() async {
    await repository.resetSampleData();
    await refresh();
  }

  @override
  void dispose() {
    tab.dispose();
    super.dispose();
  }
}

/// Makes the [AppController] available to the widget tree.
class AppScope extends InheritedNotifier<AppController> {
  const AppScope({super.key, required AppController controller, required super.child}) : super(notifier: controller);

  static AppController of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Reads the controller without rebuilding when it changes (for callbacks).
  static AppController read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
