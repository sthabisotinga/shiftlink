/// The records the site app reads and writes. See CADRE's docs/attendance-app.md.
library;

/// The signed-in site phone (users/{uid}).
class SitePhone {
  const SitePhone({required this.uid, required this.companyId, required this.worksiteId, required this.siteName});
  final String uid;
  final String companyId;
  final String worksiteId;
  final String siteName;
}

/// One fingerprint that belongs on this site's scanner (site_fingerprints/{site}/officers/{id}).
class SiteFingerprint {
  const SiteFingerprint({
    required this.fingerprintId,
    required this.employeeId,
    required this.employeeName,
    required this.employeeNumber,
    required this.finger,
    required this.template,
    required this.templateHash,
    required this.slot,
  });

  factory SiteFingerprint.fromMap(String id, Map map) => SiteFingerprint(
        fingerprintId: (map['fingerprint_id'] ?? id).toString(),
        employeeId: (map['employee_id'] ?? '').toString(),
        employeeName: (map['employee_name'] ?? 'Officer').toString(),
        employeeNumber: map['employee_number']?.toString(),
        finger: (map['finger'] ?? 'right_index').toString(),
        template: (map['template'] ?? '').toString(),
        templateHash: (map['template_hash'] ?? '').toString(),
        slot: (map['slot'] as num?)?.toInt() ?? -1,
      );

  final String fingerprintId;
  final String employeeId;
  final String employeeName;
  final String? employeeNumber;
  final String finger;
  final String template;
  final String templateHash;
  final int slot;
}

/// "Enrol this officer here", made in CADRE (fingerprint_requests/{id}).
class EnrolRequest {
  const EnrolRequest({required this.id, required this.employeeId, required this.employeeName, required this.finger, required this.createdAt});

  factory EnrolRequest.fromMap(String id, Map map) => EnrolRequest(
        id: (map['id'] ?? id).toString(),
        employeeId: (map['employee_id'] ?? '').toString(),
        employeeName: (map['employee_name'] ?? 'Officer').toString(),
        finger: (map['finger'] ?? 'right_index').toString(),
        createdAt: DateTime.tryParse((map['created_at'] ?? '').toString()),
      );

  final String id;
  final String employeeId;
  final String employeeName;
  final String finger;
  final DateTime? createdAt;
}

enum ScanStatus { sending, processing, accepted, rejected }

/// A scan this phone made, and what CADRE said about it (attendance_inbox/{id}).
class ScanResult {
  const ScanResult({
    required this.id,
    required this.occurredAt,
    required this.status,
    this.employeeName,
    this.action,
    this.reason,
    this.flags = const [],
    this.offline = false,
  });

  factory ScanResult.fromMap(String id, Map map) {
    final status = switch ((map['status'] ?? 'new').toString()) {
      'accepted' => ScanStatus.accepted,
      'rejected' => ScanStatus.rejected,
      'processing' => ScanStatus.processing,
      _ => ScanStatus.sending,
    };
    return ScanResult(
      id: id,
      occurredAt: DateTime.tryParse((map['occurred_at'] ?? '').toString())?.toLocal() ?? DateTime.now(),
      status: status,
      employeeName: map['employee_name']?.toString() ?? map['local_name']?.toString(),
      action: map['action']?.toString(),
      reason: map['reason']?.toString(),
      flags: [for (final f in (map['flags'] is List ? map['flags'] as List : (map['flags'] is Map ? (map['flags'] as Map).values : const []))) f.toString()],
      offline: map['recorded_offline'] == true,
    );
  }

  final String id;
  final DateTime occurredAt;
  final ScanStatus status;
  final String? employeeName;
  final String? action;
  final String? reason;
  final List<String> flags;
  final bool offline;

  bool get clockIn => action == 'clock_in';
}

const fingers = {
  'right_index': 'Right index',
  'right_thumb': 'Right thumb',
  'right_middle': 'Right middle',
  'left_index': 'Left index',
  'left_thumb': 'Left thumb',
  'left_middle': 'Left middle',
};

String fingerName(String id) => fingers[id] ?? 'Finger';

/// Flags CADRE puts on a shift for a supervisor, in plain words.
const flagLabels = {
  'offline_provisional': 'Recorded offline',
  'outside_geofence': 'Outside the site',
  'gps_unavailable': 'No location',
  'gps_uncertain': 'Location uncertain',
  'missing_allocation': 'Not booked here',
  'grade_mismatch': 'Grade below the post',
  'leave_conflict': 'On leave today',
  'different_clockout_site': 'Clocked in at another site',
};
