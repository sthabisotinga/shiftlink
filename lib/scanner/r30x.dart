import 'dart:async';
import 'dart:typed_data';

import 'package:usb_serial/usb_serial.dart';

import 'sensor.dart';

/// The R30x / ZFM / AS608 fingerprint module protocol (Hangzhou Grow "GROW" protocol), spoken
/// over a USB-to-TTL adapter (CP2102, CH340, FTDI) plugged into the phone with an OTG cable.
///
/// Every packet: EF 01 | address (4) | packet id (1) | length (2) | payload | checksum (2).
/// The checksum is the 16-bit sum of the packet id, the two length bytes and the payload.
class R30xSensor implements FingerprintSensor {
  R30xSensor(this._link);

  final ByteLink _link;
  String _model = 'R30x';
  int _capacity = 200;
  int _packetSize = 128;

  @override
  String get model => _model;
  @override
  int get capacity => _capacity;

  static const _address = [0xFF, 0xFF, 0xFF, 0xFF];
  static const _command = 0x01, _data = 0x02, _ack = 0x07, _end = 0x08;

  @override
  Future<void> open() async {
    await _link.open();
    final pwd = await _call(0x13, [0, 0, 0, 0]);
    if (pwd.code != 0) throw SensorException("The scanner didn't answer. Check the cable.", pwd.code);
    final p = await _call(0x0F, const []);
    _ok(p, 'read the scanner settings');
    // System parameters: status(2) system id(2) library size(2) security(2) address(4) packet size(2) baud(2)
    if (p.data.length >= 16) {
      final library = (p.data[4] << 8) | p.data[5];
      // CADRE uses at most 200 slots, which every R30x-family module has.
      _capacity = library > 0 ? (library < 200 ? library : 200) : 200;
      _packetSize = const [32, 64, 128, 256][((p.data[12] << 8) | p.data[13]).clamp(0, 3)];
      _model = library >= 1000 ? 'R307' : library <= 200 ? 'R503' : 'R30x';
    }
  }

  @override
  Future<void> close() => _link.close();

  @override
  Future<bool> fingerDown() async {
    final r = await _call(0x01, const []);
    if (r.code == 0x00) return true;
    if (r.code == 0x02) return false; // no finger
    if (r.code == 0x03) return false; // failed to take the image: treat as no finger, try again
    throw SensorException('The scanner failed to read', r.code);
  }

  @override
  Future<bool> imageToBuffer(int buffer) async {
    final r = await _call(0x02, [buffer]);
    if (r.code == 0) return true;
    if (r.code == 0x06 || r.code == 0x07 || r.code == 0x15) return false; // too messy / too few points
    throw SensorException('The scanner failed to read the finger', r.code);
  }

  @override
  Future<bool> createModel() async {
    final r = await _call(0x05, const []);
    if (r.code == 0) return true;
    if (r.code == 0x0A) return false; // the two reads aren't the same finger
    throw SensorException('The scanner failed to build the fingerprint', r.code);
  }

  @override
  Future<int> compareBuffers() async {
    final r = await _call(0x03, const []);
    if (r.code == 0x08) return 0;
    _ok(r, 'compare');
    return (r.data[0] << 8) | r.data[1];
  }

  @override
  Future<SensorMatch?> search(int buffer, {int start = 0, int? count}) async {
    final n = count ?? _capacity;
    final r = await _call(0x04, [buffer, start >> 8, start & 0xFF, n >> 8, n & 0xFF]);
    if (r.code == 0x09) return null;
    _ok(r, 'search');
    return SensorMatch((r.data[0] << 8) | r.data[1], (r.data[2] << 8) | r.data[3]);
  }

  @override
  Future<void> store(int buffer, int slot) async => _ok(await _call(0x06, [buffer, slot >> 8, slot & 0xFF]), 'store a fingerprint');

  @override
  Future<Uint8List> upload(int buffer) async {
    _ok(await _call(0x08, [buffer]), 'send the fingerprint');
    final out = BytesBuilder();
    while (true) {
      final p = await _link.readPacket(const Duration(seconds: 3));
      out.add(p.payload);
      if (p.id == _end) break;
      if (p.id != _data) throw SensorException('Unexpected packet from the scanner', p.id);
    }
    return out.toBytes();
  }

  @override
  Future<void> download(int buffer, Uint8List template) async {
    _ok(await _call(0x09, [buffer]), 'receive a fingerprint');
    for (var i = 0; i < template.length; i += _packetSize) {
      final last = i + _packetSize >= template.length;
      await _link.writePacket(last ? _end : _data, template.sublist(i, last ? template.length : i + _packetSize));
    }
  }

  @override
  Future<void> delete(int slot, {int count = 1}) async => _ok(await _call(0x0C, [slot >> 8, slot & 0xFF, count >> 8, count & 0xFF]), 'delete a fingerprint');

  @override
  Future<void> clear() async => _ok(await _call(0x0D, const []), 'clear the scanner');

  @override
  Future<int> templateCount() async {
    final r = await _call(0x1D, const []);
    _ok(r, 'count fingerprints');
    return (r.data[0] << 8) | r.data[1];
  }

  @override
  Future<void> light(SensorLight light) async {
    // AuraLedConfig (R503 only): control, speed, colour (1 red, 2 blue, 3 purple), times.
    final args = switch (light) {
      SensorLight.idle => [1, 0x80, 2, 0], // breathing blue
      SensorLight.reading => [3, 0, 3, 0], // purple
      SensorLight.ok => [2, 0x20, 2, 2], // flash blue twice
      SensorLight.fail => [2, 0x20, 1, 3], // flash red three times
      SensorLight.off => [4, 0, 0, 0],
    };
    try {
      await _call(0x35, args);
    } catch (_) {
      // R307 / AS608 have no ring light.
    }
  }

  void _ok(_Reply r, String what) {
    if (r.code != 0) throw SensorException("The scanner couldn't $what", r.code);
  }

  /// One command and its acknowledgement. Commands never overlap: the next waits for this one.
  Future<_Reply> _call(int instruction, List<int> args) => _lock.run(() async {
        await _link.writePacket(_command, [instruction, ...args]);
        final p = await _link.readPacket(const Duration(seconds: 2));
        if (p.id != _ack || p.payload.isEmpty) throw SensorException('Unexpected answer from the scanner', p.id);
        return _Reply(p.payload[0], p.payload.sublist(1));
      });

  final _lock = _Lock();

  /// A packet, as bytes on the wire (for tests).
  static Uint8List encode(int id, List<int> payload) {
    final length = payload.length + 2;
    var sum = id + (length >> 8) + (length & 0xFF);
    for (final b in payload) {
      sum += b;
    }
    return Uint8List.fromList([0xEF, 0x01, ..._address, id, length >> 8, length & 0xFF, ...payload, (sum >> 8) & 0xFF, sum & 0xFF]);
  }
}

class _Reply {
  _Reply(this.code, this.data);
  final int code;
  final List<int> data;
}

class Packet {
  Packet(this.id, this.payload);
  final int id;
  final Uint8List payload;
}

/// Runs tasks one at a time.
class _Lock {
  Future<void> _last = Future.value();
  Future<T> run<T>(Future<T> Function() task) {
    final next = _last.then((_) => task());
    _last = next.then((_) {}, onError: (_) {});
    return next;
  }
}

/// Packets over a byte stream: frames what's written, and reassembles what arrives.
abstract class ByteLink {
  Future<void> open();
  Future<void> close();
  Future<void> writePacket(int id, List<int> payload);
  Future<Packet> readPacket(Duration timeout);
}

/// The USB serial port (via an OTG cable). The module talks at 57600 baud, 8N1.
class UsbByteLink implements ByteLink {
  UsbByteLink(this.device);

  final UsbDevice device;
  UsbPort? _port;
  StreamSubscription<Uint8List>? _sub;
  final _buffer = <int>[];
  Completer<void>? _arrived;

  @override
  Future<void> open() async {
    final port = await device.create();
    if (port == null || !await port.open()) throw SensorException("Couldn't open the scanner. Unplug it and plug it in again.");
    await port.setDTR(true);
    await port.setRTS(true);
    await port.setPortParameters(57600, UsbPort.DATABITS_8, UsbPort.STOPBITS_1, UsbPort.PARITY_NONE);
    _port = port;
    _sub = port.inputStream?.listen((bytes) {
      _buffer.addAll(bytes);
      _arrived?.complete();
      _arrived = null;
    });
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    await _port?.close();
    _port = null;
  }

  @override
  Future<void> writePacket(int id, List<int> payload) async {
    final port = _port;
    if (port == null) throw SensorException('The scanner is not connected.');
    await port.write(R30xSensor.encode(id, payload));
  }

  @override
  Future<Packet> readPacket(Duration timeout) async {
    final deadline = DateTime.now().add(timeout);
    while (true) {
      final packet = _take();
      if (packet != null) return packet;
      final left = deadline.difference(DateTime.now());
      if (left <= Duration.zero) throw SensorException("The scanner stopped answering. Check the cable.");
      _arrived = Completer<void>();
      await _arrived!.future.timeout(left, onTimeout: () {});
    }
  }

  /// A whole packet from the front of the buffer, skipping noise before the header.
  Packet? _take() {
    while (_buffer.length >= 2 && !(_buffer[0] == 0xEF && _buffer[1] == 0x01)) {
      _buffer.removeAt(0);
    }
    if (_buffer.length < 9) return null;
    final length = (_buffer[7] << 8) | _buffer[8];
    if (_buffer.length < 9 + length) return null;
    final id = _buffer[6];
    final payload = Uint8List.fromList(_buffer.sublist(9, 9 + length - 2));
    _buffer.removeRange(0, 9 + length);
    return Packet(id, payload);
  }
}

/// The first USB serial adapter plugged in, if any (CP210x, CH34x, FTDI, CDC).
Future<UsbDevice?> findScannerDevice() async {
  final devices = await UsbSerial.listDevices();
  return devices.isEmpty ? null : devices.first;
}
