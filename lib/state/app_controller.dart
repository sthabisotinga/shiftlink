import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models.dart';
import '../data/officer_repository.dart';
import '../services/face_scan_service.dart';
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
  AppController({required this.repository, required this.prefs, this.location = const LocationService(), this.faceScanner = const FaceScanService(), DateTime Function()? clock})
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
  final FaceScanService faceScanner;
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
  Site siteOf(String id) => data.sites[id]!;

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
    _data = null;
    auth = AuthState.signedOut;
    notifyListeners();
  }

  Future<void> refresh() async {
    try {
      _data = await repository.load();
      loadError = null;
    } catch (e) {
      loadError = e;
    }
    notifyListeners();
  }

  // ------------------------------------------------------------------- shifts

  List<Shift> get shifts => data.shifts;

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
    if (open != null) return shifts.firstWhere((s) => s.id == open.shiftId);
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
    return openRecord == null && recordFor(s.id) == null && !t.isBefore(s.clockInOpensAt) && t.isBefore(s.end);
  }

  // --------------------------------------------------------------- attendance

  List<AttendanceRecord> get attendance => data.attendance;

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

  Future<AttendanceRecord> clockIn(Shift shift, GeofenceCheck check, {required FaceScan face, String? reason}) async {
    final record = await repository.clockIn(shift: shift, event: check.toEvent(ClockType.clockIn, now, exceptionReason: reason, faceScan: face));
    await refresh();
    return record;
  }

  Future<AttendanceRecord> clockOut(AttendanceRecord record, GeofenceCheck check, {required FaceScan face, String? reason}) async {
    final updated = await repository.clockOut(record: record, event: check.toEvent(ClockType.clockOut, now, exceptionReason: reason, faceScan: face));
    await refresh();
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
    return tasks.where((t) => t.shiftId == id || t.shiftId == open).toList()..sort((a, b) => a.dueAt.compareTo(b.dueAt));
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
