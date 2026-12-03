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

  /// Clears everything recorded on this device (sample mode only).
  Future<void> resetSampleData();
}
