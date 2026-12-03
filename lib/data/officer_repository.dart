import 'models.dart';

class SignInException implements Exception {
  const SignInException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The boundary between the officer app and the ShiftLink backend.
///
/// [SampleOfficerRepository] implements this with realistic on-device data.
/// A Firebase implementation replaces it without touching any screen: every
/// screen reads through `AppController`, which only talks to this interface.
abstract interface class OfficerRepository {
  /// True while the app runs on sample data rather than a live company.
  bool get isSample;

  /// Returns the signed-in employee number, if a session exists.
  Future<String?> restoreSession();

  Future<void> signIn({required String employeeNumber, required String pin});

  Future<void> signOut();

  Future<OfficerSnapshot> load();

  /// Records a clock-in. Live: this must go through the service-only
  /// attendance function after verifying the enrolled device credential.
  Future<AttendanceRecord> clockIn({required Shift shift, required ClockEvent event});

  Future<AttendanceRecord> clockOut({required AttendanceRecord record, required ClockEvent event});

  Future<Occurrence> submitOccurrence(OccurrenceDraft draft);

  Future<void> saveTaskProgress(String taskId, TaskProgress progress);

  Future<void> markAnnouncementsRead(Iterable<String> ids);

  Future<void> saveEmergencyContacts(List<EmergencyContact> contacts);

  /// The officer's published payslips, newest first.
  Future<List<Payslip>> payslips();

  /// The officer's missed-clock requests and the supervisor's answers, newest first.
  Future<List<ClockDispute>> clockDisputes();

  /// "I was on duty but missed my clock": goes to the supervisor in CADRE Timesheets.
  Future<void> reportMissedClock(MissedClockDraft draft);

  /// Clears everything recorded on this device (sample mode only).
  Future<void> resetSampleData();
}

enum MissedClock {
  clockIn('in', 'Clock in'),
  clockOut('out', 'Clock out'),
  both('both', 'Both');

  const MissedClock(this.code, this.label);
  final String code;
  final String label;

  static MissedClock from(String code) => values.firstWhere((m) => m.code == code, orElse: () => both);
}

/// Reasons an officer can give; the supervisor sees the reason and the explanation.
const missedClockReasons = ['Phone battery died', 'No signal or data', 'App problem', 'Forgot', 'Other'];

class MissedClockDraft {
  const MissedClockDraft({
    required this.missed,
    required this.siteId,
    required this.shiftRef,
    required this.claimedIn,
    required this.claimedOut,
    required this.reasonType,
    required this.reason,
  });
  final MissedClock missed;
  final String siteId;
  final String? shiftRef;
  final DateTime? claimedIn;
  final DateTime? claimedOut;
  final String reasonType;
  final String reason;
}

class ClockDispute {
  const ClockDispute({
    required this.id,
    required this.siteId,
    required this.missed,
    required this.claimedIn,
    required this.claimedOut,
    required this.reasonType,
    required this.reason,
    required this.status,
    required this.note,
    required this.createdAt,
  });
  final String id;
  final String siteId;
  final MissedClock missed;
  final DateTime? claimedIn;
  final DateTime? claimedOut;
  final String reasonType;
  final String reason;

  /// pending, approved or rejected.
  final String status;

  /// The supervisor's note, e.g. why it was rejected.
  final String note;
  final DateTime createdAt;
}

/// One month's payslip, published from CADRE Payroll; [url] opens the PDF.
class Payslip {
  const Payslip({required this.id, required this.from, required this.to, required this.net, required this.url});
  final String id;
  final DateTime from;
  final DateTime to;
  final double? net;
  final String url;
}
