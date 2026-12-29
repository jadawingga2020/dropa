import 'package:flutter_test/flutter_test.dart';

import 'package:dropa/ble/ble_connect_controller.dart';
import 'package:dropa/ble/scale_packet.dart';

import 'fake_ble_gateway.dart';

/// Controllable clock injected into the controller for reading/flow/sample
/// timing assertions.
class _TestClock {
  DateTime now = DateTime.utc(2026, 12, 25, 9, 0, 0);

  DateTime call() => now;

  void advance(Duration duration) {
    now = now.add(duration);
  }
}

/// Builds a 20-byte confirmed `FFB2` frame as raw notification bytes.
List<int> _ffb2({
  int stable = 1,
  int milligrams = 0,
  int byte18 = 0,
  int header0 = kScaleFfb2Header0,
  int header1 = kScaleFfb2Header1,
  int? checksum,
}) {
  final List<int> bytes = List<int>.filled(kScaleFfb2PacketLength, 0);
  bytes[0] = header0;
  bytes[1] = header1;
  bytes[2] = stable;
  bytes[3] = (milligrams >> 24) & 0xFF;
  bytes[4] = (milligrams >> 16) & 0xFF;
  bytes[5] = (milligrams >> 8) & 0xFF;
  bytes[6] = milligrams & 0xFF;
  bytes[18] = byte18;
  int sum = 0;
  for (int i = 2; i <= 18; i++) {
    sum += bytes[i] & 0xFF;
  }
  bytes[19] = checksum ?? (sum & 0xFF);
  return bytes;
}

class _Harness {
  _Harness({
    this.reconnectDelays = const <Duration>[],
    FakeBleGateway? gateway,
  }) : gateway = gateway ?? FakeBleGateway();

  final FakeBleGateway gateway;
  final List<Duration> reconnectDelays;
  final FakeBleExportStore exportStore = FakeBleExportStore();
  final _TestClock clock = _TestClock();

  late final BleConnectController controller = BleConnectController(
    gateway: gateway,
    exportStore: exportStore,
    scanDuration: const Duration(seconds: 30),
    reconnectDelays: reconnectDelays,
    clock: clock.call,
  );

  Future<void> connectSample() async {
    gateway.services = sampleServices();
    await controller.start();
    gateway.emitDevice(sampleDevice);
    await pumpEventQueue();
    await controller.stopScanNow();
    await controller.connectDevice(sampleDevice);
    await pumpEventQueue();
  }

  void emitFfb2(List<int> bytes) {
    gateway.emitPacket(
      deviceId: sampleDevice.id,
      serviceUuid: kScaleServiceUuid,
      characteristicUuid: kScaleNotifyUuid,
      bytes: bytes,
    );
  }

  Future<void> dispose() async {
    controller.dispose();
    await gateway.dispose();
  }
}

void main() {
  test('valid FFB2 frames update reading, weight, elapsed, EMA flow and '
      'real samples', () async {
    final _Harness h = _Harness();
    addTearDown(h.dispose);
    await h.connectSample();
    final BleConnectController c = h.controller;

    expect(c.phase, BleConnectPhase.connected);
    expect(c.reading, isNull);
    expect(c.weightGrams, isNull);
    expect(c.readingStable, isNull);
    expect(c.flowGramsPerSecond, isNull);
    expect(c.elapsed, isNull);
    expect(c.realSamples, isEmpty);
    expect(c.validPackets, 0);
    expect(c.invalidPackets, 0);

    // First valid frame: 135.08 g, stable, at elapsed 0. No flow estimate yet.
    h.emitFfb2(_ffb2(stable: 1, milligrams: 135080));
    await pumpEventQueue();
    expect(c.validPackets, 1);
    expect(c.invalidPackets, 0);
    expect(c.reading!.milligrams, 135080);
    expect(c.weightGrams, closeTo(135.08, 1e-9));
    expect(c.readingStable, isTrue);
    expect(c.flowGramsPerSecond, isNull);
    expect(c.elapsed, Duration.zero);
    expect(c.realSamples, hasLength(1));
    expect(c.realSamples.single.elapsed, Duration.zero);
    expect(c.realSamples.single.grams, closeTo(135.08, 1e-9));
    expect(c.realSamples.single.flowGramsPerSecond, 0.0);
    // Raw frame is still logged verbatim.
    expect(c.packets, hasLength(1));
    expect(c.packets.single.bytes, _ffb2(stable: 1, milligrams: 135080));

    // +0.5 s, +5 g: instant flow 10 g/s; first estimate is not smoothed.
    h.clock.advance(const Duration(milliseconds: 500));
    h.emitFfb2(_ffb2(stable: 0, milligrams: 140080));
    await pumpEventQueue();
    expect(c.validPackets, 2);
    expect(c.weightGrams, closeTo(140.08, 1e-9));
    expect(c.readingStable, isFalse);
    expect(c.elapsed, const Duration(milliseconds: 500));
    expect(c.flowGramsPerSecond, closeTo(10.0, 1e-9));
    expect(c.realSamples, hasLength(2));
    expect(c.realSamples.last.elapsed, const Duration(milliseconds: 500));
    expect(c.realSamples.last.grams, closeTo(140.08, 1e-9));
    expect(c.realSamples.last.flowGramsPerSecond, closeTo(10.0, 1e-9));

    // +0.5 s, +3 g: instant 6 g/s, EMA = 0.4*6 + 0.6*10 = 8.4.
    h.clock.advance(const Duration(milliseconds: 500));
    h.emitFfb2(_ffb2(stable: 0, milligrams: 143080));
    await pumpEventQueue();
    expect(c.elapsed, const Duration(seconds: 1));
    expect(c.flowGramsPerSecond, closeTo(8.4, 1e-9));
    expect(c.realSamples, hasLength(3));
    expect(c.realSamples.last.elapsed, const Duration(seconds: 1));
    expect(c.realSamples.last.grams, closeTo(143.08, 1e-9));
    expect(c.realSamples.last.flowGramsPerSecond, closeTo(8.4, 1e-9));

    // Same weight again: instant 0, EMA = 0.6*8.4 = 5.04 (never negative).
    h.clock.advance(const Duration(milliseconds: 500));
    h.emitFfb2(_ffb2(stable: 1, milligrams: 143080));
    await pumpEventQueue();
    expect(c.flowGramsPerSecond, closeTo(5.04, 1e-9));
    expect(c.flowGramsPerSecond, greaterThanOrEqualTo(0.0));
    expect(c.realSamples, hasLength(4));
    expect(c.realSamples.last.flowGramsPerSecond, closeTo(5.04, 1e-9));

    // Nothing was read or written on the scale during the whole session.
    expect(h.gateway.readCharacteristics, isEmpty);
    expect(
      h.gateway.calls.any((String call) => call.startsWith('write')),
      isFalse,
    );
  });

  test('flow waits for the minimum interval, clamps drops to 0 and resets '
      'after a long gap', () async {
    final _Harness h = _Harness();
    addTearDown(h.dispose);
    await h.connectSample();
    final BleConnectController c = h.controller;

    // t = 0: 10 g.
    h.emitFfb2(_ffb2(milligrams: 10000));
    await pumpEventQueue();
    expect(c.flowGramsPerSecond, isNull);
    expect(c.realSamples, hasLength(1));

    // t = 100 ms (< 250 ms): reading updates but no flow estimate/sample yet.
    h.clock.advance(const Duration(milliseconds: 100));
    h.emitFfb2(_ffb2(milligrams: 20000));
    await pumpEventQueue();
    expect(c.weightGrams, closeTo(20.0, 1e-9));
    expect(c.flowGramsPerSecond, isNull);
    expect(c.elapsed, const Duration(milliseconds: 100));
    expect(c.realSamples, hasLength(1));

    // t = 300 ms: measured from the first anchor (10 g -> 25 g over 300 ms)
    // = 50 g/s.
    h.clock.advance(const Duration(milliseconds: 200));
    h.emitFfb2(_ffb2(milligrams: 25000));
    await pumpEventQueue();
    expect(c.flowGramsPerSecond, closeTo(50.0, 1e-9));
    expect(c.realSamples, hasLength(2));
    expect(c.realSamples.last.elapsed, const Duration(milliseconds: 300));
    expect(c.realSamples.last.flowGramsPerSecond, closeTo(50.0, 1e-9));

    // Gap longer than 5 s: stale flow resets to 0.0 and the new reading
    // becomes the anchor; a chart sample records the 0 flow.
    h.clock.advance(const Duration(seconds: 6));
    h.emitFfb2(_ffb2(milligrams: 25000));
    await pumpEventQueue();
    expect(c.flowGramsPerSecond, 0.0);
    expect(c.realSamples, hasLength(3));
    expect(c.realSamples.last.elapsed, const Duration(milliseconds: 6300));
    expect(c.realSamples.last.flowGramsPerSecond, 0.0);

    // +0.5 s, +5 g: instant 10 g/s, EMA = 0.4*10 + 0.6*0 = 4.0.
    h.clock.advance(const Duration(milliseconds: 500));
    h.emitFfb2(_ffb2(milligrams: 30000));
    await pumpEventQueue();
    expect(c.flowGramsPerSecond, closeTo(4.0, 1e-9));
    expect(c.realSamples, hasLength(4));

    // Weight goes down: instant flow clamps to 0, EMA decays to 2.4, never < 0.
    h.clock.advance(const Duration(milliseconds: 500));
    h.emitFfb2(_ffb2(milligrams: 28000));
    await pumpEventQueue();
    expect(c.flowGramsPerSecond, closeTo(2.4, 1e-9));
    expect(c.flowGramsPerSecond, greaterThanOrEqualTo(0.0));
    expect(c.realSamples, hasLength(5));
    expect(c.realSamples.last.grams, closeTo(28.0, 1e-9));
  });

  test('invalid frames are counted and ignored; only valid decoded frames '
      'produce weight, elapsed or samples', () async {
    final _Harness h = _Harness();
    addTearDown(h.dispose);
    await h.connectSample();
    final BleConnectController c = h.controller;

    final List<int> valid = _ffb2(stable: 1, milligrams: 135080);
    final List<int> badChecksum = List<int>.of(valid)
      ..[19] = (valid[19] + 1) & 0xFF;
    final List<int> badHeader = _ffb2(milligrams: 135080, header0: 0x00);
    final List<int> tamperedByte18 = List<int>.of(valid)..[18] = 0x01;

    h.emitFfb2(List<int>.filled(20, 0)); // all-zero keep-alive
    h.emitFfb2(badChecksum);
    h.emitFfb2(badHeader);
    h.emitFfb2(tamperedByte18);
    h.emitFfb2(valid.sublist(0, 19)); // wrong length
    await pumpEventQueue();

    expect(c.packets, hasLength(5)); // raw packets are still logged
    expect(c.validPackets, 0);
    expect(c.invalidPackets, 5);
    expect(c.reading, isNull);
    expect(c.weightGrams, isNull);
    expect(c.flowGramsPerSecond, isNull);
    expect(c.elapsed, isNull);
    expect(c.realSamples, isEmpty);

    // Non-FFB2 notifications never reach decoding or the counters.
    h.gateway.emitPacket(
      deviceId: sampleDevice.id,
      serviceUuid: kFirmwareServiceUuid,
      characteristicUuid: kFirmwareNotifyUuid,
      bytes: valid,
    );
    await pumpEventQueue();
    expect(c.validPackets, 0);
    expect(c.invalidPackets, 5);
    expect(c.packets, hasLength(5));

    // A valid frame still decodes after invalid ones; invalid frames after a
    // valid reading never overwrite the last good weight.
    h.emitFfb2(valid);
    await pumpEventQueue();
    expect(c.validPackets, 1);
    expect(c.invalidPackets, 5);
    expect(c.weightGrams, closeTo(135.08, 1e-9));
    expect(c.realSamples, hasLength(1));

    h.clock.advance(const Duration(milliseconds: 500));
    h.emitFfb2(badChecksum);
    await pumpEventQueue();
    expect(c.validPackets, 1);
    expect(c.invalidPackets, 6);
    expect(c.weightGrams, closeTo(135.08, 1e-9));
    expect(c.elapsed, const Duration(milliseconds: 500));
    expect(c.flowGramsPerSecond, isNull);
    expect(c.realSamples, hasLength(1));
  });

  test('link loss, reconnect and disconnect reset decoded state; packets '
      'outside the connected phase are logged but never decoded', () async {
    final _Harness h = _Harness(
      reconnectDelays: const <Duration>[Duration(milliseconds: 5)],
    );
    addTearDown(h.dispose);
    await h.connectSample();
    final BleConnectController c = h.controller;

    h.emitFfb2(_ffb2(milligrams: 135080));
    await pumpEventQueue();
    h.clock.advance(const Duration(milliseconds: 500));
    h.emitFfb2(_ffb2(milligrams: 140080));
    await pumpEventQueue();
    expect(c.weightGrams, closeTo(140.08, 1e-9));
    expect(c.flowGramsPerSecond, closeTo(10.0, 1e-9));
    expect(c.realSamples, hasLength(2));
    expect(c.validPackets, 2);

    // Link drops: everything decoded is cleared immediately and the
    // controller enters automatic reconnect.
    h.gateway.emitConnection(
      sampleDevice.id,
      connected: false,
      error: 'link lost',
    );
    await pumpEventQueue();
    expect(c.phase, BleConnectPhase.reconnecting);
    expect(c.reading, isNull);
    expect(c.weightGrams, isNull);
    expect(c.readingStable, isNull);
    expect(c.flowGramsPerSecond, isNull);
    expect(c.elapsed, isNull);
    expect(c.realSamples, isEmpty);
    expect(c.validPackets, 0);
    expect(c.invalidPackets, 0);

    // A stray packet while reconnecting is still logged raw but not decoded.
    h.clock.advance(const Duration(milliseconds: 100));
    h.emitFfb2(_ffb2(milligrams: 999000));
    await pumpEventQueue();
    expect(c.packets, hasLength(3));
    expect(c.weightGrams, isNull);
    expect(c.validPackets, 0);
    expect(c.realSamples, isEmpty);

    // Wait for the automatic reconnect to succeed.
    await Future<void>.delayed(const Duration(milliseconds: 40));
    await pumpEventQueue();
    expect(c.phase, BleConnectPhase.connected);
    expect(c.weightGrams, isNull);
    expect(c.realSamples, isEmpty);
    expect(c.validPackets, 0);

    // First valid frame of the new session starts elapsed at 00:00 again.
    h.clock.advance(const Duration(seconds: 2));
    h.emitFfb2(_ffb2(milligrams: 200000));
    await pumpEventQueue();
    expect(c.weightGrams, closeTo(200.0, 1e-9));
    expect(c.elapsed, Duration.zero);
    expect(c.flowGramsPerSecond, isNull);
    expect(c.realSamples, hasLength(1));
    expect(c.realSamples.single.elapsed, Duration.zero);
    expect(c.validPackets, 1);

    // Explicit disconnect clears the decoded state and returns to the list.
    await c.disconnect();
    expect(c.phase, BleConnectPhase.scanFinished);
    expect(c.reading, isNull);
    expect(c.weightGrams, isNull);
    expect(c.flowGramsPerSecond, isNull);
    expect(c.elapsed, isNull);
    expect(c.realSamples, isEmpty);
    expect(c.validPackets, 0);
    expect(c.invalidPackets, 0);

    // No decoded state after disconnect either.
    h.clock.advance(const Duration(milliseconds: 500));
    h.emitFfb2(_ffb2(milligrams: 135080));
    await pumpEventQueue();
    expect(c.weightGrams, isNull);
    expect(c.realSamples, isEmpty);
    expect(c.validPackets, 0);
  });

  test(
    'every FFB2 packet enters decoded state without throttling while '
    'packetLogListenable is throttled at 4/s (250 ms)',
    () async {
      final _Harness h = _Harness();
      addTearDown(h.dispose);
      await h.connectSample();
      final BleConnectController c = h.controller;

      int valueNotifications = 0;
      int logNotifications = 0;
      c.addListener(() => valueNotifications++);
      c.packetLogListenable.addListener(() => logNotifications++);

      // Emit 10 packets spaced 20 ms apart (within a single 250 ms window).
      for (int i = 1; i <= 10; i++) {
        h.emitFfb2(_ffb2(milligrams: i * 1000));
        await pumpEventQueue();
        expect(c.weightGrams, closeTo(i.toDouble(), 1e-9));
        h.clock.advance(const Duration(milliseconds: 20));
      }

      expect(c.validPackets, 10);
      expect(c.packets, hasLength(10));
      expect(valueNotifications, 10);
      // Only the leading notification fired inside the 250 ms window.
      expect(logNotifications, 1);
      // Arrival-interval diagnostics track the real stream without throttling.
      expect(c.lastPacketIntervalMs, 20);
      expect(c.maxPacketIntervalMs, 20);
      expect(c.packetsPerSecond, closeTo(50.0, 0.5));
    },
  );
}
