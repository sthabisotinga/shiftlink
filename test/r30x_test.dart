import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shiftlink/scanner/r30x.dart';
import 'package:shiftlink/scanner/sensor.dart';
import 'package:shiftlink/scanner/simulated_sensor.dart';
import 'package:shiftlink/state/site_controller.dart';

/// Answers commands like an R503 would, from a script.
class FakeLink implements ByteLink {
  FakeLink(this.answers);
  final List<Packet> Function(int instruction, List<int> args) answers;
  final sent = <List<int>>[];
  final _queue = <Packet>[];

  @override
  Future<void> open() async {}
  @override
  Future<void> close() async {}
  @override
  Future<void> writePacket(int id, List<int> payload) async {
    sent.add([id, ...payload]);
    if (id == 0x01) _queue.addAll(answers(payload[0], payload.sublist(1)));
  }

  @override
  Future<Packet> readPacket(Duration timeout) async => _queue.removeAt(0);
}

Packet ack(List<int> payload) => Packet(0x07, Uint8List.fromList(payload));

void main() {
  test('frames a packet with the header, address, length and checksum', () {
    // GenImg: EF01 FFFFFFFF 01 0003 01 0005
    expect(R30xSensor.encode(0x01, [0x01]), [0xEF, 0x01, 0xFF, 0xFF, 0xFF, 0xFF, 0x01, 0x00, 0x03, 0x01, 0x00, 0x05]);
  });

  test('reads the library size and finds a finger', () async {
    final link = FakeLink((ins, args) => switch (ins) {
          0x13 => [ack([0])],
          0x0F => [ack([0, 0, 0, 0, 0, 0, 0, 200, 0, 3, 0xFF, 0xFF, 0xFF, 0xFF, 0, 2, 0, 6])],
          0x04 => [ack([0, 0, 12, 0, 140])],
          _ => [ack([0])],
        });
    final s = R30xSensor(link);
    await s.open();
    expect(s.capacity, 200);
    expect(s.model, 'R503');
    final m = await s.search(1);
    expect(m?.slot, 12);
    expect(m?.score, 140);
  });

  test('says no match when the finger is not on the scanner', () async {
    final s = R30xSensor(FakeLink((ins, _) => [ack([ins == 0x04 ? 0x09 : 0])]));
    expect(await s.search(1), isNull);
  });

  test('downloads a template in packets of the module size, the last one marked end', () async {
    final link = FakeLink((ins, _) => [ack([0])]);
    final s = R30xSensor(link);
    await s.download(1, Uint8List(300));
    final data = link.sent.where((p) => p[0] == 0x02 || p[0] == 0x08).toList();
    expect(data.map((p) => p.length - 1), [128, 128, 44]);
    expect(data.last[0], 0x08);
  });

  test('the simulated scanner enrols and matches the same finger only', () async {
    final s = SimulatedSensor();
    s.touch('emp-1:right_index');
    expect(await s.fingerDown(), isTrue);
    await s.imageToBuffer(1);
    await s.imageToBuffer(2);
    expect(await s.createModel(), isTrue);
    await s.store(1, 3);
    s.touch('emp-2:right_index');
    await s.fingerDown();
    await s.imageToBuffer(1);
    expect(await s.search(1), isNull);
    s.touch('emp-1:right_index');
    await s.fingerDown();
    await s.imageToBuffer(1);
    expect((await s.search(1))?.slot, 3);
    expect(SensorLight.values, isNotEmpty);
  });

  test('ids and times are in the shape CADRE expects', () {
    expect(newId(), matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    expect(isoWithOffset(DateTime(2026, 12, 2, 5, 58, 12)), matches(RegExp(r'^2026-12-02T05:58:12[+-]\d\d:\d\d$')));
  });
}
