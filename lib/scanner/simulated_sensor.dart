import 'dart:convert';
import 'dart:typed_data';

import 'sensor.dart';

/// A pretend scanner, for trying the app without hardware (a debug build, or
/// `--dart-define=SIMULATED_SCANNER=true`). [touch] puts a "finger" on it: the officer whose
/// template is in a slot, or a stranger. Templates are just bytes naming the finger.
class SimulatedSensor implements FingerprintSensor {
  final _slots = <int, Uint8List>{};
  final _buffers = <int, Uint8List>{};
  String? _finger;
  String? _image;

  @override
  String get model => 'Simulated';
  @override
  int get capacity => 200;

  /// Put [finger] on the scanner (null lifts it). Any string names a finger; the same string is
  /// the same finger.
  void touch(String? finger) => _finger = finger;

  /// Who is in each slot, for the debug panel.
  Map<int, String> get fingers => _slots.map((slot, t) => MapEntry(slot, _name(t)));

  static Uint8List templateFor(String finger) => Uint8List.fromList(utf8.encode('SIM:$finger'.padRight(96, '.')));
  static String _name(Uint8List t) => utf8.decode(t, allowMalformed: true).replaceAll('.', '').replaceFirst('SIM:', '');

  @override
  Future<void> open() async {}
  @override
  Future<void> close() async {}

  @override
  Future<bool> fingerDown() async {
    await Future<void>.delayed(const Duration(milliseconds: 60));
    _image = _finger;
    return _finger != null;
  }

  @override
  Future<bool> imageToBuffer(int buffer) async {
    if (_image == null) return false;
    _buffers[buffer] = templateFor(_image!);
    return true;
  }

  @override
  Future<bool> createModel() async => _buffers[1] != null && _name(_buffers[1]!) == _name(_buffers[2] ?? Uint8List(0));

  @override
  Future<int> compareBuffers() async => (await createModel()) ? 180 : 0;

  @override
  Future<SensorMatch?> search(int buffer, {int start = 0, int? count}) async {
    final want = _buffers[buffer];
    if (want == null) return null;
    for (final e in _slots.entries) {
      if (e.key >= start && e.key < start + (count ?? capacity) && _name(e.value) == _name(want)) return SensorMatch(e.key, 150);
    }
    return null;
  }

  @override
  Future<void> store(int buffer, int slot) async => _slots[slot] = _buffers[buffer]!;
  @override
  Future<Uint8List> upload(int buffer) async => _buffers[buffer]!;
  @override
  Future<void> download(int buffer, Uint8List template) async => _buffers[buffer] = template;
  @override
  Future<void> delete(int slot, {int count = 1}) async {
    for (var i = slot; i < slot + count; i++) {
      _slots.remove(i);
    }
  }

  @override
  Future<void> clear() async => _slots.clear();
  @override
  Future<int> templateCount() async => _slots.length;
  @override
  Future<void> light(SensorLight light) async {}
}
