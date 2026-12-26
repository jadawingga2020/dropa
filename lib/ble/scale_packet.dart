import 'package:flutter/foundation.dart';

/// Length in bytes of one MY_SCALE `FFB2` notification packet.
const int kScaleFfb2PacketLength = 20;

/// Header byte 0 of the confirmed MY_SCALE `FFB2` packet format.
const int kScaleFfb2Header0 = 0xAC;

/// Header byte 1 of the confirmed MY_SCALE `FFB2` packet format.
const int kScaleFfb2Header1 = 0x40;

/// One decoded MY_SCALE `FFB2` weight reading.
///
/// Only the confirmed format is decoded: 20 bytes, header `AC 40`, byte 2 is
/// `1` for a stable reading and `0` for a changing reading, bytes 3..6 are a
/// big-endian uint32 weight in milligrams and byte 19 is the sum of bytes
/// 2..18 modulo 256. Negative values and other units are unconfirmed and are
/// never guessed.
@immutable
class ScaleFfb2Reading {
  const ScaleFfb2Reading({
    required this.milligrams,
    required this.grams,
    required this.stable,
  });

  /// Weight in milligrams as encoded by bytes 3..6 (uint32 big-endian).
  final int milligrams;

  /// [milligrams] converted to grams.
  final double grams;

  /// `true` only when byte 2 is `1` (the scale reports a stable reading).
  final bool stable;

  @override
  bool operator ==(Object other) =>
      other is ScaleFfb2Reading &&
      other.milligrams == milligrams &&
      other.stable == stable;

  @override
  int get hashCode => Object.hash(milligrams, stable);

  @override
  String toString() =>
      'ScaleFfb2Reading(${grams.toStringAsFixed(2)} g, '
      'stable: $stable)';
}

/// Decodes a raw `FFB0/FFB2` notification using the confirmed MY_SCALE format.
///
/// Returns `null` for anything that is not a valid confirmed frame:
///  * wrong length (must be exactly [kScaleFfb2PacketLength] bytes);
///  * wrong header (bytes 0..1 must be `AC 40`);
///  * wrong checksum (byte 19 must equal sum(bytes 2..18) mod 256).
///
/// All-zero keep-alive frames are rejected by the header check. Byte 2 is not
/// used as a drop rule: any value other than `1` is reported as not stable.
/// Byte 18 is covered by the checksum and otherwise ignored because its meaning
/// is unconfirmed.
ScaleFfb2Reading? decodeScaleFfb2(List<int> bytes) {
  if (bytes.length != kScaleFfb2PacketLength) {
    return null;
  }
  if ((bytes[0] & 0xFF) != kScaleFfb2Header0 ||
      (bytes[1] & 0xFF) != kScaleFfb2Header1) {
    return null;
  }
  int sum = 0;
  for (int i = 2; i <= 18; i++) {
    sum += bytes[i] & 0xFF;
  }
  if ((sum & 0xFF) != (bytes[19] & 0xFF)) {
    return null;
  }
  final int milligrams =
      ((bytes[3] & 0xFF) << 24) |
      ((bytes[4] & 0xFF) << 16) |
      ((bytes[5] & 0xFF) << 8) |
      (bytes[6] & 0xFF);
  return ScaleFfb2Reading(
    milligrams: milligrams,
    grams: milligrams / 1000.0,
    stable: (bytes[2] & 0xFF) == 1,
  );
}

/// One real sample recorded by [BleConnectController] from decoded `FFB2`
/// readings: elapsed time since the first valid reading of the session, the
/// weight and the smoothed flow at that moment.
///
/// Real samples are kept completely separate from Demo Mode history.
@immutable
class ScaleSample {
  const ScaleSample({
    required this.elapsed,
    required this.grams,
    required this.flowGramsPerSecond,
  });

  final Duration elapsed;
  final double grams;
  final double flowGramsPerSecond;

  @override
  bool operator ==(Object other) =>
      other is ScaleSample &&
      other.elapsed == elapsed &&
      other.grams == grams &&
      other.flowGramsPerSecond == flowGramsPerSecond;

  @override
  int get hashCode => Object.hash(elapsed, grams, flowGramsPerSecond);
}
