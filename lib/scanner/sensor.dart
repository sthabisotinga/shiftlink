import 'dart:typed_data';

/// What the app needs from a fingerprint sensor. [R30xSensor] speaks to a real R503 / R307 /
/// AS608 module over USB serial; [SimulatedSensor] stands in for one while there's no hardware.
///
/// The sensor keeps templates in numbered slots and matches fingers itself. Its two character
/// buffers (1 and 2) hold the finger it last read, or a template being enrolled or downloaded.
abstract class FingerprintSensor {
  /// e.g. "R503". Known after [open].
  String get model;

  /// Slots the sensor holds (the R503 holds 200).
  int get capacity;

  Future<void> open();
  Future<void> close();

  /// Takes an image. False when no finger is on the sensor.
  Future<bool> fingerDown();

  /// Turns the last image into features in [buffer] (1 or 2). False if the image was too poor.
  Future<bool> imageToBuffer(int buffer);

  /// Merges buffers 1 and 2 into one template (in both). False if they aren't the same finger.
  Future<bool> createModel();

  /// How well buffers 1 and 2 match (0 when they don't).
  Future<int> compareBuffers();

  /// Looks for the finger in [buffer] among slots [start, start + count). Null if not found.
  Future<SensorMatch?> search(int buffer, {int start = 0, int? count});

  Future<void> store(int buffer, int slot);
  Future<Uint8List> upload(int buffer);
  Future<void> download(int buffer, Uint8List template);
  Future<void> delete(int slot, {int count = 1});
  Future<void> clear();
  Future<int> templateCount();

  /// The ring light (R503); ignored by sensors without one.
  Future<void> light(SensorLight light);
}

class SensorMatch {
  const SensorMatch(this.slot, this.score);
  final int slot;
  final int score;
}

enum SensorLight { idle, reading, ok, fail, off }

class SensorException implements Exception {
  SensorException(this.message, [this.code]);
  final String message;
  final int? code;
  @override
  String toString() => code == null ? message : '$message (code 0x${code!.toRadixString(16)})';
}
