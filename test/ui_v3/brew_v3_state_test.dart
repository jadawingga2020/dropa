import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dropa/ui_v3/brew_v3_state.dart';
import 'package:dropa/ui_v3/brew_v3_tokens.dart';

BrewViewState _state({
  double? weight = 100,
  double? target = 250,
  double? dose = 16,
  double? flow = 3.5,
  Duration? elapsed = const Duration(seconds: 65),
  bool brewing = true,
}) {
  return BrewViewState(
    demoMode: true,
    lightOn: true,
    weightGrams: weight,
    elapsed: elapsed,
    flowGramsPerSecond: flow,
    targetGrams: target,
    doseGrams: dose,
    isBrewing: brewing,
    primaryLabel: brewing ? kBrewV3StopLabel : kBrewV3StartLabel,
    canReset: true,
  );
}

void main() {
  test('v3 palette matches the hex values in the reference / spec', () {
    expect(BrewV3Colors.bg, const Color(0xFF050506));
    expect(BrewV3Colors.cream, const Color(0xFFFFF1D6));
    expect(BrewV3Colors.accent, const Color(0xFFFF5A1F));
    expect(BrewV3Colors.overTarget, const Color(0xFFFF2D3D));
    expect(BrewV3Colors.targetGreen, const Color(0xFF3DDC97));
    expect(BrewV3Colors.bulbOn, const Color(0xFFFFF6E2));
    expect(BrewV3Colors.bulbOff, const Color(0xFF3A3A3E));
    expect(BrewV3Colors.arcTrack, const Color(0x24FFFFFF));
    expect(BrewV3Colors.buttonFill, const Color(0xFF1C1C1F));
    expect(BrewV3Colors.buttonBorder, const Color(0xFF444444));
  });

  test('gauge fill is clamped to the target like f = min(1, w/target)', () {
    expect(kBrewV3PrototypeDoseGrams, 16.0);
    expect(_state(weight: 0).arcFraction, 0.0);
    expect(_state(weight: 125).arcFraction, 0.5);
    expect(_state(weight: 250).arcFraction, 1.0);
    expect(_state(weight: 300).arcFraction, 1.0);
    expect(_state(weight: 0).showArc, isFalse);
    expect(_state(weight: 0.5).showArc, isFalse); // f = 0.002
    expect(_state(weight: 1.0).showArc, isTrue); // f = 0.004
    expect(_state(weight: null).arcFraction, 0.0);
    expect(_state(weight: null).showArc, isFalse);
    expect(_state(weight: 100, target: null).showArc, isFalse);
    expect(_state(weight: 100, target: 0).showArc, isFalse);
  });

  test('over-target rule is w > target + 5 g', () {
    expect(_state(weight: 254.9).isOverTarget, isFalse);
    expect(_state(weight: 255.0).isOverTarget, isFalse);
    expect(_state(weight: 255.1).isOverTarget, isTrue);
    expect(_state(weight: null).isOverTarget, isFalse);
    expect(_state(weight: 104.0, target: 100).isOverTarget, isFalse);
    expect(_state(weight: 105.1, target: 100).isOverTarget, isTrue);
  });

  test('readouts follow the reference formats', () {
    final BrewViewState target = _state(
      weight: 131.4,
      flow: 0.0,
      elapsed: Duration.zero,
      brewing: false,
    );
    expect(target.weightText, '131.4');
    expect(target.displayText, '131.4');
    expect(target.subtitle, 'g จาก 250 g · 00:00');
    expect(target.ratioText, '1:8.2');
    expect(target.flowText, '0.0');
    expect(target.liquidY, closeTo(325.0 - 131.4 / 300.0 * 115.0, 1e-9));
    expect(target.isPouring, isFalse);

    final BrewViewState pouring = _state(
      weight: 10,
      elapsed: const Duration(seconds: 65),
      flow: 3.5,
    );
    expect(pouring.subtitle, 'g จาก 250 g · 01:05');
    expect(pouring.ratioText, '1:0.6');
    expect(pouring.flowText, '3.5');
    expect(pouring.isPouring, isTrue);

    // Stream/wave stop at the 300 g prototype ceiling.
    expect(_state(weight: 300).isPouring, isFalse);
    expect(_state(weight: 299.9).isPouring, isTrue);
    expect(_state(weight: 10, brewing: false).isPouring, isFalse);
  });

  test('liquid surface clamps to the 300 g visual ceiling', () {
    expect(_state(weight: 131.4).liquidY, closeTo(274.63, 1e-9));
    expect(_state(weight: 300).liquidY, 210.0);
    expect(_state(weight: 500).liquidY, 210.0);
    expect(_state(weight: -5).liquidY, 325.0);
    expect(_state(weight: null).clampedWeight, 0.0);
  });

  test('Real offline state carries no measurements', () {
    final BrewViewState s = BrewViewState.realOffline(lightOn: true);
    expect(s.demoMode, isFalse);
    expect(s.lightOn, isTrue);
    expect(s.weightGrams, isNull);
    expect(s.elapsed, isNull);
    expect(s.flowGramsPerSecond, isNull);
    expect(s.targetGrams, isNull);
    expect(s.doseGrams, isNull);
    expect(s.weightText, '0.0');
    expect(s.displayText, '--.-');
    expect(s.subtitle, 'รอเชื่อมต่อตาชั่ง');
    expect(s.ratioText, '--');
    expect(s.flowText, '--');
    expect(s.showArc, isFalse);
    expect(s.showTargetLine, isFalse);
    expect(s.isPouring, isFalse);
    expect(s.primaryLabel, kBrewV3StartLabel);
    expect(s.primaryLabel, 'Start');
    expect(s.canReset, isFalse);
    expect(s.scaleConnected, isFalse);
    expect(s.scaleStatusText, isNull);
    expect(s.showsDecodePlaceholder, isFalse);
    expect(s.weightHeadlineText, '0.0');
  });

  test('Real connected state shows real device status and waits for decode', () {
    final BrewViewState s = BrewViewState.realOffline(
      lightOn: true,
      scaleConnected: true,
      scaleStatusText: 'เชื่อมต่อแล้ว · MY_SCALE',
    );
    expect(s.demoMode, isFalse);
    expect(s.scaleConnected, isTrue);
    expect(s.subtitle, 'เชื่อมต่อแล้ว · MY_SCALE');
    expect(s.subtitle, isNot(kBrewV3OfflineText));
    expect(s.showsDecodePlaceholder, isTrue);
    expect(s.weightHeadlineText, kBrewV3WaitingDecodeText);
    expect(s.weightHeadlineText, 'รอถอดรหัสข้อมูล');
    // Still no fabricated measurements.
    expect(s.weightGrams, isNull);
    expect(s.elapsed, isNull);
    expect(s.flowGramsPerSecond, isNull);
    expect(s.displayText, '--.-');
    expect(s.ratioText, '--');
    expect(s.flowText, '--');
    expect(s.showArc, isFalse);
    expect(s.canReset, isFalse);
  });

  test('Demo mode never shows Real connection status or decode placeholder', () {
    final BrewViewState s = BrewViewState(
      demoMode: true,
      lightOn: true,
      weightGrams: 0,
      elapsed: Duration.zero,
      flowGramsPerSecond: 0,
      targetGrams: 250,
      doseGrams: 16,
      isBrewing: false,
      primaryLabel: kBrewV3StartLabel,
      canReset: false,
      scaleConnected: true,
      scaleStatusText: 'เชื่อมต่อแล้ว · MY_SCALE',
    );
    expect(s.demoMode, isTrue);
    expect(s.subtitle, 'g จาก 250 g · 00:00');
    expect(s.showsDecodePlaceholder, isFalse);
    expect(s.weightHeadlineText, '0.0');
  });

  test('Manual real brew without profile still shows elapsed time', () {
    final BrewViewState s = BrewViewState.realLive(
      lightOn: true,
      weightGrams: 48.0,
      elapsed: const Duration(seconds: 7),
      flowGramsPerSecond: 5.6,
      isBrewing: true,
      primaryLabel: kBrewV3StopLabel,
      canReset: false,
      scaleConnected: true,
      scaleStatusText: 'เชื่อมต่อแล้ว · MY_SCALE',
    );
    expect(s.targetGrams, isNull);
    expect(s.subtitle, 'g · 00:07');
    expect(s.timeText, '00:07');
  });
}
