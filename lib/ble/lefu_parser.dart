import 'icomon_parser.dart';

/// Parser for Lefu / Unique Health (`com.lefu.xin`) kitchen and coffee scale
/// BLE notifications on service `0000FFF0` / characteristics `0000FFF2`,
/// `0000FFF4` (and fallback notifiable characteristics in `FFF0`).
///
/// Mirrors Crema's `LefuParser`.
abstract class LefuParser {
  static const String serviceUuid = '0000fff0-0000-1000-8000-00805f9b34fb';
  static const String notifyUuid = '0000fff2-0000-1000-8000-00805f9b34fb';
  static const String writeUuid = '0000fff1-0000-1000-8000-00805f9b34fb';
  static const String altNotifyUuid = '0000fff4-0000-1000-8000-00805f9b34fb';

  static const int frameWeight = 0x12;

  /// Parses a Lefu `0x12` weight notification frame.
  ///
  /// Layout:
  ///   [0]     0x12 frame header
  ///   [1]     sub-header / reserved
  ///   [2]     state byte 1 (bit 4 = negative, bits 2..3: 0x04 = stable)
  ///   [3]     state byte 2 (bit 0 = food mode, bit 6 = power off, bit 7 = done)
  ///   [4..5]  weight magnitude, 16-bit little-endian
  ///   [6]     unit code (`UnitUtil.unitKorre2PPUnit`)
  ///   [7]     food number
  ///
  /// [divisor] defaults to `10.0` for 0.1 g resolution scales.
  static ParsedScaleReading? parse(List<int> data, {double divisor = 10.0}) {
    if (data.length < 8) return null;
    if ((data[0] & 0xFF) != frameWeight) return null;
    if (!divisor.isFinite || divisor <= 0) return null;

    final int state1 = data[2] & 0xFF;
    final bool negative = (state1 & 0x10) == 0x10;
    final int weightState = state1 & 0x0C;
    final bool stable = weightState == 0x04;

    final int rawMagnitude = ((data[5] & 0xFF) << 8) | (data[4] & 0xFF);
    final int unitCode = data[6] & 0xFF;
    final double rawValue = rawMagnitude / divisor;
    final double? grams = _toGrams(negative ? -rawValue : rawValue, unitCode);
    if (grams == null || !grams.isFinite) return null;

    return ParsedScaleReading(
      grams: grams,
      stable: stable,
      unit: _toCanonicalUnit(unitCode),
      frame: 'lefu',
      raw: List<int>.unmodifiable(data),
    );
  }

  /// Converts a raw value in Lefu unit code to grams.
  static double? _toGrams(double value, int lefuUnit) {
    switch (lefuUnit) {
      case 0: // Unit_KG
        return value * 1000.0;
      case 1: // Unit_LB
      case 6: // PPUnitLBOZ
        return value * 453.59237;
      case 2: // PPUnitJin (500 g)
        return value * 500.0;
      case 3: // PPUnitST
      case 4: // PPUnitST_LB
        return value * 6350.29318;
      case 5: // PPUnitG
        return value;
      case 7: // PPUnitOZ
        return value * 28.349523;
      case 8: // PPUnitMLWater
      case 9: // PPUnitMLMilk (approximate)
        return value;
      case 10: // PPUnitFL_OZ_WATER
      case 11: // PPUnitFL_OZ_MILK (approximate)
        return value * 29.57353;
      default:
        return null;
    }
  }

  /// Maps Lefu unit codes (`UnitUtil.unitKorre2PPUnit`) to canonical unit
  /// codes shared with [IcomonParser].
  static int _toCanonicalUnit(int lefuUnit) {
    switch (lefuUnit) {
      case 5: // g
        return 0;
      case 8: // ml water
        return 1;
      case 1: // lb
      case 6: // lb:oz
        return 2;
      case 7: // oz
        return 3;
      case 9: // ml milk
        return 5;
      case 10: // fl oz water
        return 6;
      case 11: // fl oz milk
        return 7;
      default:
        return 0;
    }
  }

  static String hex(List<int> data) => data
      .map((int b) => (b & 0xFF).toRadixString(16).padLeft(2, '0').toUpperCase())
      .join(' ');

  static String describeUnit(int lefuUnit) {
    switch (lefuUnit) {
      case 0:
        return 'kg';
      case 1:
        return 'lb';
      case 2:
        return 'jin';
      case 3:
        return 'st';
      case 4:
        return 'st:lb';
      case 5:
        return 'g';
      case 6:
        return 'lb:oz';
      case 7:
        return 'oz';
      case 8:
        return 'ml';
      case 9:
        return 'ml milk';
      case 10:
        return 'fl oz';
      case 11:
        return 'fl oz milk';
      default:
        return 'unit $lefuUnit';
    }
  }
}
