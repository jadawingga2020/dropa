import 'icomon_parser.dart';

/// Parser for TIMEMORE Black Mirror Bluetooth coffee scales on service
/// `0000181D` / characteristic `00002A9D`.
///
/// Mirrors Crema's `TimemoreParser`.
abstract class TimemoreParser {
  static const String serviceUuid = '0000181d-0000-1000-8000-00805f9b34fb';
  static const String notifyUuid = '00002a9d-0000-1000-8000-00805f9b34fb';
  static const String controlUuid = '553f4e49-bf21-4468-9c6c-0e4fb5b17697';

  /// Parses a TIMEMORE `2A9D` weight notification frame.
  ///
  /// Layout (`com.timemore.blackmirror.a.h.b`):
  ///   [0]     mode/flags (0x02 = dual-sensor scale)
  ///   [1..4]  totalWeight as 32-bit signed little-endian int (0.1 g units)
  ///   [5..8]  optional downWeight when [0] == 0x02 (0.1 g units)
  static ParsedScaleReading? parse(List<int> data) {
    if (data.length < 5) return null;

    final int rawTotal = _readInt32LE(data, 1);
    final double grams = rawTotal / 10.0;
    if (!grams.isFinite) return null;

    return ParsedScaleReading(
      grams: grams,
      stable: true,
      unit: 0, // g
      frame: 'timemore',
      raw: List<int>.unmodifiable(data),
    );
  }

  static int _readInt32LE(List<int> data, int offset) {
    final int value =
        ((data[offset + 3] & 0xFF) << 24) |
        ((data[offset + 2] & 0xFF) << 16) |
        ((data[offset + 1] & 0xFF) << 8) |
        (data[offset] & 0xFF);
    return value.toSigned(32);
  }

  static String hex(List<int> data) => data
      .map((int b) => (b & 0xFF).toRadixString(16).padLeft(2, '0').toUpperCase())
      .join(' ');
}
