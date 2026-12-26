import 'package:flutter_test/flutter_test.dart';

import 'package:dropa/ble/scale_packet.dart';

/// Builds a 20-byte confirmed-format `FFB2` frame with a correct checksum
/// unless [checksum] is overridden.
List<int> _frame({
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

void main() {
  group('decodeScaleFfb2', () {
    test('decodes the confirmed fixture AC 40 ... A6 60 as 135.08 g stable', () {
      const List<int> fixture = <int>[
        0xAC, 0x40, 0x01, 0x00, 0x02, 0x0F, 0xA8, //
        0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, //
        0x00, 0x00, 0x00, 0x00, 0xA6, 0x60,
      ];
      expect(fixture.length, kScaleFfb2PacketLength);

      final ScaleFfb2Reading? reading = decodeScaleFfb2(fixture);
      expect(reading, isNotNull);
      expect(reading!.milligrams, 135080);
      expect(reading.grams, closeTo(135.08, 1e-9));
      expect(reading.stable, isTrue);
      expect(
        reading,
        const ScaleFfb2Reading(
          milligrams: 135080,
          grams: 135.08,
          stable: true,
        ),
      );
      expect(reading.hashCode, const ScaleFfb2Reading(
        milligrams: 135080,
        grams: 135.08,
        stable: true,
      ).hashCode);
      expect(reading.toString(), contains('135.08'));
    });

    test('byte 2 == 0 reports not stable; any other value is not stable', () {
      final ScaleFfb2Reading? changing = decodeScaleFfb2(
        _frame(stable: 0, milligrams: 135080),
      );
      expect(changing, isNotNull);
      expect(changing!.grams, closeTo(135.08, 1e-9));
      expect(changing.stable, isFalse);

      final ScaleFfb2Reading? other = decodeScaleFfb2(
        _frame(stable: 2, milligrams: 135080),
      );
      expect(other, isNotNull);
      expect(other!.grams, closeTo(135.08, 1e-9));
      expect(other.stable, isFalse);
    });

    test('zero weight with a valid header/checksum decodes as 0 g', () {
      final ScaleFfb2Reading? reading = decodeScaleFfb2(
        _frame(stable: 1, milligrams: 0),
      );
      expect(reading, isNotNull);
      expect(reading!.milligrams, 0);
      expect(reading.grams, 0.0);
      expect(reading.stable, isTrue);
    });

    test('decodes the uint32 big-endian weight across all four bytes', () {
      final ScaleFfb2Reading? reading = decodeScaleFfb2(
        _frame(stable: 1, milligrams: 0xFFFFFFFF),
      );
      expect(reading, isNotNull);
      expect(reading!.milligrams, 4294967295);
      expect(reading.grams, closeTo(4294967.295, 1e-6));

      final ScaleFfb2Reading? mid = decodeScaleFfb2(
        _frame(stable: 0, milligrams: 0x01020304),
      );
      expect(mid!.milligrams, 0x01020304);
      expect(mid.grams, closeTo(16909.06, 1e-9));
    });

    test('rejects frames with the wrong length', () {
      final List<int> valid = _frame(stable: 1, milligrams: 135080);
      expect(decodeScaleFfb2(valid.sublist(0, 19)), isNull);
      expect(decodeScaleFfb2(<int>[...valid, 0x00]), isNull);
      expect(decodeScaleFfb2(const <int>[]), isNull);
    });

    test('rejects frames with a wrong header (either byte)', () {
      expect(
        decodeScaleFfb2(_frame(milligrams: 135080, header0: 0xAB)),
        isNull,
      );
      expect(
        decodeScaleFfb2(_frame(milligrams: 135080, header1: 0x41)),
        isNull,
      );
      expect(decodeScaleFfb2(List<int>.filled(20, 0)), isNull);
    });

    test('rejects frames with a wrong checksum (byte 19 is sum 2..18)', () {
      final List<int> valid = _frame(stable: 1, milligrams: 135080);
      final int goodSum = valid[19];
      final List<int> bad = List<int>.of(valid)..[19] = (goodSum + 1) & 0xFF;
      expect(decodeScaleFfb2(bad), isNull);

      final List<int> zeroChecksum = List<int>.of(valid)..[19] = 0;
      expect(decodeScaleFfb2(zeroChecksum), isNull);
    });

    test('byte 18 is covered by the checksum', () {
      final List<int> valid = _frame(stable: 1, milligrams: 135080, byte18: 0x12);
      expect(decodeScaleFfb2(valid), isNotNull);

      final List<int> tampered = List<int>.of(valid)..[18] = 0x13;
      expect(decodeScaleFfb2(tampered), isNull);
    });

    test('checksum wraps modulo 256', () {
      final List<int> frame = _frame(stable: 1, milligrams: 0xFFFFFFFF);
      // 1 + 4*0xFF = 1021 -> 1021 mod 256 = 253.
      expect(frame[19], 253);
      expect(decodeScaleFfb2(frame), isNotNull);
    });
  });

  group('ScaleSample', () {
    test('value equality covers elapsed, grams and flow', () {
      const ScaleSample a = ScaleSample(
        elapsed: Duration(milliseconds: 500),
        grams: 12.5,
        flowGramsPerSecond: 4.2,
      );
      const ScaleSample b = ScaleSample(
        elapsed: Duration(milliseconds: 500),
        grams: 12.5,
        flowGramsPerSecond: 4.2,
      );
      const ScaleSample c = ScaleSample(
        elapsed: Duration(milliseconds: 750),
        grams: 12.5,
        flowGramsPerSecond: 4.2,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
    });
  });
}
