import 'package:flutter_test/flutter_test.dart';

import 'package:dropa/ble/ble_models.dart';
import 'package:dropa/ble/icomon_parser.dart';
import 'package:dropa/ble/lefu_parser.dart';
import 'package:dropa/ble/timemore_parser.dart';

void main() {
  group('IcomonParser (aligned with Crema)', () {
    test('parses stable 8-byte kitchen frame (123.4 g)', () {
      final ParsedScaleReading? r = IcomonParser.parse(
        <int>[0xAC, 0xCA, 0x02, 0x00, 0x04, 0xD2, 0x00, 0xD8],
      );
      expect(r, isNotNull);
      expect(r!.grams, closeTo(123.4, 0.001));
      expect(r.stable, isTrue);
      expect(r.frame, 'kitchen');
    });

    test('parses confirmed 20-byte AC 40 MY_SCALE frame (135.08 g)', () {
      final ParsedScaleReading? r = IcomonParser.parse(const <int>[
        0xAC, 0x40, 0x01, 0x00, 0x02, 0x0F, 0xA8,
        0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
        0x00, 0x00, 0x00, 0x00, 0xA6, 0x60,
      ]);
      expect(r, isNotNull);
      expect(r!.grams, closeTo(135.08, 0.001));
      expect(r.stable, isTrue);
      expect(r.milligrams, 135080);
    });

    test('rejects AC 40 frame with invalid checksum and all-zero keep-alive', () {
      expect(
        IcomonParser.parse(const <int>[
          0xAC, 0x40, 0x01, 0x00, 0x02, 0x0F, 0xA8,
          0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
          0x00, 0x00, 0x00, 0x00, 0xA6, 0x61,
        ]),
        isNull,
      );
      expect(IcomonParser.parse(List<int>.filled(20, 0)), isNull);
    });
  });

  group('LefuParser (aligned with Crema)', () {
    test('parses stable 0x12 weight frame in grams (12.3 g)', () {
      final ParsedScaleReading? r = LefuParser.parse(
        <int>[0x12, 0x00, 0x04, 0x00, 0x7B, 0x00, 0x05, 0x00],
      );
      expect(r, isNotNull);
      expect(r!.grams, closeTo(12.3, 0.001));
      expect(r.stable, isTrue);
      expect(r.unit, 0);
      expect(r.frame, 'lefu');
    });

    test('parses negative live weight frame', () {
      final ParsedScaleReading? r = LefuParser.parse(
        <int>[0x12, 0x00, 0x10, 0x00, 0x32, 0x00, 0x05, 0x00],
      );
      expect(r, isNotNull);
      expect(r!.grams, closeTo(-5.0, 0.001));
      expect(r.stable, isFalse);
    });
  });

  group('TimemoreParser (aligned with Crema)', () {
    test('parses 2A9D 32-bit LE total weight (123.4 g)', () {
      // 1234 = 0x000004D2 -> LE: D2 04 00 00
      final ParsedScaleReading? r = TimemoreParser.parse(
        <int>[0x00, 0xD2, 0x04, 0x00, 0x00],
      );
      expect(r, isNotNull);
      expect(r!.grams, closeTo(123.4, 0.001));
      expect(r.stable, isTrue);
      expect(r.frame, 'timemore');
    });

    test('parses negative 2A9D weight (-5.0 g)', () {
      // -50 = 0xFFFFFFCE -> LE: CE FF FF FF
      final ParsedScaleReading? r = TimemoreParser.parse(
        <int>[0x02, 0xCE, 0xFF, 0xFF, 0xFF, 0x00, 0x00, 0x00, 0x00],
      );
      expect(r, isNotNull);
      expect(r!.grams, closeTo(-5.0, 0.001));
    });
  });

  group('isCompatibleBleScaleDevice', () {
    test('matches ICOMON, Lefu, and TIMEMORE names and UUIDs', () {
      expect(
        isCompatibleBleScaleDevice(const BleDeviceInfo(id: '1', name: 'MY_SCALE')),
        isTrue,
      );
      expect(
        isCompatibleBleScaleDevice(const BleDeviceInfo(id: '2', name: 'Lefu Korre')),
        isTrue,
      );
      expect(
        isCompatibleBleScaleDevice(const BleDeviceInfo(id: '3', name: 'Black Mirror Basic')),
        isTrue,
      );
      expect(
        isCompatibleBleScaleDevice(
          const BleDeviceInfo(id: '4', advertisedServices: <String>['181D']),
        ),
        isTrue,
      );
      expect(
        isCompatibleBleScaleDevice(const BleDeviceInfo(id: '5', name: 'Unknown TV')),
        isFalse,
      );
    });
  });
}
