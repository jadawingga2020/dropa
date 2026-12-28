import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dropa/recipes/drip_recipe.dart';
import 'package:dropa/ui_v3/custom_profile_editor_page.dart';

import 'test_support.dart';

const String _outDir = 'build/profile_editor_preview';

DripRecipe _sampleProfile() => const DripRecipe(
  id: 'custom_test_1',
  brewerName: 'V60 ทดสอบ',
  event: 'โปรไฟล์ของฉัน',
  dripper: 'V60',
  doseG: 15,
  waterG: 240,
  ratio: 16,
  tempC: '92',
  totalSec: 160,
  grind: 'ปานกลาง',
  timingEstimated: false,
  steps: <DripRecipeStep>[
    DripRecipeStep(atSec: 0, pourToG: 60, tempC: null, action: 'บลูมกาแฟ'),
    DripRecipeStep(atSec: 30, pourToG: 180, tempC: null, action: 'รินรอบที่ 2'),
    DripRecipeStep(atSec: 90, pourToG: 240, tempC: null, action: 'รินรอบที่ 3'),
  ],
  noteTh: '',
  sources: <String>['โปรไฟล์ของผู้ใช้'],
  isCustom: true,
);

Future<void> _capture(
  WidgetTester tester,
  GlobalKey key,
  String fileName,
) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  late Uint8List bytes;
  await tester.runAsync(() async {
    final RenderRepaintBoundary boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final ui.Image image = await boundary.toImage(pixelRatio: 2.0);
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    bytes = data!.buffer.asUint8List();
    image.dispose();
  });
  final File file = File('$_outDir\\$fileName');
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(bytes);
}

void main() {
  setUpAll(() async {
    await loadBrewV3TestFonts();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('render seconds and min:sec modes', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final GlobalKey captureKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          key: captureKey,
          child: CustomProfileEditorPage(
            initialProfile: _sampleProfile(),
            title: 'แก้ไขโปรไฟล์',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('(02:40)'), findsOneWidget);
    expect(find.text('(01:30)'), findsOneWidget);
    await _capture(tester, captureKey, 'profile_editor_sec.png');

    await tester.ensureVisible(find.byKey(const Key('profile-time-unit-minsec')));
    await tester.tap(find.byKey(const Key('profile-time-unit-minsec')));
    await tester.pumpAndSettle();
    await _capture(tester, captureKey, 'profile_editor_minsec.png');
  });

  testWidgets(
    'time unit toggles between seconds and min:sec, converts both ways, '
    'validates seconds 0..59, adds step, persists preference, and saves '
    'exact integer seconds',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      DripRecipe? savedResult;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (BuildContext context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    savedResult = await Navigator.of(context).push<DripRecipe>(
                      MaterialPageRoute<DripRecipe>(
                        builder: (_) => CustomProfileEditorPage(
                          initialProfile: _sampleProfile(),
                          title: 'แก้ไขโปรไฟล์',
                        ),
                      ),
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final Finder listFinder = find.byKey(const Key('profile-editor-list'));
      final Finder scrollableFinder = find
          .descendant(of: listFinder, matching: find.byType(Scrollable))
          .first;

      Future<void> scrollTo(Finder target, {double delta = 200}) async {
        await tester.scrollUntilVisible(
          target,
          delta,
          scrollable: scrollableFinder,
        );
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
      }

      // Switch to minutes:seconds mode.
      await scrollTo(find.byKey(const Key('profile-time-unit-minsec')));
      await tester.tap(find.byKey(const Key('profile-time-unit-minsec')));
      await tester.pumpAndSettle();

      // Verify automatic conversion.
      await scrollTo(
        find.byKey(const Key('profile-field-total-min')),
        delta: -200,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('profile-field-total-min')))
            .controller!
            .text,
        '2',
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('profile-field-total-sec')))
            .controller!
            .text,
        '40',
      );
      await scrollTo(find.byKey(const Key('profile-step-at-min-2')));
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('profile-step-at-min-2')))
            .controller!
            .text,
        '1',
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('profile-step-at-sec-2')))
            .controller!
            .text,
        '30',
      );
      expect(find.text('(90 วิ)'), findsOneWidget);

      // Reject invalid seconds >= 60 in min:sec mode.
      await tester.enterText(find.byKey(const Key('profile-step-at-sec-2')), '75');
      await tester.pump();
      await tester.tap(find.byKey(const Key('profile-save-button')));
      await tester.pumpAndSettle();
      await scrollTo(find.byKey(const Key('profile-editor-error')));
      expect(find.byKey(const Key('profile-editor-error')), findsOneWidget);
      expect(find.textContaining('0–59'), findsOneWidget);

      // Fix step 3 to 1:45 (105 s) and total time to 2:30 (150 s).
      await scrollTo(find.byKey(const Key('profile-step-at-min-2')), delta: -200);
      await tester.enterText(find.byKey(const Key('profile-step-at-min-2')), '1');
      await tester.enterText(find.byKey(const Key('profile-step-at-sec-2')), '45');
      await scrollTo(
        find.byKey(const Key('profile-field-total-min')),
        delta: -200,
      );
      await tester.enterText(find.byKey(const Key('profile-field-total-min')), '2');
      await tester.enterText(find.byKey(const Key('profile-field-total-sec')), '30');
      await tester.pump();

      // Switch back to seconds mode and verify reverse conversion.
      await scrollTo(find.byKey(const Key('profile-time-unit-sec')));
      await tester.tap(find.byKey(const Key('profile-time-unit-sec')));
      await tester.pumpAndSettle();
      await scrollTo(
        find.byKey(const Key('profile-field-total')),
        delta: -200,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('profile-field-total')))
            .controller!
            .text,
        '150',
      );
      await scrollTo(find.byKey(const Key('profile-step-at-2')));
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('profile-step-at-2')))
            .controller!
            .text,
        '105',
      );

      // Switch back to min:sec and add a step (auto-fills 105+30 = 135 s = 2:15).
      await scrollTo(
        find.byKey(const Key('profile-time-unit-minsec')),
        delta: -200,
      );
      await tester.tap(find.byKey(const Key('profile-time-unit-minsec')));
      await tester.pumpAndSettle();
      await scrollTo(find.byKey(const Key('profile-add-step')), delta: -200);
      await tester.tap(find.byKey(const Key('profile-add-step')));
      await tester.pumpAndSettle();
      await scrollTo(find.byKey(const Key('profile-step-at-min-3')));
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('profile-step-at-min-3')))
            .controller!
            .text,
        '2',
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('profile-step-at-sec-3')))
            .controller!
            .text,
        '15',
      );

      // Set step 4 target to total water (240 g), save, and verify exact seconds.
      await tester.enterText(
        find.byKey(const Key('profile-step-target-3')),
        '240',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('profile-save-button')));
      await tester.pumpAndSettle();

      expect(savedResult, isNotNull);
      expect(savedResult!.totalSec, 150);
      expect(savedResult!.steps[0].atSec, 0);
      expect(savedResult!.steps[1].atSec, 30);
      expect(savedResult!.steps[2].atSec, 105);
      expect(savedResult!.steps[3].atSec, 135);

      // Reopening restores the saved min:sec preference.
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await scrollTo(find.byKey(const Key('profile-step-at-min-2')));
      expect(find.byKey(const Key('profile-step-at-min-2')), findsOneWidget);
      expect(find.byKey(const Key('profile-step-at-sec-2')), findsOneWidget);
    },
  );
}
