import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:usb_serial/usb_serial.dart';

import '../data/models.dart';
import '../scanner/r30x.dart';
import '../scanner/sensor.dart';
import '../scanner/simulated_sensor.dart';

const appVersion = '1.0.0';

/// Use the pretend scanner: `--dart-define=SIMULATED_SCANNER=true`.
const simulatedScanner = bool.fromEnvironment('SIMULATED_SCANNER');

enum AuthState { loading, signedOut, signedIn }

enum ScannerState { none, connecting, ready, failed }

/// What the big panel on the Clock screen shows.
class ClockBanner {
  const ClockBanner(this.kind, this.title, [this.detail]);
  final BannerKind kind;
  final String title;
  final String? detail;
}

enum BannerKind { ready, reading, sending, clockedIn, clockedOut, rejected, unknown, offline }

enum EnrolStep { place1, lift1, place2, lift2, place3, sending, done, failed }

/// The site phone: who it is, the scanner plugged into it, the site's fingerprint list (copied
/// onto the scanner), the scan loop that clocks officers in and out, and enrolment.
class SiteController extends ChangeNotifier {
  SiteController(this._prefs);

  final SharedPreferences _prefs;
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseDatabase.instance;

  AuthState auth = AuthState.loading;
  SitePhone? phone;
  String? signInError;
  bool online = false;

  FingerprintSensor? sensor;
  ScannerState scanner = ScannerState.none;
  String? scannerError;
  int onScanner = 0;
  bool syncing = false;

  Map<String, SiteFingerprint> siteList = {};
  List<EnrolRequest> requests = [];
  List<ScanResult> today = [];
  int pendingScans = 0;
  ClockBanner banner = const ClockBanner(BannerKind.ready, 'Place your finger on the scanner');
  bool enrolling = false;

  /// Which template each scanner slot holds (slot -> template hash), as this phone wrote them.
  Map<int, String> _slots = {};
  final _subs = <StreamSubscription<dynamic>>[];
  Timer? _heartbeat;
  Timer? _bannerReset;
  bool _looping = false;
  bool _syncAgain = false;
  Position? _position;
  final _recent = <String, DateTime>{};

  SimulatedSensor? get simulated => sensor is SimulatedSensor ? sensor as SimulatedSensor : null;

  /* ---------------------------------------------------------------- sign in */

  Future<void> start() async {
    _subs.add(_auth.authStateChanges().listen((user) => user == null ? _signedOut() : _signedIn(user)));
    _subs.add(_db.ref('.info/connected').onValue.listen((e) {
      online = e.snapshot.value == true;
      if (online && banner.kind == BannerKind.offline) _setBanner(const ClockBanner(BannerKind.ready, 'Place your finger on the scanner'));
      notifyListeners();
    }));
    if (!simulatedScanner) {
      UsbSerial.usbEventStream?.listen((event) {
        if (event.event == UsbEvent.ACTION_USB_ATTACHED) unawaited(connectScanner());
        if (event.event == UsbEvent.ACTION_USB_DETACHED) unawaited(_dropScanner('The scanner was unplugged.'));
      });
    }
  }

  Future<void> signIn(String email, String password) async {
    signInError = null;
    notifyListeners();
    try {
      await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
    } on FirebaseAuthException catch (e) {
      signInError = switch (e.code) {
        'invalid-credential' || 'wrong-password' || 'user-not-found' || 'invalid-email' => "That sign-in name and password don't match. Copy them again from CADRE (Sites → Site phone).",
        'user-disabled' => 'This phone was turned off in CADRE. Ask your manager for a new password.',
        'network-request-failed' => 'No signal. Connect to the internet to sign in.',
        _ => "Couldn't sign in (${e.code}).",
      };
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    await _dropScanner(null);
    await _auth.signOut();
  }

  Future<void> _signedIn(User user) async {
    try {
      final snap = await _db.ref('users/${user.uid}').get();
      final p = snap.value is Map ? snap.value as Map : const {};
      if (p['role'] != 'site_device' || p['worksiteId'] == null) {
        signInError = "That login isn't a site phone. Use the one from CADRE: Sites → Set up site phone.";
        await _auth.signOut();
        return;
      }
      phone = SitePhone(uid: user.uid, companyId: '${p['companyId']}', worksiteId: '${p['worksiteId']}', siteName: '${p['siteName'] ?? 'Site'}');
    } catch (e) {
      signInError = "Couldn't load this phone's site. Check the signal and try again.";
      await _auth.signOut();
      return;
    }
    auth = AuthState.signedIn;
    _slots = _loadSlots();
    notifyListeners();
    _watchSite();
    unawaited(_locate());
    _heartbeat = Timer.periodic(const Duration(minutes: 1), (_) {
      unawaited(_reportStatus());
      unawaited(_locate());
    });
    await connectScanner();
  }

  void _signedOut() {
    for (final s in _subs.skip(2)) {
      s.cancel();
    }
    if (_subs.length > 2) _subs.removeRange(2, _subs.length);
    _heartbeat?.cancel();
    phone = null;
    siteList = {};
    requests = [];
    today = [];
    auth = AuthState.signedOut;
    notifyListeners();
  }

  String get _company => 'companies/${phone!.companyId}';

  void _watchSite() {
    final p = phone!;
    _subs.add(_db.ref('$_company/site_fingerprints/${p.worksiteId}').onValue.listen((e) {
      final v = e.snapshot.value is Map ? e.snapshot.value as Map : const {};
      final officers = v['officers'] is Map ? v['officers'] as Map : const {};
      siteList = {for (final o in officers.entries) '${o.key}': SiteFingerprint.fromMap('${o.key}', o.value as Map)};
      notifyListeners();
      unawaited(syncScanner());
    }, onError: (_) {}));
    _subs.add(_db.ref('$_company/fingerprint_requests').orderByChild('worksite_id').equalTo(p.worksiteId).onValue.listen((e) {
      final v = e.snapshot.value is Map ? e.snapshot.value as Map : const {};
      requests = [
        for (final r in v.entries)
          if (r.value is Map && (r.value as Map)['status'] == 'waiting') EnrolRequest.fromMap('${r.key}', r.value as Map),
      ]..sort((a, b) => (a.createdAt ?? DateTime(0)).compareTo(b.createdAt ?? DateTime(0)));
      notifyListeners();
    }, onError: (_) {}));
    _subs.add(_db.ref('$_company/attendance_inbox').orderByChild('device_uid').equalTo(p.uid).limitToLast(80).onValue.listen((e) {
      final v = e.snapshot.value is Map ? e.snapshot.value as Map : const {};
      final midnight = DateTime.now().copyWith(hour: 0, minute: 0, second: 0, millisecond: 0, microsecond: 0);
      today = [
        for (final r in v.entries)
          if (r.value is Map) ScanResult.fromMap('${r.key}', r.value as Map),
      ].where((r) => r.occurredAt.isAfter(midnight)).toList()
        ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
      notifyListeners();
    }, onError: (_) {}));
  }

  /* ---------------------------------------------------------------- scanner */

  Future<void> connectScanner() async {
    if (auth != AuthState.signedIn) return;
    await _dropScanner(null);
    scanner = ScannerState.connecting;
    scannerError = null;
    notifyListeners();
    try {
      FingerprintSensor s;
      if (simulatedScanner) {
        s = SimulatedSensor();
      } else {
        final device = await findScannerDevice();
        if (device == null) throw SensorException('Plug the fingerprint scanner into the phone (USB OTG).');
        s = R30xSensor(UsbByteLink(device));
      }
      await s.open();
      sensor = s;
      scanner = ScannerState.ready;
      onScanner = await s.templateCount();
      await s.light(SensorLight.idle);
    } catch (e) {
      scanner = ScannerState.failed;
      scannerError = e is SensorException ? e.message : 'The scanner didn\'t start: $e';
    }
    notifyListeners();
    unawaited(_reportStatus());
    if (scanner == ScannerState.ready) {
      await syncScanner();
      unawaited(_scanLoop());
    }
  }

  Future<void> _dropScanner(String? why) async {
    final s = sensor;
    sensor = null;
    _looping = false;
    if (s != null) {
      try {
        await s.light(SensorLight.off);
        await s.close();
      } catch (_) {}
    }
    scanner = why == null ? ScannerState.none : ScannerState.failed;
    scannerError = why;
    notifyListeners();
    if (auth == AuthState.signedIn) unawaited(_reportStatus());
  }

  /// Makes the scanner hold exactly the site's list: writes new or changed templates into their
  /// slots and deletes slots that are no longer listed.
  Future<void> syncScanner() async {
    final s = sensor;
    if (s == null || auth != AuthState.signedIn) return;
    if (syncing) {
      _syncAgain = true;
      return;
    }
    syncing = true;
    notifyListeners();
    try {
      do {
        _syncAgain = false;
        // A different scanner (or one cleared elsewhere): start from empty.
        if (await s.templateCount() != _slots.length) {
          await s.clear();
          _slots = {};
        }
        final wanted = {for (final f in siteList.values) if (f.slot >= 0 && f.slot < s.capacity) f.slot: f};
        for (final slot in _slots.keys.toList()) {
          if (!wanted.containsKey(slot)) {
            await s.delete(slot);
            _slots.remove(slot);
          }
        }
        for (final f in wanted.values) {
          if (_slots[f.slot] == f.templateHash) continue;
          await s.download(1, base64Decode(f.template));
          await s.store(1, f.slot);
          _slots[f.slot] = f.templateHash;
          await _saveSlots();
        }
        await _saveSlots();
        onScanner = await s.templateCount();
      } while (_syncAgain);
    } catch (e) {
      scannerError = "Couldn't copy fingerprints to the scanner: ${e is SensorException ? e.message : e}";
    } finally {
      syncing = false;
      notifyListeners();
      unawaited(_reportStatus());
    }
  }

  Map<int, String> _loadSlots() {
    final raw = _prefs.getString('slots:${phone?.uid}');
    if (raw == null) return {};
    return (jsonDecode(raw) as Map).map((k, v) => MapEntry(int.parse('$k'), '$v'));
  }

  Future<void> _saveSlots() => _prefs.setString('slots:${phone?.uid}', jsonEncode(_slots.map((k, v) => MapEntry('$k', v))));

  /* ---------------------------------------------------------------- clocking */

  /// Watches the scanner for fingers while nothing else is using it.
  Future<void> _scanLoop() async {
    if (_looping) return;
    _looping = true;
    while (_looping && sensor != null && auth == AuthState.signedIn) {
      final s = sensor!;
      if (enrolling || syncing) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        continue;
      }
      try {
        if (!await s.fingerDown()) {
          await Future<void>.delayed(const Duration(milliseconds: 250));
          continue;
        }
        await s.light(SensorLight.reading);
        _setBanner(const ClockBanner(BannerKind.reading, 'Reading…'), hold: false);
        if (!await s.imageToBuffer(1)) {
          await _fail('Try again', 'Press the whole finger flat on the scanner.');
        } else {
          final match = await s.search(1, count: s.capacity);
          final f = match == null ? null : _bySlot(match.slot);
          if (f == null) {
            await _fail('Finger not recognised', 'Try again, or ask the supervisor to enrol you in CADRE.');
          } else {
            await s.light(SensorLight.ok);
            await _recordScan(f, match!);
          }
        }
        await _waitForLift(s);
      } catch (e) {
        await _dropScanner(e is SensorException ? e.message : 'The scanner stopped: $e');
        return;
      }
    }
    _looping = false;
  }

  SiteFingerprint? _bySlot(int slot) {
    for (final f in siteList.values) {
      if (f.slot == slot && _slots[slot] == f.templateHash) return f;
    }
    return null;
  }

  Future<void> _fail(String title, String detail) async {
    await sensor?.light(SensorLight.fail);
    _setBanner(ClockBanner(BannerKind.unknown, title, detail));
  }

  Future<void> _waitForLift(FingerprintSensor s) async {
    final until = DateTime.now().add(const Duration(seconds: 6));
    while (DateTime.now().isBefore(until) && await s.fingerDown()) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await s.light(SensorLight.idle);
  }

  Future<void> _recordScan(SiteFingerprint f, SensorMatch match) async {
    final p = phone!;
    // A second press by the same officer straight after is the same clock, not a clock-out.
    final last = _recent[f.employeeId];
    if (last != null && DateTime.now().difference(last) < const Duration(seconds: 60)) {
      _setBanner(ClockBanner(BannerKind.sending, f.employeeName, 'Already recorded a moment ago.'));
      return;
    }
    _recent[f.employeeId] = DateTime.now();
    final id = newId();
    final now = DateTime.now();
    final record = {
      'id': id,
      'client_event_id': id,
      'company_id': p.companyId,
      'worksite_id': p.worksiteId,
      'device_uid': p.uid,
      'fingerprint_id': f.fingerprintId,
      'sensor_slot': match.slot,
      'match_score': match.score,
      'occurred_at': isoWithOffset(now),
      'recorded_offline': !online,
      'latitude': _position?.latitude,
      'longitude': _position?.longitude,
      'accuracy_m': _position?.accuracy.round(),
      'app_version': appVersion,
      'status': 'new',
      'created_at': ServerValue.timestamp,
    }..removeWhere((_, v) => v == null);
    final ref = _db.ref('$_company/attendance_inbox/$id');
    pendingScans++;
    notifyListeners();
    unawaited(ref.set(record).whenComplete(() {
      pendingScans--;
      notifyListeners();
    }));
    if (!online) {
      _setBanner(ClockBanner(BannerKind.offline, f.employeeName, 'Saved. It will reach CADRE when the signal is back.'));
      return;
    }
    _setBanner(ClockBanner(BannerKind.sending, f.employeeName, 'Sending to CADRE…'), hold: false);
    // CADRE answers in about a second: show whether it was in or out.
    late StreamSubscription<DatabaseEvent> sub;
    final timeout = Timer(const Duration(seconds: 12), () {
      sub.cancel();
      if (banner.title == f.employeeName && banner.kind == BannerKind.sending) {
        _setBanner(ClockBanner(BannerKind.sending, f.employeeName, 'Sent. CADRE is still processing it.'));
      }
    });
    sub = ref.onValue.listen((e) {
      if (e.snapshot.value is! Map) return;
      final r = ScanResult.fromMap(id, e.snapshot.value as Map);
      if (r.status == ScanStatus.accepted) {
        _setBanner(ClockBanner(r.clockIn ? BannerKind.clockedIn : BannerKind.clockedOut, r.employeeName ?? f.employeeName,
            '${r.clockIn ? 'Clocked IN' : 'Clocked OUT'} ${hhmm(r.occurredAt)}'));
      } else if (r.status == ScanStatus.rejected) {
        _recent.remove(f.employeeId);
        _setBanner(ClockBanner(BannerKind.rejected, f.employeeName, r.reason ?? 'CADRE rejected the clock.'));
      } else {
        return;
      }
      timeout.cancel();
      sub.cancel();
    });
  }

  void _setBanner(ClockBanner b, {bool hold = true}) {
    banner = b;
    _bannerReset?.cancel();
    if (hold) {
      _bannerReset = Timer(const Duration(seconds: 6), () {
        banner = online ? const ClockBanner(BannerKind.ready, 'Place your finger on the scanner') : const ClockBanner(BannerKind.offline, 'No signal', 'Scans are saved and sent later.');
        notifyListeners();
      });
    }
    notifyListeners();
  }

  /* ---------------------------------------------------------------- enrolment */

  /// Takes an officer's finger three times (two reads make the template, the third checks it),
  /// then sends the template to CADRE for [request].
  Stream<(EnrolStep, String?)> enrol(EnrolRequest request) async* {
    final s = sensor;
    if (s == null) {
      yield (EnrolStep.failed, 'Plug in the scanner first.');
      return;
    }
    enrolling = true;
    notifyListeners();
    // Let the scan loop step aside.
    await Future<void>.delayed(const Duration(milliseconds: 500));
    try {
      await s.light(SensorLight.reading);
      yield (EnrolStep.place1, null);
      if (!await _readInto(s, 1)) {
        yield (EnrolStep.failed, "Couldn't read the finger. Start again and press it flat.");
        return;
      }
      await s.light(SensorLight.ok);
      yield (EnrolStep.lift1, null);
      await _lifted(s);
      yield (EnrolStep.place2, null);
      if (!await _readInto(s, 2) || !await s.createModel()) {
        yield (EnrolStep.failed, "The two reads didn't match. Start again with the same finger.");
        return;
      }
      await s.light(SensorLight.ok);
      yield (EnrolStep.lift2, null);
      await _lifted(s);
      yield (EnrolStep.place3, null);
      if (!await _readInto(s, 2) || await s.compareBuffers() < 50) {
        yield (EnrolStep.failed, "The check read didn't match. Start again with the same finger.");
        return;
      }
      await s.light(SensorLight.ok);
      yield (EnrolStep.sending, null);
      final template = base64Encode(await s.upload(1));
      final p = phone!;
      final id = newId();
      final ref = _db.ref('$_company/fingerprint_inbox/$id');
      unawaited(ref.set({
        'id': id,
        'company_id': p.companyId,
        'worksite_id': p.worksiteId,
        'device_uid': p.uid,
        'request_id': request.id,
        'finger': request.finger,
        'template': template,
        'sensor_model': s.model,
        'status': 'new',
        'created_at': ServerValue.timestamp,
      }));
      if (!online) {
        yield (EnrolStep.done, 'Saved. ${request.employeeName} can clock in once the signal is back and CADRE has it.');
        return;
      }
      final done = await ref.onValue
          .map((e) => e.snapshot.value is Map ? e.snapshot.value as Map : const {})
          .firstWhere((v) => v['status'] == 'accepted' || v['status'] == 'rejected')
          .timeout(const Duration(seconds: 20), onTimeout: () => const {'status': 'accepted'});
      if (done['status'] == 'rejected') {
        yield (EnrolStep.failed, '${done['reason'] ?? 'CADRE rejected the fingerprint.'}');
      } else {
        yield (EnrolStep.done, '${request.employeeName} is enrolled. They can clock in on this scanner in a few seconds.');
      }
    } catch (e) {
      yield (EnrolStep.failed, e is SensorException ? e.message : 'Something went wrong: $e');
    } finally {
      enrolling = false;
      await s.light(SensorLight.idle).catchError((_) {});
      notifyListeners();
    }
  }

  Future<bool> _readInto(FingerprintSensor s, int buffer) async {
    final until = DateTime.now().add(const Duration(seconds: 30));
    while (DateTime.now().isBefore(until)) {
      if (await s.fingerDown()) return s.imageToBuffer(buffer);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    return false;
  }

  Future<void> _lifted(FingerprintSensor s) async {
    while (await s.fingerDown()) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    await Future<void>.delayed(const Duration(milliseconds: 400));
  }

  /* ---------------------------------------------------------------- status */

  Future<void> _reportStatus() async {
    final p = phone;
    if (p == null) return;
    try {
      await _db.ref('$_company/site_device_status/${p.worksiteId}').set({
        'id': p.worksiteId,
        'company_id': p.companyId,
        'worksite_id': p.worksiteId,
        'device_uid': p.uid,
        'scanner_connected': scanner == ScannerState.ready,
        'scanner_model': sensor?.model,
        'scanner_error': scannerError,
        'templates_on_scanner': onScanner,
        'pending_scans': pendingScans,
        'app_version': appVersion,
        'last_seen_at': DateTime.now().toUtc().toIso8601String(),
      }..removeWhere((_, v) => v == null));
    } catch (_) {
      // Offline: the next heartbeat tries again.
    }
  }

  Future<void> _locate() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) return;
      _position = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)));
    } catch (_) {
      // Keep the last fix; CADRE flags scans without one.
    }
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _heartbeat?.cancel();
    _bannerReset?.cancel();
    super.dispose();
  }
}

/// A random UUID v4.
String newId() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0F) | 0x40;
  b[8] = (b[8] & 0x3F) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

/// e.g. 2026-12-02T05:58:12+02:00
String isoWithOffset(DateTime t) {
  final o = t.timeZoneOffset;
  String two(int n) => n.abs().toString().padLeft(2, '0');
  final local = t.toIso8601String().split('.').first;
  return '$local${o.isNegative ? '-' : '+'}${two(o.inHours)}:${two(o.inMinutes % 60)}';
}

String hhmm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// Hands the controller to the widgets below.
class SiteScope extends InheritedNotifier<SiteController> {
  const SiteScope({super.key, required SiteController controller, required super.child}) : super(notifier: controller);

  static SiteController of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SiteScope>()!.notifier!;
  static SiteController read(BuildContext context) => context.getInheritedWidgetOfExactType<SiteScope>()!.notifier!;
}
