import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dropa/ui_v3/brew_v3_appearance.dart';
import 'package:dropa/ui_v3/brew_v3_themes.dart';
import 'package:dropa/ui_v3/brew_v3_tokens.dart';

/// Paints [painter] onto an offscreen image and returns its raw RGBA pixels.
Future<Uint8List> _paintPixels(
  WidgetTester tester,
  BrewBackgroundPainter painter,
  Size size,
) async {
  late Uint8List pixels;
  await tester.runAsync(() async {
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder, Offset.zero & size);
    painter.paint(canvas, size);
    final ui.Picture picture = recorder.endRecording();
    final ui.Image image = await picture.toImage(
      size.width.round(),
      size.height.round(),
    );
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    pixels = data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    image.dispose();
    picture.dispose();
  });
  return pixels;
}

List<int> _pixel(Uint8List pixels, int width, int x, int y) {
  final int offset = (y * width + x) * 4;
  return <int>[
    pixels[offset],
    pixels[offset + 1],
    pixels[offset + 2],
    pixels[offset + 3],
  ];
}

void _expectRgb(List<int> actual, List<int> expected, {int tolerance = 2}) {
  expect(actual[3], 255, reason: 'alpha');
  for (int channel = 0; channel < 3; channel++) {
    expect(
      actual[channel],
      closeTo(expected[channel], tolerance),
      reason: 'channel $channel of $actual vs $expected',
    );
  }
}

void main() {
  test('the 10 themes match docs/DROPA_THEMES.md', () {
    expect(kBrewBackgroundThemes, hasLength(10));
    expect(
      kBrewBackgroundThemes.map((BrewBackgroundTheme t) => t.id).toList(),
      <int>[1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
    );
    expect(
      kBrewBackgroundThemes.map((BrewBackgroundTheme t) => t.name).toList(),
      <String>[
        'สตูดิโอดำ',
        'ดำดุดัน',
        'Aurora',
        'Matcha',
        'Y2K Grid',
        'ลาเต้',
        'คั่วเข้ม',
        'มหาสมุทร',
        'ซันเซ็ต',
        'ซากุระ',
      ],
    );
    expect(
      kBrewBackgroundThemes
          .map((BrewBackgroundTheme t) => t.isLight)
          .toList(),
      <bool>[false, false, false, true, false, true, false, false, false, true],
    );
    expect(kBrewV3DefaultThemeId, 1);
    expect(brewBackgroundThemeById(999).id, 1);
    expect(brewBackgroundThemeById(4).name, 'Matcha');

    // Default selection is theme 1 ("สตูดิโอดำ"), dark.
    const BrewBackgroundSelection initial =
        BrewBackgroundSelection.studioBlack;
    expect(initial.mode, BrewBackgroundMode.theme);
    expect(initial.themeId, 1);
    expect(initial.isLight, isFalse);
    expect(initial.baseColor, const Color(0xFF050506));
  });

  test('theme layers follow the spec (first entry on top)', () {
    // 1: radial ellipse at 50%,0%: #5A5348 -> #050506 at 68%.
    final BrewBackgroundTheme studio = brewBackgroundThemeById(1);
    expect(studio.layers, hasLength(1));
    final BrewRadialEllipseLayer ellipse =
        studio.layers.single as BrewRadialEllipseLayer;
    expect(ellipse.xPercent, 50);
    expect(ellipse.yPercent, 0);
    expect(
      ellipse.colors,
      const <Color>[Color(0xFF5A5348), Color(0xFF050506)],
    );
    expect(ellipse.stops, const <double>[0.0, 0.68]);

    // 2: glow(50%,108%,#8A2408) on top of solid #070708.
    final BrewBackgroundTheme bold = brewBackgroundThemeById(2);
    final BrewGlowLayer boldGlow = bold.layers[0] as BrewGlowLayer;
    expect(boldGlow.xPercent, 50);
    expect(boldGlow.yPercent, 108);
    expect(boldGlow.color, const Color(0xFF8A2408));
    final BrewSolidLayer boldSolid = bold.layers[1] as BrewSolidLayer;
    expect(boldSolid.color, const Color(0xFF070708));

    // 3: three glows on top of solid #15102B (top-most first).
    final BrewBackgroundTheme aurora = brewBackgroundThemeById(3);
    expect(aurora.layers, hasLength(4));
    final BrewGlowLayer g1 = aurora.layers[0] as BrewGlowLayer;
    final BrewGlowLayer g2 = aurora.layers[1] as BrewGlowLayer;
    final BrewGlowLayer g3 = aurora.layers[2] as BrewGlowLayer;
    expect(<Object>[g1.xPercent, g1.yPercent, g1.color], <Object>[0, 10, const Color(0xFF7B3FF2)]);
    expect(<Object>[g2.xPercent, g2.yPercent, g2.color], <Object>[100, 50, const Color(0xFFC73B86)]);
    expect(<Object>[g3.xPercent, g3.yPercent, g3.color], <Object>[10, 100, const Color(0xFF147F99)]);
    expect((aurora.layers[3] as BrewSolidLayer).color, const Color(0xFF15102B));

    // 4: Matcha glow(100%,0%) + glow(0%,100%) + solid #F3EEDC, light.
    final BrewBackgroundTheme matcha = brewBackgroundThemeById(4);
    expect(matcha.isLight, isTrue);
    final BrewGlowLayer m1 = matcha.layers[0] as BrewGlowLayer;
    final BrewGlowLayer m2 = matcha.layers[1] as BrewGlowLayer;
    expect(<Object>[m1.xPercent, m1.yPercent, m1.color], <Object>[100, 0, const Color(0xFFC7DCA0)]);
    expect(<Object>[m2.xPercent, m2.yPercent, m2.color], <Object>[0, 100, const Color(0xFFF4C7B5)]);
    expect((matcha.layers[2] as BrewSolidLayer).color, const Color(0xFFF3EEDC));

    // 5: 1px grid every 40px in #6C7BFF at 25% alpha on solid #0B0B12.
    final BrewBackgroundTheme y2k = brewBackgroundThemeById(5);
    final BrewGridLayer grid = y2k.layers[0] as BrewGridLayer;
    expect(grid.spacing, 40);
    expect(grid.color, const Color(0x406C7BFF));
    expect((y2k.layers[1] as BrewSolidLayer).color, const Color(0xFF0B0B12));

    // 6 + 7: glow then top-to-bottom linear.
    final BrewBackgroundTheme latte = brewBackgroundThemeById(6);
    expect(latte.isLight, isTrue);
    final BrewGlowLayer latteGlow = latte.layers[0] as BrewGlowLayer;
    expect(<Object>[latteGlow.xPercent, latteGlow.yPercent, latteGlow.color], <Object>[30, 0, const Color(0xFFFFF6E6)]);
    final BrewLinearLayer latteLinear = latte.layers[1] as BrewLinearLayer;
    expect(latteLinear.angleDegrees, 180);
    expect(latteLinear.colors, const <Color>[Color(0xFFE9D3B5), Color(0xFFC69C74)]);

    final BrewBackgroundTheme roast = brewBackgroundThemeById(7);
    final BrewGlowLayer roastGlow = roast.layers[0] as BrewGlowLayer;
    expect(<Object>[roastGlow.xPercent, roastGlow.yPercent, roastGlow.color], <Object>[80, 10, const Color(0xFF7A4424)]);
    final BrewLinearLayer roastLinear = roast.layers[1] as BrewLinearLayer;
    expect(roastLinear.angleDegrees, 180);
    expect(roastLinear.colors, const <Color>[Color(0xFF2A160C), Color(0xFF0F0805)]);

    // 8: linear 160° with 0 / 55 / 100% stops.
    final BrewBackgroundTheme ocean = brewBackgroundThemeById(8);
    final BrewLinearLayer oceanLinear = ocean.layers.single as BrewLinearLayer;
    expect(oceanLinear.angleDegrees, 160);
    expect(
      oceanLinear.colors,
      const <Color>[Color(0xFF0E4C6E), Color(0xFF08202F), Color(0xFF031018)],
    );
    expect(oceanLinear.stops, const <double>[0.0, 0.55, 1.0]);

    // 9: linear top-to-bottom with 0 / 55 / 100% stops.
    final BrewBackgroundTheme sunset = brewBackgroundThemeById(9);
    final BrewLinearLayer sunsetLinear = sunset.layers.single as BrewLinearLayer;
    expect(sunsetLinear.angleDegrees, 180);
    expect(
      sunsetLinear.colors,
      const <Color>[Color(0xFF2B1650), Color(0xFF8E2F63), Color(0xFFD9632F)],
    );
    expect(sunsetLinear.stops, const <double>[0.0, 0.55, 1.0]);

    // 10: glow(20%,10%,#FFFFFF) + linear 160° #FFE1EA -> #E9C7F2, light.
    final BrewBackgroundTheme sakura = brewBackgroundThemeById(10);
    expect(sakura.isLight, isTrue);
    final BrewGlowLayer sakuraGlow = sakura.layers[0] as BrewGlowLayer;
    expect(<Object>[sakuraGlow.xPercent, sakuraGlow.yPercent, sakuraGlow.color], <Object>[20, 10, const Color(0xFFFFFFFF)]);
    final BrewLinearLayer sakuraLinear = sakura.layers[1] as BrewLinearLayer;
    expect(sakuraLinear.angleDegrees, 160);
    expect(sakuraLinear.colors, const <Color>[Color(0xFFFFE1EA), Color(0xFFE9C7F2)]);
    expect(sakuraLinear.stops, isNull);
  });

  test('custom colour rule: 0.3R + 0.59G + 0.11B > 140 uses dark #2A1D14 text', () {
    // Exactly 140 is not > 140 -> light text; one step brighter is dark.
    expect(customColorUsesDarkText(const Color.fromARGB(255, 0, 200, 200)), isFalse);
    expect(customColorUsesDarkText(const Color.fromARGB(255, 1, 200, 200)), isTrue);
    expect(customColorUsesDarkText(const Color(0xFF000000)), isFalse);
    expect(customColorUsesDarkText(const Color(0xFFFFFFFF)), isTrue);
    expect(customColorUsesDarkText(const Color(0xFFFF5A1F)), isFalse); // 133.01
    expect(customColorUsesDarkText(const Color(0xFFFFF000)), isTrue); // 218.1
    expect(kBrewV3LightTextColor, const Color(0xFF2A1D14));

    expect(
      const BrewBackgroundSelection.custom(Color(0xFFFFFFFF)).isLight,
      isTrue,
    );
    expect(
      const BrewBackgroundSelection.custom(Color(0xFF000000)).isLight,
      isFalse,
    );
    expect(
      const BrewBackgroundSelection.custom(Color(0xFFFF5A1F)).isLight,
      isFalse,
    );
    expect(const BrewBackgroundSelection.theme(4).isLight, isTrue);
    expect(const BrewBackgroundSelection.theme(1).isLight, isFalse);
    // Gallery photos always carry the 55% shade, so text stays light.
    expect(const BrewBackgroundSelection.image('x').isLight, isFalse);
  });

  test('appearance: light uses #2A1D14 for every text/graph/track colour', () {
    final BrewV3Appearance light = BrewV3Appearance.light;
    const Color ink = Color(0xFF2A1D14);
    expect(light.isLight, isTrue);
    expect(light.textPrimary, ink);
    expect(light.textSub, ink);
    expect(light.textLabel, ink);
    expect(light.chartTargetLabel, ink);
    expect(light.chartTargetDash.withValues(alpha: 1.0), ink);
    expect(light.chartCrosshair.withValues(alpha: 1.0), ink);
    expect(light.chartGrid.withValues(alpha: 1.0), ink);
    expect(light.chartAxis.withValues(alpha: 1.0), ink);
    expect(light.arcTrack.withValues(alpha: 1.0), ink);
    expect(light.buttonText, ink);
    expect(light.pillText, ink);
    expect(light.chipText, ink);
    expect(light.sheetText, ink);
    expect(light.sheetSubText.withValues(alpha: 1.0), ink);
    expect(light.tileSelectedBorder, const Color(0xFFFF5A1F));
    expect(light.device.display, BrewV3Colors.targetGreen);
    expect(light.device.glassOutline, isNot(BrewV3DeviceAppearance.dark.glassOutline));
    expect(BrewV3Appearance.of(const BrewBackgroundSelection.theme(1)), BrewV3Appearance.dark);
    expect(BrewV3Appearance.of(const BrewBackgroundSelection.theme(4)), BrewV3Appearance.light);
    expect(BrewV3Appearance.of(const BrewBackgroundSelection.custom(Color(0xFF000000))), BrewV3Appearance.dark);
    expect(BrewV3Appearance.of(const BrewBackgroundSelection.custom(Color(0xFFFFFFFF))), BrewV3Appearance.light);
  });

  testWidgets('painter draws custom solid colours and theme 1 radial ellipse', (
    WidgetTester tester,
  ) async {
    const Size size = Size(360, 450);

    final Uint8List solid = await _paintPixels(
      tester,
      const BrewBackgroundPainter(
        selection: BrewBackgroundSelection.custom(Color(0xFF123456)),
      ),
      const Size(4, 4),
    );
    _expectRgb(_pixel(solid, 4, 0, 0), <int>[0x12, 0x34, 0x56], tolerance: 0);
    _expectRgb(_pixel(solid, 4, 3, 3), <int>[0x12, 0x34, 0x56], tolerance: 0);

    // Theme 1: at the top-centre the ellipse is exactly #5A5348; the bottom
    // centre is beyond the 68% stop and reaches #050506.
    final Uint8List theme1 = await _paintPixels(
      tester,
      const BrewBackgroundPainter(
        selection: BrewBackgroundSelection.theme(1),
      ),
      size,
    );
    _expectRgb(_pixel(theme1, 360, 179, 0), <int>[0x5A, 0x53, 0x48], tolerance: 3);
    _expectRgb(_pixel(theme1, 360, 179, 449), <int>[0x05, 0x05, 0x06], tolerance: 1);
    // Corners are far from the top-centre ellipse: base colour #050506.
    _expectRgb(_pixel(theme1, 360, 0, 449), <int>[0x05, 0x05, 0x06], tolerance: 1);
  });

  testWidgets('painter draws the Y2K grid every 40px at 25% alpha', (
    WidgetTester tester,
  ) async {
    final Uint8List pixels = await _paintPixels(
      tester,
      const BrewBackgroundPainter(
        selection: BrewBackgroundSelection.theme(5),
      ),
      const Size(360, 450),
    );
    // Between grid lines: solid #0B0B12.
    _expectRgb(_pixel(pixels, 360, 20, 20), <int>[0x0B, 0x0B, 0x12], tolerance: 1);
    // On the x=40 grid line (1px wide, so the neighbouring pixels carry the
    // #6C7BFF tint blended over the solid colour).
    final List<int> onLine = _pixel(pixels, 360, 40, 20);
    expect(onLine[0], greaterThan(0x0B + 6));
    expect(onLine[2], greaterThan(0x12 + 18));
    // On the y=80 line.
    final List<int> onRow = _pixel(pixels, 360, 20, 80);
    expect(onRow[2], greaterThan(0x12 + 18));
    // 40px to the right of the line is plain background again.
    _expectRgb(_pixel(pixels, 360, 60, 20), <int>[0x0B, 0x0B, 0x12], tolerance: 1);
  });

  testWidgets('painter draws CSS linear angles, stops and glows', (
    WidgetTester tester,
  ) async {
    const Size size = Size(360, 450);

    // Theme 9 (top-to-bottom): top #2B1650, 55% #8E2F63, bottom #D9632F.
    final Uint8List sunset = await _paintPixels(
      tester,
      const BrewBackgroundPainter(
        selection: BrewBackgroundSelection.theme(9),
      ),
      size,
    );
    _expectRgb(_pixel(sunset, 360, 180, 1), <int>[0x2B, 0x16, 0x50], tolerance: 3);
    _expectRgb(_pixel(sunset, 360, 180, 247), <int>[0x8E, 0x2F, 0x63], tolerance: 3);
    _expectRgb(_pixel(sunset, 360, 180, 448), <int>[0xD9, 0x63, 0x2F], tolerance: 3);

    // Theme 8 (160° = down and to the right): the top-left is the blue
    // #0E4C6E start, the bottom-right is the dark #031018 end.
    final Uint8List ocean = await _paintPixels(
      tester,
      const BrewBackgroundPainter(
        selection: BrewBackgroundSelection.theme(8),
      ),
      size,
    );
    final List<int> topLeft = _pixel(ocean, 360, 2, 2);
    final List<int> bottomRight = _pixel(ocean, 360, 357, 447);
    expect(topLeft[2], greaterThan(70)); // blue start
    expect(topLeft[2], greaterThan(topLeft[0] * 3));
    expect(bottomRight[2], lessThan(40)); // dark end
    expect(topLeft[2], greaterThan(bottomRight[2] + 40));
    // The gradient axis leans right: the top-right corner is further along
    // (darker) than the top-left corner.
    final List<int> topRight = _pixel(ocean, 360, 357, 2);
    expect(topRight[2], lessThan(topLeft[2]));

    // Theme 2: glow(50%,108%,#8A2408) over #070708. The top-left corner lies
    // beyond the glow radius (60% of the farthest-corner distance) -> solid.
    final Uint8List bold = await _paintPixels(
      tester,
      const BrewBackgroundPainter(
        selection: BrewBackgroundSelection.theme(2),
      ),
      size,
    );
    _expectRgb(_pixel(bold, 360, 1, 1), <int>[0x07, 0x07, 0x08], tolerance: 1);
    final List<int> glowHotSpot = _pixel(bold, 360, 180, 448);
    expect(glowHotSpot[0], greaterThan(100));
    expect(glowHotSpot[1], lessThan(60));
    expect(glowHotSpot[2], lessThan(25));
  });
}
