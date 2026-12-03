// Domain models for the officer app.
//
// Field names follow the ShiftLink dashboard's Firebase tables
// (worksites, officer_allocations, attendance_events, shifts) so a live
// repository can map records one-to-one. See README.md for the mapping.

DateTime _date(Object? v) => DateTime.parse(v as String).toLocal();
DateTime? _dateOrNull(Object? v) => v == null ? null : _date(v);

class Company {
  const Company({
    required this.id,
    required this.name,
    required this.psiraNumber,
    required this.controlRoomPhone,
    required this.hrEmail,
    required this.hrPhone,
    required this.headOffice,
  });

  final String id;
  final String name;
  final String psiraNumber;
  final String controlRoomPhone;
  final String hrEmail;
  final String hrPhone;
  final String headOffice;
}

class EmergencyContact {
  const EmergencyContact({required this.id, required this.name, required this.relationship, required this.phone});

  final String id;
  final String name;
  final String relationship;
  final String phone;

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'relationship': relationship, 'phone': phone};
  factory EmergencyContact.fromJson(Map<String, Object?> j) =>
      EmergencyContact(id: j['id'] as String, name: j['name'] as String, relationship: j['relationship'] as String, phone: j['phone'] as String);
}

class Officer {
  const Officer({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.employeeNumber,
    required this.psiraGrade,
    required this.psiraNumber,
    required this.psiraExpiry,
    required this.jobTitle,
    required this.branch,
    required this.homeSiteId,
    required this.employmentStart,
    required this.phone,
    required this.email,
    required this.idNumberMasked,
    required this.address,
    required this.emergencyContacts,
  });

  final String id;
  final String firstName;
  final String lastName;
  final String employeeNumber;
  final String psiraGrade;
  final String psiraNumber;
  final DateTime psiraExpiry;
  final String jobTitle;
  final String branch;
  final String homeSiteId;
  final DateTime employmentStart;
  final String phone;
  final String email;
  final String idNumberMasked;
  final String address;
  final List<EmergencyContact> emergencyContacts;

  String get fullName => '$firstName $lastName';
  String get initials => '${firstName[0]}${lastName[0]}';

  Officer copyWith({List<EmergencyContact>? emergencyContacts}) => Officer(
        id: id,
        firstName: firstName,
        lastName: lastName,
        employeeNumber: employeeNumber,
        psiraGrade: psiraGrade,
        psiraNumber: psiraNumber,
        psiraExpiry: psiraExpiry,
        jobTitle: jobTitle,
        branch: branch,
        homeSiteId: homeSiteId,
        employmentStart: employmentStart,
        phone: phone,
        email: email,
        idNumberMasked: idNumberMasked,
        address: address,
        emergencyContacts: emergencyContacts ?? this.emergencyContacts,
      );
}

/// A client site (dashboard `worksites`) with its geofence.
class Site {
  const Site({
    required this.id,
    required this.code,
    required this.name,
    required this.client,
    required this.address,
    required this.branch,
    required this.latitude,
    required this.longitude,
    required this.radiusM,
    required this.contractNumber,
    required this.accessNotes,
  });

  final String id;

  /// Short code used in OB references, e.g. SAN for Sandton.
  final String code;
  final String name;
  final String client;
  final String address;
  final String branch;
  final double latitude;
  final double longitude;
  final double radiusM;
  final String contractNumber;
  final String accessNotes;
}

enum ShiftKind { day, night }

/// A scheduled officer allocation against a contract booking line.
class Shift {
  const Shift({
    required this.id,
    required this.siteId,
    required this.start,
    required this.end,
    required this.kind,
    required this.post,
    required this.role,
    required this.supervisorName,
    required this.supervisorPhone,
    required this.bookingReference,
    required this.lineNumber,
    required this.instructions,
    this.changeNote,
  });

  final String id;
  final String siteId;
  final DateTime start;
  final DateTime end;
  final ShiftKind kind;
  final String post;
  final String role;
  final String supervisorName;
  final String supervisorPhone;
  final String bookingReference;
  final String lineNumber;
  final List<String> instructions;

  /// Set when operations changed this allocation after it was first published.
  final String? changeNote;

  Duration get scheduled => end.difference(start);

  /// Officers may clock in from two hours before the shift until it ends.
  DateTime get clockInOpensAt => start.subtract(const Duration(hours: 2));
}

class GeoFix {
  const GeoFix({required this.latitude, required this.longitude, required this.accuracyM, required this.simulated});

  final double latitude;
  final double longitude;
  final double accuracyM;
  final bool simulated;
}

enum ClockType { clockIn, clockOut }

class ClockEvent {
  const ClockEvent({
    required this.type,
    required this.at,
    required this.latitude,
    required this.longitude,
    required this.accuracyM,
    required this.distanceM,
    required this.withinGeofence,
    required this.simulated,
    this.exceptionReason,
    this.faceScan,
  });

  final ClockType type;
  final DateTime at;
  final double latitude;
  final double longitude;
  final double accuracyM;
  final double distanceM;
  final bool withinGeofence;
  final bool simulated;

  /// Officer's explanation when clocking outside the site geofence.
  final String? exceptionReason;

  /// The face scan taken with this clock event, if any.
  final FaceScan? faceScan;

  Map<String, Object?> toJson() => {
        'type': type.name,
        'at': at.toUtc().toIso8601String(),
        'latitude': latitude,
        'longitude': longitude,
        'accuracyM': accuracyM,
        'distanceM': distanceM,
        'withinGeofence': withinGeofence,
        'simulated': simulated,
        'exceptionReason': exceptionReason,
        'faceScan': faceScan?.toJson(),
      };

  factory ClockEvent.fromJson(Map<String, Object?> j) => ClockEvent(
        type: ClockType.values.byName(j['type'] as String),
        at: _date(j['at']),
        latitude: (j['latitude'] as num).toDouble(),
        longitude: (j['longitude'] as num).toDouble(),
        accuracyM: (j['accuracyM'] as num).toDouble(),
        distanceM: (j['distanceM'] as num).toDouble(),
        withinGeofence: j['withinGeofence'] as bool,
        simulated: j['simulated'] as bool,
        exceptionReason: j['exceptionReason'] as String?,
        faceScan: j['faceScan'] == null ? null : FaceScan.fromJson((j['faceScan'] as Map).cast()),
      );
}

/// A face scan taken on the phone when the officer clocks in or out.
///
/// The phone only checks that a real, live face is in front of the camera
/// (one face, centred, and a blink). It does not decide who the person is:
/// the photo is attached to the clock event so the backend can match it
/// against the officer's enrolled photo and a supervisor can review it.
class FaceScan {
  const FaceScan({required this.capturedAt, required this.livenessPassed, required this.simulated, this.photoPath});

  final DateTime capturedAt;

  /// Local file path of the photo (live: the Storage object path). Null for
  /// sample scans, which have no photo.
  final String? photoPath;

  /// The officer blinked on camera, so this was not a still photo.
  final bool livenessPassed;

  /// Sample scan on a device without a camera. Never counts as verified.
  final bool simulated;

  Map<String, Object?> toJson() => {
        'capturedAt': capturedAt.toUtc().toIso8601String(),
        'photoPath': photoPath,
        'livenessPassed': livenessPassed,
        'simulated': simulated,
      };

  factory FaceScan.fromJson(Map<String, Object?> j) => FaceScan(
        capturedAt: _date(j['capturedAt']),
        photoPath: j['photoPath'] as String?,
        livenessPassed: j['livenessPassed'] as bool,
        simulated: j['simulated'] as bool,
      );
}

enum ReviewStatus { approved, pending, flagged }

/// One worked shift: the clock-in and (once finished) clock-out for an allocation.
class AttendanceRecord {
  const AttendanceRecord({required this.id, required this.shiftId, required this.siteId, required this.clockIn, this.clockOut, required this.review});

  final String id;
  final String shiftId;
  final String siteId;
  final ClockEvent clockIn;
  final ClockEvent? clockOut;
  final ReviewStatus review;

  bool get open => clockOut == null;

  Duration workedAt(DateTime now) => (clockOut?.at ?? now).difference(clockIn.at);

  bool get hasGeofenceException => !clockIn.withinGeofence || (clockOut != null && !clockOut!.withinGeofence);

  AttendanceRecord copyWith({ClockEvent? clockOut, ReviewStatus? review}) =>
      AttendanceRecord(id: id, shiftId: shiftId, siteId: siteId, clockIn: clockIn, clockOut: clockOut ?? this.clockOut, review: review ?? this.review);

  Map<String, Object?> toJson() => {
        'id': id,
        'shiftId': shiftId,
        'siteId': siteId,
        'clockIn': clockIn.toJson(),
        'clockOut': clockOut?.toJson(),
        'review': review.name,
      };

  factory AttendanceRecord.fromJson(Map<String, Object?> j) => AttendanceRecord(
        id: j['id'] as String,
        shiftId: j['shiftId'] as String,
        siteId: j['siteId'] as String,
        clockIn: ClockEvent.fromJson((j['clockIn'] as Map).cast()),
        clockOut: j['clockOut'] == null ? null : ClockEvent.fromJson((j['clockOut'] as Map).cast()),
        review: ReviewStatus.values.byName(j['review'] as String),
      );
}

enum OccurrenceType {
  incident('Incident'),
  routine('Routine entry'),
  patrol('Patrol'),
  visitor('Visitor / vehicle'),
  hazard('Safety hazard'),
  alarm('Alarm activation'),
  handover('Shift handover');

  const OccurrenceType(this.label);
  final String label;
}

enum Severity {
  low('Low'),
  medium('Medium'),
  high('High');

  const Severity(this.label);
  final String label;
}

enum OccurrenceStatus { submitted, acknowledged }

/// An entry in the Digital Occurrence Book (OB).
class Occurrence {
  const Occurrence({
    required this.id,
    required this.reference,
    required this.type,
    required this.severity,
    required this.title,
    required this.description,
    required this.occurredAt,
    required this.submittedAt,
    required this.siteId,
    required this.location,
    required this.peopleInvolved,
    required this.actionTaken,
    required this.policeReference,
    required this.photoPaths,
    required this.status,
    required this.acknowledgedBy,
    required this.createdOnDevice,
  });

  final String id;
  final String reference;
  final OccurrenceType type;
  final Severity? severity;
  final String title;
  final String description;
  final DateTime occurredAt;
  final DateTime submittedAt;
  final String siteId;
  final String location;
  final String peopleInvolved;
  final String actionTaken;
  final String policeReference;
  final List<String> photoPaths;
  final OccurrenceStatus status;
  final String? acknowledgedBy;

  /// True for entries written in this app (as opposed to seeded history).
  final bool createdOnDevice;

  Map<String, Object?> toJson() => {
        'id': id,
        'reference': reference,
        'type': type.name,
        'severity': severity?.name,
        'title': title,
        'description': description,
        'occurredAt': occurredAt.toUtc().toIso8601String(),
        'submittedAt': submittedAt.toUtc().toIso8601String(),
        'siteId': siteId,
        'location': location,
        'peopleInvolved': peopleInvolved,
        'actionTaken': actionTaken,
        'policeReference': policeReference,
        'photoPaths': photoPaths,
        'status': status.name,
        'acknowledgedBy': acknowledgedBy,
        'createdOnDevice': createdOnDevice,
      };

  factory Occurrence.fromJson(Map<String, Object?> j) => Occurrence(
        id: j['id'] as String,
        reference: j['reference'] as String,
        type: OccurrenceType.values.byName(j['type'] as String),
        severity: j['severity'] == null ? null : Severity.values.byName(j['severity'] as String),
        title: j['title'] as String,
        description: j['description'] as String,
        occurredAt: _date(j['occurredAt']),
        submittedAt: _date(j['submittedAt']),
        siteId: j['siteId'] as String,
        location: j['location'] as String,
        peopleInvolved: j['peopleInvolved'] as String,
        actionTaken: j['actionTaken'] as String,
        policeReference: j['policeReference'] as String,
        photoPaths: (j['photoPaths'] as List).cast<String>(),
        status: OccurrenceStatus.values.byName(j['status'] as String),
        acknowledgedBy: j['acknowledgedBy'] as String?,
        createdOnDevice: j['createdOnDevice'] as bool,
      );
}

class OccurrenceDraft {
  const OccurrenceDraft({
    required this.type,
    required this.severity,
    required this.title,
    required this.description,
    required this.occurredAt,
    required this.siteId,
    required this.location,
    required this.peopleInvolved,
    required this.actionTaken,
    required this.policeReference,
    required this.photoPaths,
  });

  final OccurrenceType type;
  final Severity? severity;
  final String title;
  final String description;
  final DateTime occurredAt;
  final String siteId;
  final String location;
  final String peopleInvolved;
  final String actionTaken;
  final String policeReference;
  final List<String> photoPaths;
}

enum TaskStatus {
  todo('To do'),
  inProgress('In progress'),
  done('Completed');

  const TaskStatus(this.label);
  final String label;
}

enum TaskCategory {
  patrol('Patrol'),
  inspection('Inspection'),
  access('Access control'),
  report('Reporting');

  const TaskCategory(this.label);
  final String label;
}

class DutyTask {
  const DutyTask({
    required this.id,
    required this.shiftId,
    required this.siteId,
    required this.title,
    required this.summary,
    required this.steps,
    required this.category,
    required this.dueAt,
    required this.highPriority,
    required this.requiresReport,
    required this.assignedBy,
    required this.status,
    this.startedAt,
    this.completedAt,
    this.completionNote,
    this.completionPhotos = const [],
  });

  final String id;
  final String shiftId;
  final String siteId;
  final String title;
  final String summary;
  final List<String> steps;
  final TaskCategory category;
  final DateTime dueAt;
  final bool highPriority;
  final bool requiresReport;
  final String assignedBy;
  final TaskStatus status;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final String? completionNote;
  final List<String> completionPhotos;

  bool overdueAt(DateTime now) => status != TaskStatus.done && now.isAfter(dueAt);

  DutyTask withProgress(TaskProgress p) => DutyTask(
        id: id,
        shiftId: shiftId,
        siteId: siteId,
        title: title,
        summary: summary,
        steps: steps,
        category: category,
        dueAt: dueAt,
        highPriority: highPriority,
        requiresReport: requiresReport,
        assignedBy: assignedBy,
        status: p.status,
        startedAt: p.startedAt,
        completedAt: p.completedAt,
        completionNote: p.completionNote,
        completionPhotos: p.completionPhotos,
      );
}

/// The officer-owned part of a task, stored separately from the assignment.
class TaskProgress {
  const TaskProgress({required this.status, this.startedAt, this.completedAt, this.completionNote, this.completionPhotos = const []});

  final TaskStatus status;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final String? completionNote;
  final List<String> completionPhotos;

  Map<String, Object?> toJson() => {
        'status': status.name,
        'startedAt': startedAt?.toUtc().toIso8601String(),
        'completedAt': completedAt?.toUtc().toIso8601String(),
        'completionNote': completionNote,
        'completionPhotos': completionPhotos,
      };

  factory TaskProgress.fromJson(Map<String, Object?> j) => TaskProgress(
        status: TaskStatus.values.byName(j['status'] as String),
        startedAt: _dateOrNull(j['startedAt']),
        completedAt: _dateOrNull(j['completedAt']),
        completionNote: j['completionNote'] as String?,
        completionPhotos: ((j['completionPhotos'] as List?) ?? const []).cast<String>(),
      );
}

enum AnnouncementCategory {
  shiftChange('Shift change'),
  operations('Operations'),
  safety('Safety'),
  company('Company');

  const AnnouncementCategory(this.label);
  final String label;
}

class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.postedAt,
    required this.author,
    required this.important,
    required this.read,
    this.shiftId,
  });

  final String id;
  final String title;
  final String body;
  final AnnouncementCategory category;
  final DateTime postedAt;
  final String author;
  final bool important;
  final bool read;
  final String? shiftId;

  Announcement asRead() =>
      Announcement(id: id, title: title, body: body, category: category, postedAt: postedAt, author: author, important: important, read: true, shiftId: shiftId);
}

/// Everything the officer app shows for the signed-in officer.
class OfficerSnapshot {
  const OfficerSnapshot({
    required this.company,
    required this.officer,
    required this.sites,
    required this.shifts,
    required this.attendance,
    required this.occurrences,
    required this.tasks,
    required this.announcements,
  });

  final Company company;
  final Officer officer;
  final Map<String, Site> sites;
  final List<Shift> shifts;
  final List<AttendanceRecord> attendance;
  final List<Occurrence> occurrences;
  final List<DutyTask> tasks;
  final List<Announcement> announcements;
}
