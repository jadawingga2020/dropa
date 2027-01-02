import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Canonical parsed weight reading shared across ICOMON, Lefu, and TIMEMORE
/// scale protocols. Aligned with Crema's `ScaleReading` and parsers.
@immutable
class ParsedScaleReading {
  const ParsedScaleReading({
    required this.grams,
    required this.stable,
    required this.frame,
    this.unit = 0,
    this.unitChanged = false,
    this.raw = const <int>[],
  });

  final double grams;
  final bool stable;
  final String frame;
  final int unit;
  final bool unitChanged;
  final List<int> raw;

  /// Weight rounded to integer milligrams (for compatibility with
  /// [ScaleFfb2Reading]).
  int get milligrams => (grams * 1000.0).round();
}

/// Parser for the two notification frame shapes used by ICOMON / MY_SCALE
/// kitchen and coffee scales (`FFB0` / `FFB2`).
///
/// Mirrors Crema's `IcomonParser` with the confirmed 20-byte `AC 40` checksum
/// and all-zero keep-alive rejection guards from Dropa.
abstract class IcomonParser {
  static const String serviceUuid = '0000ffb0-0000-1000-8000-00805f9b34fb';
  static const String notifyUuid = '0000ffb2-0000-1000-8000-00805f9b34fb';
  static const String writeUuid = '0000ffb1-0000-1000-8000-00805f9b34fb';

  static ParsedScaleReading? parse(List<int> data) {
    if (data.length >= 8 && data.length <= 14) {
      return _parseKitchen(data);
    }
    if (data.length > 14) {
      return _parseCoffee(data);
    }
    return null;
  }

  /// 8-byte kitchen frame:
  ///   AC | type | flag | w2 w1 w0 | unit | checksum
  /// type: 0xCA stable, 0xCE live, 0xCC unit
  static ParsedScaleReading? _parseKitchen(List<int> data) {
    if ((data[0] & 0xFF) != 0xAC) return null;
    final int type = data[1] & 0xFF;
    if (type != 0xCA && type != 0xCE && type != 0xCC) return null;
    final int sum =
        ((data[2] & 0xFF) +
            (data[3] & 0xFF) +
            (data[4] & 0xFF) +
            (data[5] & 0xFF) +
            (data[6] & 0xFF)) &
        0xFF;
    if (sum != (data[7] & 0xFF)) return null;

    final int flag = data[2] & 0xFF;
    final bool negative = (flag & 0x01) != 0;
    final int precision = (flag >> 1) & 0x07;
    final int magnitude =
        ((data[3] & 0xFF) << 16) | ((data[4] & 0xFF) << 8) | (data[5] & 0xFF);
    final int unit = data[6] & 0xFF;
    final double value = magnitude / math.pow(10, precision).toDouble();
    final double? grams = _toGrams(negative ? -value : value, unit);
    if (grams == null || !grams.isFinite) return null;

    return ParsedScaleReading(
      grams: grams,
      stable: type == 0xCA,
      unitChanged: type == 0xCC,
      unit: unit,
      frame: 'kitchen',
      raw: List<int>.unmodifiable(data),
    );
  }

  /// Long coffee-scale frame (> 14 bytes):
  ///   [2] status (high nibble sign: 0x8 or 0xC -> negative, low nibble == 1 -> stable)
  ///   [3..6] 28-bit magnitude, grams = magnitude / 1000
  ///
  /// For confirmed 20-byte `AC 40` MY_SCALE frames, byte 19 must equal
  /// `sum(bytes[2..18]) & 0xFF`. All-zero keep-alive frames are rejected.
  static ParsedScaleReading? _parseCoffee(List<int> data) {
    bool allZero = true;
    for (final int b in data) {
      if ((b & 0xFF) != 0) {
        allZero = false;
        break;
      }
    }
    if (allZero) return null;

    final int b0 = data[0] & 0xFF;
    final int b1 = data[1] & 0xFF;
    if (b0 == 0xAC && b1 == 0x40) {
      if (data.length != 20) return null;
      int sum = 0;
      for (int i = 2; i <= 18; i++) {
        sum += data[i] & 0xFF;
      }
      if ((sum & 0xFF) != (data[19] & 0xFF)) {
        return null;
      }
    } else if (b0 != 0x00 || b1 != 0x00) {
      return null;
    }

    final int status = data[2] & 0xFF;
    final bool stable = (status & 0x0F) == 0x01;
    final int signNibble = status >> 4;
    final bool negative = signNibble == 0x8 || signNibble == 0xC;
    final int magnitude =
        ((data[3] & 0x0F) << 24) |
        ((data[4] & 0xFF) << 16) |
        ((data[5] & 0xFF) << 8) |
        (data[6] & 0xFF);
    final double grams = magnitude / 1000.0;
    if (!grams.isFinite) return null;

    return ParsedScaleReading(
      grams: negative ? -grams : grams,
      stable: stable,
      frame: 'coffee',
      raw: List<int>.unmodifiable(data),
    );
  }

  static double? _toGrams(double value, int unit) {
    switch (unit) {
      case 0: // g
        return value;
      case 1: // ml water
      case 5: // ml milk (approximate)
        return value;
      case 2: // lb
        return value * 453.59237;
      case 3: // oz
        return value * 28.349523;
      case 4: // mg
        return value / 1000.0;
      case 6: // fl oz water
      case 7: // fl oz milk
        return value * 29.57353;
      default:
        return null;
    }
  }

  static String hex(List<int> data) => data
      .map((int b) => (b & 0xFF).toRadixString(16).padLeft(2, '0').toUpperCase())
      .join(' ');

  static String describeUnit(int unit) {
    switch (unit) {
      case 0:
        return 'g';
      case 1:
        return 'ml';
      case 2:
        return 'lb';
      case 3:
        return 'oz';
      case 4:
        return 'mg';
      case 5:
        return 'ml milk';
      case 6:
        return 'fl oz';
      case 7:
        return 'fl oz milk';
      default:
        return 'unit $unit';
    }
  }
}
