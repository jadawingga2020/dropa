import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' show GlobalKey;
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'brew_journal_models.dart';

/// Input payload passed to the background isolate to encode RGBA bytes to JPEG.
class JpegEncodeRequest {
  const JpegEncodeRequest({
    required this.rgbaBytes,
    required this.width,
    required this.height,
    required this.quality,
    required this.bgR,
    required this.bgG,
    required this.bgB,
  });

  final Uint8List rgbaBytes;
  final int width;
  final int height;
  final int quality;
  final int bgR;
  final int bgG;
  final int bgB;
}

/// Encodes straight RGBA pixels onto a solid background color as JPEG bytes.
Uint8List encodeRgbaToJpeg(JpegEncodeRequest req) {
  final img.Image decoded = img.Image.fromBytes(
    width: req.width,
    height: req.height,
    bytes: req.rgbaBytes.buffer,
    bytesOffset: req.rgbaBytes.offsetInBytes,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
  final img.Image flattened = img.Image(
    width: req.width,
    height: req.height,
    numChannels: 3,
  );
  img.fill(flattened, color: img.ColorRgb8(req.bgR, req.bgG, req.bgB));
  img.compositeImage(flattened, decoded);
  return Uint8List.fromList(img.encodeJpg(flattened, quality: req.quality));
}

/// Public convenience wrapper around [encodeRgbaToJpeg] (also used by tests).
Uint8List encodeRgbaBytesToJpeg({
  required Uint8List rgbaBytes,
  required int width,
  required int height,
  int quality = 92,
  int bgR = 14,
  int bgG = 14,
  int bgB = 17,
}) {
  return encodeRgbaToJpeg(
    JpegEncodeRequest(
      rgbaBytes: rgbaBytes,
      width: width,
      height: height,
      quality: quality.clamp(60, 100),
      bgR: bgR.clamp(0, 255),
      bgG: bgG.clamp(0, 255),
      bgB: bgB.clamp(0, 255),
    ),
  );
}

/// Result of writing/sharing a generated JPG brew card.
class BrewCardExportResult {
  const BrewCardExportResult({
    required this.path,
    required this.bytesLength,
    required this.shared,
    this.shareError,
  });

  final String path;
  final int bytesLength;
  final bool shared;
  final String? shareError;
}

/// Testable boundary for saving and sharing JPG brew cards.
abstract class BrewCardExportStore {
  Future<BrewCardExportResult> saveJpeg({
    required Uint8List jpegBytes,
    required String baseName,
    required String subject,
    required bool share,
  });
}

/// Production implementation: writes JPEG under app `brew_cards/` and
/// optionally opens the system share sheet (`image/jpeg`).
class DeviceBrewCardExportStore implements BrewCardExportStore {
  const DeviceBrewCardExportStore();

  @override
  Future<BrewCardExportResult> saveJpeg({
    required Uint8List jpegBytes,
    required String baseName,
    required String subject,
    required bool share,
  }) async {
    final Directory base = share
        ? await getTemporaryDirectory()
        : await getApplicationDocumentsDirectory();
    final Directory dir = Directory(
      '${base.path}${Platform.pathSeparator}brew_cards',
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final DateTime now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final String stamp =
        '${now.year}${two(now.month)}${two(now.day)}_'
        '${two(now.hour)}${two(now.minute)}${two(now.second)}';
    final String safe = safeJournalFileToken(baseName);
    final String fileName = 'dropa_brew_${safe}_$stamp.jpg';
    final File file = File('${dir.path}${Platform.pathSeparator}$fileName');
    final String resolvedDir = dir.resolveSymbolicLinksSync();
    if (!file.parent.path.startsWith(dir.path) ||
        !resolvedDir.endsWith('brew_cards')) {
      throw StateError('ตำแหน่งไฟล์การ์ดไม่ปลอดภัย');
    }
    await file.writeAsBytes(jpegBytes, flush: true);

    String? shareError;
    if (share) {
      try {
        await SharePlus.instance.share(
          ShareParams(
            files: <XFile>[XFile(file.path, mimeType: 'image/jpeg')],
            subject: subject,
            text: subject,
          ),
        );
      } catch (error) {
        shareError = error.toString();
      }
    }
    return BrewCardExportResult(
      path: file.path,
      bytesLength: jpegBytes.length,
      shared: share && shareError == null,
      shareError: shareError,
    );
  }
}

/// Captures a [RepaintBoundary] identified by [boundaryKey] into JPEG bytes.
Future<Uint8List> captureBoundaryAsJpeg(
  GlobalKey boundaryKey, {
  double pixelRatio = 3.0,
  int quality = 92,
  ui.Color backgroundColor = const ui.Color(0xFF0E0E11),
}) async {
  final Object? renderObject = boundaryKey.currentContext?.findRenderObject();
  if (renderObject is! RenderRepaintBoundary) {
    throw StateError('ไม่พบการ์ดสำหรับบันทึกเป็นรูปภาพ');
  }
  final ui.Image image = await renderObject.toImage(
    pixelRatio: pixelRatio.clamp(1.0, 4.0),
  );
  if (image.width > 4096 || image.height > 4096) {
    image.dispose();
    throw StateError('ขนาดการ์ดใหญ่เกินกำหนด');
  }
  try {
    final ByteData? byteData = await image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    if (byteData == null) {
      throw StateError('แปลงรูปภาพไม่สำเร็จ');
    }
    final Uint8List rgba = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
    return await compute(
      encodeRgbaToJpeg,
      JpegEncodeRequest(
        rgbaBytes: rgba,
        width: image.width,
        height: image.height,
        quality: quality.clamp(60, 100),
        bgR: (backgroundColor.r * 255).round().clamp(0, 255),
        bgG: (backgroundColor.g * 255).round().clamp(0, 255),
        bgB: (backgroundColor.b * 255).round().clamp(0, 255),
      ),
    );
  } finally {
    image.dispose();
  }
}
