import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../journal/brew_journal_models.dart';
import 'brew_v3_appearance.dart';
import 'brew_v3_tokens.dart';

/// 5-axis pentagonal flavor radar chart (กลิ่นหอม, หวาน, เปรี้ยว, ขม, บอดี้).
///
/// Works cleanly on both dark/light app themes and high-resolution JPG share
/// cards.
class FlavorRadarChart extends StatelessWidget {
  const FlavorRadarChart({
    super.key,
    required this.profile,
    this.size = 180,
    required this.fillColor,
    required this.strokeColor,
    required this.gridColor,
    required this.labelColor,
    this.showValues = true,
  });

  final FlavorProfile profile;
  final double size;
  final Color fillColor;
  final Color strokeColor;
  final Color gridColor;
  final Color labelColor;
  final bool showValues;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 0.94,
      child: CustomPaint(
        painter: FlavorRadarPainter(
          profile: profile,
          fillColor: fillColor,
          strokeColor: strokeColor,
          gridColor: gridColor,
          labelColor: labelColor,
          showValues: showValues,
        ),
      ),
    );
  }
}

class FlavorRadarPainter extends CustomPainter {
  const FlavorRadarPainter({
    required this.profile,
    required this.fillColor,
    required this.strokeColor,
    required this.gridColor,
    required this.labelColor,
    this.showValues = true,
  });

  final FlavorProfile profile;
  final Color fillColor;
  final Color strokeColor;
  final Color gridColor;
  final Color labelColor;
  final bool showValues;

  static const int _axes = 5;
  static const int _rings = 5;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2.0, size.height * 0.52);
    final double radius = math.min(size.width, size.height) * 0.31;

    Offset pointAt(int index, double fraction) {
      // Start at top (-90°), step clockwise.
      final double angle = -math.pi / 2.0 + (2.0 * math.pi * index / _axes);
      return Offset(
        center.dx + math.cos(angle) * radius * fraction,
        center.dy + math.sin(angle) * radius * fraction,
      );
    }

    final Paint gridPaint = Paint()
      ..color = gridColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // 1. Concentric pentagon grid rings.
    for (int r = 1; r <= _rings; r++) {
      final double frac = r / _rings;
      final Path ring = Path();
      for (int i = 0; i < _axes; i++) {
        final Offset p = pointAt(i, frac);
        if (i == 0) {
          ring.moveTo(p.dx, p.dy);
        } else {
          ring.lineTo(p.dx, p.dy);
        }
      }
      ring.close();
      canvas.drawPath(ring, gridPaint);
    }

    // 2. Radial axis spokes.
    for (int i = 0; i < _axes; i++) {
      canvas.drawLine(center, pointAt(i, 1.0), gridPaint);
    }

    // 3. Filled data polygon.
    final List<double> values = profile.values;
    if (profile.hasAny) {
      final Path data = Path();
      for (int i = 0; i < _axes; i++) {
        final double frac = (values[i] / FlavorProfile.maxScore).clamp(0.0, 1.0);
        final Offset p = pointAt(i, frac);
        if (i == 0) {
          data.moveTo(p.dx, p.dy);
        } else {
          data.lineTo(p.dx, p.dy);
        }
      }
      data.close();
      canvas.drawPath(
        data,
        Paint()
          ..color = fillColor
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        data,
        Paint()
          ..color = strokeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..strokeJoin = StrokeJoin.round,
      );
      for (int i = 0; i < _axes; i++) {
        final double frac = (values[i] / FlavorProfile.maxScore).clamp(0.0, 1.0);
        final Offset p = pointAt(i, frac);
        canvas.drawCircle(p, 2.8, Paint()..color = strokeColor);
      }
    }

    // 4. Axis labels + optional numeric values.
    final double labelFontSize = math.max(9.0, radius * 0.185);
    for (int i = 0; i < _axes; i++) {
      final String name = FlavorProfile.labelsTh[i];
      final String valText = values[i] == values[i].roundToDouble()
          ? values[i].round().toString()
          : values[i].toStringAsFixed(1);
      final String caption = showValues && profile.hasAny
          ? '$name ($valText)'
          : name;
      final Offset anchor = pointAt(i, 1.28);
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: caption,
          style: BrewV3Typography.sans(
            fontSize: labelFontSize,
            fontWeight: FontWeight.w600,
            color: labelColor,
            height: 1.1,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();

      double dx = anchor.dx - tp.width / 2.0;
      double dy = anchor.dy - tp.height / 2.0;
      if (i == 0) {
        dy = pointAt(0, 1.0).dy - tp.height - 8;
      } else if (i == 1) {
        dx = pointAt(1, 1.0).dx + 10;
      } else if (i == 2) {
        dx = pointAt(2, 1.0).dx - tp.width * 0.25;
        dy = pointAt(2, 1.0).dy + 8;
      } else if (i == 3) {
        dx = pointAt(3, 1.0).dx - tp.width * 0.75;
        dy = pointAt(3, 1.0).dy + 8;
      } else if (i == 4) {
        dx = pointAt(4, 1.0).dx - tp.width - 10;
      }
      dx = dx.clamp(1.0, math.max(1.0, size.width - tp.width - 1.0));
      dy = dy.clamp(1.0, math.max(1.0, size.height - tp.height - 1.0));
      tp.paint(canvas, Offset(dx, dy));
      tp.dispose();
    }
  }

  @override
  bool shouldRepaint(covariant FlavorRadarPainter oldDelegate) =>
      oldDelegate.profile != profile ||
      oldDelegate.fillColor != fillColor ||
      oldDelegate.strokeColor != strokeColor ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.labelColor != labelColor ||
      oldDelegate.showValues != showValues;
}

/// Interactive 5-axis radar editor with live preview and compact sliders.
class FlavorRadarEditor extends StatelessWidget {
  const FlavorRadarEditor({
    super.key,
    required this.profile,
    required this.onChanged,
    required this.appearance,
  });

  final FlavorProfile profile;
  final ValueChanged<FlavorProfile> onChanged;
  final BrewV3Appearance appearance;

  @override
  Widget build(BuildContext context) {
    final BrewV3Appearance a = appearance;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Center(
          child: FlavorRadarChart(
            profile: profile,
            size: 200,
            fillColor: a.accent.withValues(alpha: 0.28),
            strokeColor: a.accent,
            gridColor: a.sheetSubText.withValues(alpha: 0.24),
            labelColor: a.sheetText,
          ),
        ),
        const SizedBox(height: 6),
        _AxisSlider(
          sliderKey: const Key('flavor-slider-aroma'),
          label: 'กลิ่นหอม (Aroma)',
          value: profile.aroma,
          appearance: a,
          onChanged: (double v) => onChanged(profile.copyWith(aroma: v)),
        ),
        _AxisSlider(
          sliderKey: const Key('flavor-slider-sweetness'),
          label: 'ความหวาน (Sweetness)',
          value: profile.sweetness,
          appearance: a,
          onChanged: (double v) => onChanged(profile.copyWith(sweetness: v)),
        ),
        _AxisSlider(
          sliderKey: const Key('flavor-slider-acidity'),
          label: 'ความเปรี้ยว (Acidity)',
          value: profile.acidity,
          appearance: a,
          onChanged: (double v) => onChanged(profile.copyWith(acidity: v)),
        ),
        _AxisSlider(
          sliderKey: const Key('flavor-slider-bitterness'),
          label: 'ความขม (Bitterness)',
          value: profile.bitterness,
          appearance: a,
          onChanged: (double v) => onChanged(profile.copyWith(bitterness: v)),
        ),
        _AxisSlider(
          sliderKey: const Key('flavor-slider-body'),
          label: 'บอดี้ (Body)',
          value: profile.body,
          appearance: a,
          onChanged: (double v) => onChanged(profile.copyWith(body: v)),
        ),
      ],
    );
  }
}

class _AxisSlider extends StatelessWidget {
  const _AxisSlider({
    required this.sliderKey,
    required this.label,
    required this.value,
    required this.appearance,
    required this.onChanged,
  });

  final Key sliderKey;
  final String label;
  final double value;
  final BrewV3Appearance appearance;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final BrewV3Appearance a = appearance;
    final String valueLabel = value == value.roundToDouble()
        ? value.round().toString()
        : value.toStringAsFixed(1);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 118,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: BrewV3Typography.sans(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: a.sheetText,
              ),
            ),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3.5,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                activeTrackColor: a.accent,
                inactiveTrackColor: a.sheetSubText.withValues(alpha: 0.25),
                thumbColor: a.accent,
              ),
              child: Slider(
                key: sliderKey,
                value: value.clamp(0.0, 5.0),
                min: 0.0,
                max: 5.0,
                divisions: 10,
                onChanged: onChanged,
              ),
            ),
          ),
          SizedBox(
            width: 26,
            child: Text(
              valueLabel,
              textAlign: TextAlign.right,
              style: BrewV3Typography.sans(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: value > 0 ? a.accent : a.sheetSubText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
