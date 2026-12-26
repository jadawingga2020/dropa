import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'ble_models.dart';

/// Outcome of writing + sharing an export.
class BleExportResult {
  const BleExportResult({
    required this.path,
    required this.shared,
    this.shareError,
  });

  final String path;
  final bool shared;
  final String? shareError;
}

/// Boundary so tests can verify export contents without touching platform
/// plugins or the share sheet.
abstract class BleExportStore {
  Future<BleExportResult> saveAndShare({
    required String fileName,
    required String content,
    required String subject,
  });
}

/// Writes the JSON export into the app documents folder and opens the system
/// share sheet. If sharing fails the file still exists and the path is
/// reported back to the UI.
class DeviceBleExportStore implements BleExportStore {
  const DeviceBleExportStore();

  @override
  Future<BleExportResult> saveAndShare({
    required String fileName,
    required String content,
    required String subject,
  }) async {
    final Directory base = await getApplicationDocumentsDirectory();
    final Directory dir = Directory(
      '${base.path}${Platform.pathSeparator}ble_exports',
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final File file = File('${dir.path}${Platform.pathSeparator}$fileName');
    await file.writeAsString(content, flush: true);
    String? shareError;
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[
            XFile(file.path, mimeType: 'application/json'),
          ],
          subject: subject,
          text: 'DROPA BLE raw packet log (passive observation)',
        ),
      );
    } catch (error) {
      shareError = error.toString();
    }
    return BleExportResult(
      path: file.path,
      shared: shareError == null,
      shareError: shareError,
    );
  }
}

/// Builds the exportable JSON document: device identity, full GATT map,
/// metadata, the link log (connect / link-loss time + reason / automatic
/// reconnect steps) and every recorded raw packet in hex/bytes. No weight is
/// derived or written because the packet format is not verified yet.
String buildBleExportJson({
  required BleDeviceInfo device,
  required List<BleServiceInfo> services,
  required List<BleRawPacket> packets,
  required DateTime exportedAt,
  List<BleLinkLogEntry> linkLog = const <BleLinkLogEntry>[],
  int droppedPackets = 0,
}) {
  final Map<String, Object?> document = <String, Object?>{
    'format': 'dropa-ble-log',
    'version': 2,
    'exportedAt': exportedAt.toUtc().toIso8601String(),
    'note':
        'Passive observation log from DROPA. No custom write commands were '
        'sent to the scale. Only standard GATT discovery and notification / '
        'indication subscription on FFB0/FFB2 are used; the F000FFC0 '
        'firmware-update service is never read, written or subscribed, and '
        'other characteristics are not read automatically. Packets are raw '
        'and unparsed; no weight is derived until the packet format is '
        'verified.',
    'device': <String, Object?>{
      'id': device.id,
      'name': device.name,
      'rssi': device.rssi,
    },
    'services': <Map<String, Object?>>[
      for (final BleServiceInfo service in services)
        <String, Object?>{
          'uuid': service.uuid,
          'characteristics': <Map<String, Object?>>[
            for (final BleCharacteristicInfo characteristic
                in service.characteristics)
              <String, Object?>{
                'uuid': characteristic.uuid,
                'properties': characteristic.properties,
              },
          ],
        },
    ],
    'linkLog': <Map<String, Object?>>[
      for (final BleLinkLogEntry entry in linkLog)
        <String, Object?>{
          'timestamp': entry.timestamp.toUtc().toIso8601String(),
          'event': entry.kind.name,
          'reason': entry.reason,
          if (entry.attempt != null) 'attempt': entry.attempt,
        },
    ],
    'packetCount': packets.length,
    'droppedPackets': droppedPackets,
    'packets': <Map<String, Object?>>[
      for (final BleRawPacket packet in packets)
        <String, Object?>{
          'seq': packet.seq,
          'timestamp': packet.timestamp.toUtc().toIso8601String(),
          'source': packet.source.name,
          'serviceUuid': packet.serviceUuid,
          'characteristicUuid': packet.characteristicUuid,
          'length': packet.bytes.length,
          'hex': packet.hexSpaced,
          'bytes': packet.bytes,
        },
    ],
  };
  return const JsonEncoder.withIndent('  ').convert(document);
}
