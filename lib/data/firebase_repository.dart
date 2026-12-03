import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'officer_repository.dart';

/// ShiftLink on CADRE's live data (Firebase project shiftlink-f0380).
///
/// - Sign-in: employee number + PIN (numbers are unique across CADRE). Logins are made in
///   CADRE on the officer's page; the Firebase account is `<number>@officers.cadre.invalid`
///   with password `CADRE-<pin>`.
/// - Clock-ins and clock-outs are written to `companies/<c>/attendance_inbox` in the Realtime
///   Database, so they queue on the phone when there's no signal. CADRE's server turns them into
///   shifts and writes the result back.
/// - Everything else (profile, shifts, tasks, occurrences, announcements) goes through CADRE's
///   server at `/api/officer/...`, which only ever returns the signed-in officer's own data.
class FirebaseOfficerRepository implements OfficerRepository {
  FirebaseOfficerRepository(this._prefs);

  final SharedPreferences _prefs;
  static const _kNumber = 'cadre.employeeNumber';
  static const _api = String.fromEnvironment('CADRE_API', defaultValue: 'https://shiftlink-f0380.web.app/api/officer');

  String? _companyId;
  String? _employeeId;

  @override
  bool get isSample => false;

  static String _slug(String v) => v.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');

  @override
  Future<String?> restoreSession() async {
    final user = FirebaseAuth.instance.currentUser ?? await FirebaseAuth.instance.authStateChanges().first;
    if (user == null) return null;
    await _loadProfile(user.uid);
    return _prefs.getString(_kNumber);
  }

  @override
  Future<void> signIn({required String employeeNumber, required String pin}) async {
    // Employee numbers are unique across CADRE, so the number and PIN are enough.
    final number = employeeNumber.trim();
    if (number.isEmpty) throw const SignInException('Enter your employee number.');
    try {
      final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: '${_slug(number)}@officers.cadre.invalid',
        password: 'CADRE-$pin',
      );
      await _loadProfile(cred.user!.uid);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-disabled') throw const SignInException('Your app login has been turned off. Speak to your supervisor.');
      if (e.code == 'network-request-failed') rethrow;
      throw const SignInException('That employee number and PIN do not match. Check both and try again.');
    }
    await _prefs.setString(_kNumber, number);
  }

  Future<void> _loadProfile(String uid) async {
    final snap = await FirebaseDatabase.instance.ref('users/$uid').get();
    final p = (snap.value as Map?)?.cast<String, Object?>() ?? {};
    if (p['role'] != 'employee' || p['employeeId'] == null) {
      await FirebaseAuth.instance.signOut();
      throw const SignInException('This login isn\'t an officer login. Ask your supervisor for one.');
    }
    _companyId = p['companyId'] as String?;
    _employeeId = p['employeeId'] as String?;
  }

  @override
  Future<void> signOut() async {
    await FirebaseAuth.instance.signOut();
    _companyId = null;
    _employeeId = null;
    await _prefs.remove(_kNumber);
  }

  /// POSTs to CADRE's officer API with the sign-in token.
  Future<Map<String, Object?>> _call(String path, [Map<String, Object?> body = const {}]) async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw const SignInException('Your sign-in has expired. Sign in again.');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.postUrl(Uri.parse('$_api/$path'));
      req.headers.contentType = ContentType.json;
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      req.add(utf8.encode(jsonEncode(body)));
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      final json = (jsonDecode(text) as Map).cast<String, Object?>();
      if (json['ok'] != true) throw Exception(json['error'] ?? 'CADRE could not do that.');
      return json;
    } finally {
      client.close();
    }
  }

  @override
  Future<OfficerSnapshot> load() async {
    final j = await _call('snapshot');
    final c = (j['company'] as Map).cast<String, Object?>();
    final o = (j['officer'] as Map).cast<String, Object?>();
    final read = ((j['readAnnouncements'] as List?) ?? const []).cast<String>().toSet();
    return OfficerSnapshot(
      company: Company(
        id: c['id'] as String,
        name: c['name'] as String,
        psiraNumber: c['psiraNumber'] as String? ?? '',
        controlRoomPhone: c['controlRoomPhone'] as String? ?? '',
        hrEmail: c['hrEmail'] as String? ?? '',
        hrPhone: c['hrPhone'] as String? ?? '',
        headOffice: c['headOffice'] as String? ?? '',
      ),
      officer: Officer(
        id: o['id'] as String,
        firstName: o['firstName'] as String? ?? '',
        lastName: o['lastName'] as String? ?? '',
        employeeNumber: o['employeeNumber'] as String? ?? '',
        psiraGrade: o['psiraGrade'] as String? ?? '',
        psiraNumber: o['psiraNumber'] as String? ?? '',
        psiraExpiry: _date(o['psiraExpiry']) ?? DateTime(2100),
        jobTitle: o['jobTitle'] as String? ?? 'Security officer',
        branch: o['branch'] as String? ?? '',
        homeSiteId: o['homeSiteId'] as String? ?? '',
        employmentStart: _date(o['employmentStart']) ?? DateTime(2000),
        phone: o['phone'] as String? ?? '',
        email: o['email'] as String? ?? '',
        idNumberMasked: o['idNumberMasked'] as String? ?? '',
        address: o['address'] as String? ?? '',
        emergencyContacts: _list(o['emergencyContacts']).map(EmergencyContact.fromJson).toList(),
      ),
      sites: {
        for (final s in _list(j['sites']))
          s['id'] as String: Site(
            id: s['id'] as String,
            code: s['code'] as String? ?? '',
            name: s['name'] as String? ?? 'Site',
            client: s['client'] as String? ?? '',
            address: s['address'] as String? ?? '',
            branch: s['branch'] as String? ?? '',
            latitude: (s['latitude'] as num?)?.toDouble() ?? 0,
            longitude: (s['longitude'] as num?)?.toDouble() ?? 0,
            radiusM: (s['radiusM'] as num?)?.toDouble() ?? 150,
            contractNumber: s['contractNumber'] as String? ?? '',
            accessNotes: s['accessNotes'] as String? ?? '',
          ),
      },
      shifts: [
        for (final s in _list(j['shifts']))
          Shift(
            id: s['id'] as String,
            siteId: s['siteId'] as String,
            start: _date(s['start'])!,
            end: _date(s['end'])!,
            kind: s['kind'] == 'night' ? ShiftKind.night : ShiftKind.day,
            post: s['post'] as String? ?? '',
            role: s['role'] as String? ?? 'Security officer',
            supervisorName: s['supervisorName'] as String? ?? '',
            supervisorPhone: s['supervisorPhone'] as String? ?? '',
            bookingReference: s['bookingReference'] as String? ?? '',
            lineNumber: s['lineNumber'] as String? ?? '',
            instructions: ((s['instructions'] as List?) ?? const []).cast<String>(),
            changeNote: s['changeNote'] as String?,
          ),
      ],
      attendance: _list(j['attendance']).map(AttendanceRecord.fromJson).toList(),
      occurrences: _list(j['occurrences']).map(Occurrence.fromJson).toList(),
      tasks: [
        for (final t in _list(j['tasks']))
          DutyTask(
            id: t['id'] as String,
            shiftId: t['shiftId'] as String? ?? '',
            siteId: t['siteId'] as String? ?? '',
            title: t['title'] as String? ?? 'Task',
            summary: t['summary'] as String? ?? '',
            steps: ((t['steps'] as List?) ?? const []).cast<String>(),
            category: TaskCategory.values.asNameMap()[t['category']] ?? TaskCategory.report,
            dueAt: _date(t['dueAt']) ?? DateTime.now(),
            highPriority: t['highPriority'] == true,
            requiresReport: t['requiresReport'] == true,
            assignedBy: t['assignedBy'] as String? ?? 'Control room',
            status: TaskStatus.todo,
          ).withProgress(TaskProgress.fromJson((t['progress'] as Map).cast())),
      ],
      announcements: [
        for (final a in _list(j['announcements']))
          Announcement(
            id: a['id'] as String,
            title: a['title'] as String? ?? '',
            body: a['body'] as String? ?? '',
            category: AnnouncementCategory.values.asNameMap()[a['category']] ?? AnnouncementCategory.operations,
            postedAt: _date(a['postedAt']) ?? DateTime.now(),
            author: a['author'] as String? ?? 'Control room',
            important: a['important'] == true,
            read: read.contains(a['id']),
            shiftId: a['shiftId'] as String?,
          ),
      ],
    );
  }

  static List<Map<String, Object?>> _list(Object? v) => ((v as List?) ?? const []).map((e) => (e as Map).cast<String, Object?>()).toList();
  static DateTime? _date(Object? v) => v is String && v.isNotEmpty ? DateTime.parse(v).toLocal() : null;

  static String _uuid() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  /// Writes one clock record to the inbox. Firebase keeps it on the phone until it reaches CADRE.
  Future<void> _writeClock({required String id, required String siteId, required String shiftId, required ClockEvent event, required bool offline}) async {
    final companyId = _companyId, employeeId = _employeeId;
    if (companyId == null || employeeId == null) throw const SignInException('Sign in again.');
    // The selfie goes up first (when there's signal), so the record can point at it.
    String? selfiePath;
    final photo = event.faceScan?.photoPath;
    if (photo != null && !offline) {
      try {
        final j = await _call('selfie', {'eventId': id, 'photo': base64Encode(await File(photo).readAsBytes())})
            .timeout(const Duration(seconds: 20));
        selfiePath = j['path'] as String?;
      } catch (_) {
        // Clock anyway; CADRE flags the record as "No selfie" for a manager to check.
      }
    }
    final write = FirebaseDatabase.instance.ref('companies/$companyId/attendance_inbox/$id').set({
      'id': id,
      'client_event_id': id,
      'company_id': companyId,
      'employee_id': employeeId,
      'worksite_id': siteId,
      'shift_ref': shiftId,
      'action': event.type == ClockType.clockIn ? 'clock_in' : 'clock_out',
      'occurred_at': event.at.toUtc().toIso8601String(),
      'latitude': event.simulated ? null : event.latitude,
      'longitude': event.simulated ? null : event.longitude,
      'accuracy_m': event.simulated ? null : event.accuracyM,
      'exception_reason': event.exceptionReason,
      'selfie_path': selfiePath,
      'recorded_offline': offline,
      'status': 'new',
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
    // Don't wait for the server when there's no signal: the write is already queued on the phone.
    await write.timeout(const Duration(seconds: 6), onTimeout: () {});
  }

  Future<bool> _online() async {
    try {
      final r = await InternetAddress.lookup('shiftlink-f0380.web.app').timeout(const Duration(seconds: 3));
      return r.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<AttendanceRecord> clockIn({required Shift shift, required ClockEvent event}) async {
    final id = _uuid();
    await _writeClock(id: id, siteId: shift.siteId, shiftId: shift.id, event: event, offline: !await _online());
    return AttendanceRecord(id: id, shiftId: shift.id, siteId: shift.siteId, clockIn: event, review: ReviewStatus.pending);
  }

  @override
  Future<AttendanceRecord> clockOut({required AttendanceRecord record, required ClockEvent event}) async {
    await _writeClock(id: _uuid(), siteId: record.siteId, shiftId: record.shiftId, event: event, offline: !await _online());
    return record.copyWith(clockOut: event, review: ReviewStatus.pending);
  }

  @override
  Future<Occurrence> submitOccurrence(OccurrenceDraft draft) async {
    // Photos go with the report, so the control room sees them in CADRE.
    final photos = <String>[];
    for (final path in draft.photoPaths.take(5)) {
      try {
        photos.add(base64Encode(await File(path).readAsBytes()));
      } catch (_) {
        // A photo that was deleted from the phone is left out.
      }
    }
    final j = await _call('occurrence', {
      'photos': photos,
      'type': draft.type.name,
      'severity': draft.severity?.name,
      'title': draft.title,
      'description': draft.description,
      'occurredAt': draft.occurredAt.toUtc().toIso8601String(),
      'siteId': draft.siteId,
      'location': draft.location,
      'peopleInvolved': draft.peopleInvolved,
      'actionTaken': draft.actionTaken,
      'policeReference': draft.policeReference,
    });
    return Occurrence.fromJson((j['occurrence'] as Map).cast());
  }

  @override
  Future<void> saveTaskProgress(String taskId, TaskProgress progress) async {
    await _call('task', {'taskId': taskId, 'progress': progress.toJson()});
  }

  @override
  Future<void> markAnnouncementsRead(Iterable<String> ids) async {
    await _call('announcements-read', {'ids': ids.toList()});
  }

  @override
  Future<void> saveEmergencyContacts(List<EmergencyContact> contacts) async {
    await _call('contacts', {'contacts': contacts.map((c) => c.toJson()).toList()});
  }

  @override
  Future<List<Payslip>> payslips() async {
    final j = await _call('payslips');
    return [
      for (final p in _list(j['payslips']))
        Payslip(
          id: p['id'] as String,
          from: DateTime.parse(p['from'] as String),
          to: DateTime.parse(p['to'] as String),
          net: (p['net'] as num?)?.toDouble(),
          url: p['url'] as String,
        ),
    ];
  }

  @override
  Future<List<ClockDispute>> clockDisputes() async {
    final j = await _call('clock-disputes');
    DateTime? at(Object? v) => v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toLocal() : null;
    return [
      for (final d in _list(j['disputes']))
        ClockDispute(
          id: d['id'] as String,
          siteId: (d['siteId'] as String?) ?? '',
          missed: MissedClock.from((d['missed'] as String?) ?? 'both'),
          claimedIn: at(d['claimedIn']),
          claimedOut: at(d['claimedOut']),
          reasonType: (d['reasonType'] as String?) ?? '',
          reason: (d['reason'] as String?) ?? '',
          status: (d['status'] as String?) ?? 'pending',
          note: (d['note'] as String?) ?? '',
          createdAt: at(d['createdAt']) ?? DateTime.now(),
        ),
    ];
  }

  @override
  Future<void> reportMissedClock(MissedClockDraft draft) async {
    await _call('clock-dispute', {
      'missed': draft.missed.code,
      'siteId': draft.siteId,
      'shiftRef': draft.shiftRef,
      'claimedIn': draft.claimedIn?.toUtc().toIso8601String(),
      'claimedOut': draft.claimedOut?.toUtc().toIso8601String(),
      'reasonType': draft.reasonType,
      'reason': draft.reason,
    });
  }

  @override
  Future<void> resetSampleData() async {}
}
