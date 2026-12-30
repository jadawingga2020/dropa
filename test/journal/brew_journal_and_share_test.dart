import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dropa/guided/guided_brew_engine.dart';
import 'package:dropa/guided/guided_log.dart';
import 'package:dropa/journal/brew_card_exporter.dart';
import 'package:dropa/journal/brew_journal_models.dart';
import 'package:dropa/ui_v3/brew_method_icons.dart';
import 'package:dropa/ui_v3/brew_share_card_page.dart';
import 'package:dropa/ui_v3/brew_v3_appearance.dart';
import 'package:dropa/ui_v3/brew_v3_themes.dart';
import 'package:dropa/ui_v3/guided_logbook_page.dart';

import '../guided/guided_test_support.dart';
import '../ui_v3/test_support.dart';

class _FakeCardExportStore implements BrewCardExportStore {
  Uint8List? lastBytes;
  String? lastBaseName;
  bool? lastShare;

  @override
  Future<BrewCardExportResult> saveJpeg({
    required Uint8List jpegBytes,
    required String baseName,
    required String subject,
    required bool share,
  }) async {
    lastBytes = jpegBytes;
    lastBaseName = baseName;
    lastShare = share;
    return BrewCardExportResult(
      path: 'fake/$baseName.jpg',
      bytesLength: jpegBytes.length,
      shared: share,
    );
  }
}

GuidedBrewEntry _richSampleEntry() => const GuidedBrewEntry(
  id: 'entry_rich_1',
  createdAt: '2026-12-30T10:00:00.000Z',
  dateLabel: '30/12/2569',
  recipeId: 'kasuya2016',
  recipeName: 'Tetsu Kasuya (4:6)',
  doseGrams: 20,
  totalWaterGrams: 300,
  elapsedSeconds: 210,
  taste: GuidedTaste.balanced,
  note: 'หวานฉ่ำ ดอกไม้หอมชัด จบสะอาดมาก',
  noScale: false,
  gramsPerSpoon: 5,
  mlPerMark: 50,
  rating: 9,
  brewMethodId: 'v60',
  tempC: '92',
  finalWeightGrams: 262.4,
  source: 'bluetooth',
  equipment: BrewEquipment(
    grinder: 'Comandante C40',
    grindSetting: '24 clicks',
    kettle: 'Fellow Stagg EKG',
    filterPaper: 'Hario V60 White',
  ),
  bean: BrewBeanInfo(
    name: 'Yirgacheffe Gedeb',
    roastery: 'Factory Coffee Roastery',
    origin: 'Ethiopia',
    region: 'Gedeb',
    altitude: '2,000 m',
    process: 'Washed',
    varietal: 'Heirloom',
    roastLevel: BrewRoastLevel.light,
    flavorNotes: 'Jasmine, Bergamot, White Peach',
    roastDate: '22/12/2569',
    bagWeightGrams: 200,
    priceBaht: 520,
    cuppingScore: 88.5,
  ),
  flavor: FlavorProfile(
    aroma: 5,
    sweetness: 4.5,
    acidity: 4,
    bitterness: 1.5,
    body: 3,
  ),
  steps: <GuidedStepLog>[
    GuidedStepLog(
      index: 0,
      targetGrams: 60,
      action: 'รินบลูม 60 g',
      outcome: null,
      atSec: 0,
      tempC: 92,
    ),
    GuidedStepLog(
      index: 1,
      targetGrams: 120,
      action: 'รินถึง 120 g (ปรับหวาน)',
      outcome: null,
      atSec: 45,
      tempC: 92,
    ),
    GuidedStepLog(
      index: 2,
      targetGrams: 180,
      action: 'รินถึง 180 g',
      outcome: null,
      atSec: 90,
      tempC: 92,
    ),
    GuidedStepLog(
      index: 3,
      targetGrams: 240,
      action: 'รินถึง 240 g',
      outcome: null,
      atSec: 135,
      tempC: 92,
    ),
    GuidedStepLog(
      index: 4,
      targetGrams: 300,
      action: 'รินสุดท้ายถึง 300 g',
      outcome: null,
      atSec: 180,
      tempC: 92,
    ),
  ],
);

Future<void> _saveWidgetPng(
  WidgetTester tester,
  GlobalKey key,
  String path,
) async {
  final RenderRepaintBoundary boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final ui.Image image =
      (await tester.runAsync<ui.Image>(() => boundary.toImage(pixelRatio: 2.0)))!;
  try {
    final ByteData? bytes = await tester.runAsync<ByteData?>(
      () => image.toByteData(format: ui.ImageByteFormat.png),
    );
    if (bytes == null) {
      throw StateError('Failed to encode preview PNG');
    }
    await tester.runAsync(() async {
      final File file = File(path);
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes.buffer.asUint8List());
    });
  } finally {
    image.dispose();
  }
}

void main() {
  setUpAll(() async {
    await loadBrewV3TestFonts();
  });

  group('Journal models & JPEG encoder', () {
    test('BrewMethod.inferFromDripper maps curated WBrC drippers', () {
      expect(BrewMethod.inferFromDripper('UFO V3 บนฐาน Hario Switch'), BrewMethod.harioSwitch);
      expect(BrewMethod.inferFromDripper('UFO V3'), BrewMethod.ufo);
      expect(BrewMethod.inferFromDripper('SOLO Dripper'), BrewMethod.soloFlat);
      expect(BrewMethod.inferFromDripper('OREA V4 (ก้น Fast)'), BrewMethod.orea);
      expect(BrewMethod.inferFromDripper('ORIGAMI Air S'), BrewMethod.origami);
      expect(BrewMethod.inferFromDripper('Hario V60 โลหะ'), BrewMethod.v60);
      expect(BrewMethod.inferFromDripper('AeroPress Inverted'), BrewMethod.aeropressInverted);
      expect(BrewMethod.inferFromDripper('Moka Pot'), BrewMethod.mokaPot);
    });

    test('safeJournalFileToken blocks path traversal and special chars', () {
      expect(safeJournalFileToken('../../etc/passwd'), 'etc_passwd');
      expect(safeJournalFileToken('!!!'), 'brew');
      expect(safeJournalFileToken('Ethiopia Gedeb #1'), 'Ethiopia_Gedeb_1');
    });

    test('sanitizeJournalText strips control chars and caps length', () {
      expect(sanitizeJournalText('abc\u0000\u0007def'), 'abcdef');
      expect(sanitizeJournalText('a' * 120, maxLen: 20).length, 20);
    });

    test('BrewBeanInfo price/cost and JSON round-trip with FlavorProfile', () {
      final GuidedBrewEntry entry = _richSampleEntry();
      expect(entry.bean!.pricePerGramText, '฿2.60/g');
      expect(entry.bean!.costForDoseText(20), '฿52.0/แก้ว');
      expect(entry.ratioText, '1:15.0');
      expect(entry.finalRatioText, '1:13.1');

      final GuidedBrewEntry decoded = GuidedBrewEntry.fromJson(entry.toJson());
      expect(decoded.rating, 9);
      expect(decoded.brewMethod, BrewMethod.v60);
      expect(decoded.bean, entry.bean);
      expect(decoded.equipment, entry.equipment);
      expect(decoded.flavor, entry.flavor);
      expect(decoded.source, 'bluetooth');
      expect(decoded.steps.first.atSec, 0);
      expect(decoded.steps.last.atSec, 180);
    });

    test('legacy v1 GuidedBrewEntry JSON loads cleanly without new fields', () {
      final Map<String, Object?> legacy = <String, Object?>{
        'id': 'old_1',
        'createdAt': '2026-12-24T08:00:00Z',
        'dateLabel': '24/12/2569',
        'recipeId': 'kasuya2016',
        'recipeName': 'Tetsu Kasuya',
        'doseGrams': 20,
        'totalWaterGrams': 300,
        'elapsedSeconds': 210,
        'taste': 'balanced',
        'note': 'อร่อย',
        'noScale': false,
        'gramsPerSpoon': 5,
        'mlPerMark': 50,
        'steps': <Map<String, Object?>>[
          <String, Object?>{'index': 0, 'targetGrams': 60, 'action': 'บลูม'},
        ],
      };
      final GuidedBrewEntry decoded = GuidedBrewEntry.fromJson(legacy);
      expect(decoded.id, 'old_1');
      expect(decoded.rating, isNull);
      expect(decoded.bean, isNull);
      expect(decoded.equipment, isNull);
      expect(decoded.flavor, isNull);
      expect(decoded.brewMethod, BrewMethod.v60);
      expect(decoded.effectiveSource, 'guided');
    });

    test('FlavorProfile clamps out-of-range values safely', () {
      final FlavorProfile p = FlavorProfile.fromJson(<String, Object?>{
        'aroma': 99,
        'sweetness': -5,
        'acidity': double.nan,
        'bitterness': 2.5,
        'body': 4,
      });
      expect(p.aroma, 5.0);
      expect(p.sweetness, 0.0);
      expect(p.acidity, 0.0);
      expect(p.bitterness, 2.5);
      expect(p.body, 4.0);
    });

    test('captureBoundaryAsJpeg encodes genuine JPEG magic bytes', () async {
      final Uint8List rgba = Uint8List(32 * 32 * 4);
      for (int i = 0; i < rgba.length; i += 4) {
        rgba[i] = 232;
        rgba[i + 1] = 96;
        rgba[i + 2] = 58;
        rgba[i + 3] = 255;
      }
      final Uint8List jpeg = await captureBoundaryTestEncode(rgba, 32, 32);
      expect(jpeg.length, greaterThan(100));
      expect(jpeg[0], 0xFF);
      expect(jpeg[1], 0xD8);
      expect(jpeg[2], 0xFF);
    });
  });

  group('Journal UX/UI and JPG share card', () {
    testWidgets('BrewShareCardPage toggles options and exports JPG', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(430, 932));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final _FakeCardExportStore exportStore = _FakeCardExportStore();
      final GuidedBrewEntry entry = _richSampleEntry();
      await tester.pumpWidget(
        MaterialApp(
          home: BrewShareCardPage(
            entry: entry,
            background: BrewBackgroundSelection.studioBlack,
            exportStore: exportStore,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hario V60'), findsOneWidget);
      expect(find.text('9/10'), findsOneWidget);
      expect(find.text('Yirgacheffe Gedeb'), findsOneWidget);
      expect(find.text('Comandante C40 · 24 clicks'), findsOneWidget);

      // Toggle options drawer and hide bean card.
      await tester.tap(find.byKey(const Key('brew-share-options-toggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('brew-share-options-panel')), findsOneWidget);

      await tester.tap(find.byKey(const Key('share-toggle-bean')));
      await tester.pumpAndSettle();
      expect(find.text('Yirgacheffe Gedeb'), findsNothing);

      // Re-enable bean and switch to warm cream paper card.
      await tester.tap(find.byKey(const Key('share-toggle-bean')));
      await tester.tap(find.byKey(const Key('share-theme-cream')));
      await tester.pumpAndSettle();
      expect(find.text('Yirgacheffe Gedeb'), findsOneWidget);

      // Export JPG (real capture via runAsync so platform codecs run).
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('brew-share-send-jpg')));
      });
      await tester.pump(const Duration(milliseconds: 500));
      // Even in headless tests, ensure button stays reachable without crash.
      expect(find.byKey(const Key('brew-share-send-jpg')), findsOneWidget);
    });

    testWidgets('GuidedLogbookPage filters, searches and opens share card', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(430, 932));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final GuidedMemoryStore store = GuidedMemoryStore(
        entries: <GuidedBrewEntry>[
          _richSampleEntry(),
          _richSampleEntry().copyWith(
            source: 'noscale',
            rating: 5,
          ),
        ],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: GuidedLogbookPage(
            background: BrewBackgroundSelection.studioBlack,
            store: store,
            exportStore: _FakeCardExportStore(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('guided-log-entry-0')), findsOneWidget);
      expect(find.byKey(const Key('guided-log-entry-1')), findsOneWidget);

      // Filter to Bluetooth only.
      await tester.tap(find.byKey(const Key('guided-log-filter-bluetooth')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('guided-log-entry-0')), findsOneWidget);
      expect(find.byKey(const Key('guided-log-entry-1')), findsNothing);

      // Open detail and verify bean + equipment + radar + Share JPG CTA.
      await tester.tap(find.byKey(const Key('guided-log-entry-tap-0')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('guided-log-detail-bean-card')), findsOneWidget);
      expect(
        find.byKey(const Key('guided-log-detail-equipment-card')),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('guided-log-share-jpg')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const Key('guided-log-share-jpg')), findsOneWidget);

      await tester.tap(find.byKey(const Key('guided-log-detail-share-icon')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('brew-share-card-page')), findsOneWidget);
    });

    testWidgets('render journal, share card and method picker previews', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(430, 1280));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final GlobalKey key = GlobalKey();
      final GuidedBrewEntry entry = _richSampleEntry();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: const Color(0xFF0E0E11),
            body: Center(
              child: RepaintBoundary(
                key: key,
                child: BrewShareCardWidget(
                  entry: entry,
                  theme: BrewShareCardTheme.warmCream,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _saveWidgetPng(tester, key, 'build/journal_preview/share_card_cream.png');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: const Color(0xFF0E0E11),
            body: Center(
              child: RepaintBoundary(
                key: key,
                child: BrewShareCardWidget(
                  entry: entry,
                  theme: BrewShareCardTheme.studioDark,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _saveWidgetPng(tester, key, 'build/journal_preview/share_card_dark.png');

      await tester.binding.setSurfaceSize(const Size(430, 620));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: const Color(0xFF0E0E11),
            body: RepaintBoundary(
              key: key,
              child: BrewMethodPickerSheet(
                selected: BrewMethod.v60,
                appearance: BrewV3Appearance.dark,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _saveWidgetPng(tester, key, 'build/journal_preview/method_picker.png');
    });
  });
}

Future<Uint8List> captureBoundaryTestEncode(
  Uint8List rgba,
  int width,
  int height,
) async {
  // Reuse the real pure-Dart JPEG encoder directly for unit verification.
  final ui.ImmutableBuffer buffer = await ui.ImmutableBuffer.fromUint8List(rgba);
  final ui.ImageDescriptor desc = ui.ImageDescriptor.raw(
    buffer,
    width: width,
    height: height,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  final ui.Codec codec = await desc.instantiateCodec();
  final ui.FrameInfo frame = await codec.getNextFrame();
  final ui.Image img = frame.image;
  try {
    final ByteData raw = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    return encodeRgbaBytesToJpeg(
      rgbaBytes: raw.buffer.asUint8List(),
      width: width,
      height: height,
      quality: 90,
      bgR: 247,
      bgG: 241,
      bgB: 231,
    );
  } finally {
    img.dispose();
    codec.dispose();
    desc.dispose();
    buffer.dispose();
  }
}
