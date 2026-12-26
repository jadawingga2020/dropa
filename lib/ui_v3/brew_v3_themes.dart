import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Default background theme id: 1 = สตูดิโอดำ (`docs/DROPA_THEMES.md`).
const int kBrewV3DefaultThemeId = 1;

/// Default colour offered by the "สีเอง" custom-colour picker.
const Color kBrewV3DefaultCustomColor = Color(0xFFFF5A1F);

/// Dark text colour used by light themes and bright custom colours.
const Color kBrewV3LightTextColor = Color(0xFF2A1D14);

/// Custom-colour contrast rule from `docs/DROPA_THEMES.md`:
/// `0.3R + 0.59G + 0.11B > 140` uses dark text, otherwise light text.
bool customColorUsesDarkText(Color color) {
  final double r = (color.r * 255.0).roundToDouble();
  final double g = (color.g * 255.0).roundToDouble();
  final double b = (color.b * 255.0).roundToDouble();
  return 0.3 * r + 0.59 * g + 0.11 * b > 140.0;
}

// ---------------------------------------------------------------------------
// Theme layers (`docs/DROPA_THEMES.md` §นิยามธีม)
// ---------------------------------------------------------------------------

/// One painted layer of a background theme. Themes list layers top-most first
/// and [paintBrewThemeLayers] paints them bottom-up.
@immutable
sealed class BrewThemeLayer {
  const BrewThemeLayer();
}

/// Opaque solid colour fill.
final class BrewSolidLayer extends BrewThemeLayer {
  const BrewSolidLayer(this.color);

  final Color color;
}

/// `glow(x%, y%, colour)`: radial glow from [color] at ([xPercent],
/// [yPercent]) to transparent at 60% of the distance to the farthest corner.
final class BrewGlowLayer extends BrewThemeLayer {
  const BrewGlowLayer({
    required this.xPercent,
    required this.yPercent,
    required this.color,
  });

  final double xPercent;
  final double yPercent;
  final Color color;
}

/// CSS `linear-gradient(angle, colours [stops])`; 180° is top-to-bottom and
/// 160° runs down and to the right.
final class BrewLinearLayer extends BrewThemeLayer {
  const BrewLinearLayer({
    required this.angleDegrees,
    required this.colors,
    this.stops,
  });

  final double angleDegrees;
  final List<Color> colors;

  /// CSS stop positions as fractions 0..1; evenly spaced when null.
  final List<double>? stops;
}

/// CSS `radial-gradient(ellipse farthest-corner at x% y%, colours stops)`.
final class BrewRadialEllipseLayer extends BrewThemeLayer {
  const BrewRadialEllipseLayer({
    required this.xPercent,
    required this.yPercent,
    required this.colors,
    required this.stops,
  });

  final double xPercent;
  final double yPercent;
  final List<Color> colors;
  final List<double> stops;
}

/// 1px grid lines every [spacing] logical pixels on a 360-wide scene.
final class BrewGridLayer extends BrewThemeLayer {
  const BrewGridLayer({this.spacing = 40.0, required this.color});

  final double spacing;
  final Color color;
}

/// Paints [layers] (listed top-most first) into [size].
void paintBrewThemeLayers(
  Canvas canvas,
  Size size,
  List<BrewThemeLayer> layers,
) {
  if (size.isEmpty || layers.isEmpty) {
    return;
  }
  final Rect bounds = Offset.zero & size;
  final List<Offset> corners = <Offset>[
    Offset.zero,
    Offset(size.width, 0),
    Offset(0, size.height),
    Offset(size.width, size.height),
  ];

  canvas.save();
  canvas.clipRect(bounds);
  for (final BrewThemeLayer layer in layers.reversed) {
    switch (layer) {
      case BrewSolidLayer():
        canvas.drawRect(bounds, Paint()..color = layer.color);

      case BrewGlowLayer():
        final Offset center = Offset(
          size.width * layer.xPercent / 100.0,
          size.height * layer.yPercent / 100.0,
        );
        double farthest = 0.0;
        for (final Offset corner in corners) {
          farthest = math.max(farthest, (corner - center).distance);
        }
        final double radius = 0.6 * farthest;
        if (radius <= 0) {
          continue;
        }
        canvas.drawRect(
          bounds,
          Paint()
            ..shader = ui.Gradient.radial(
              center,
              radius,
              <Color>[
                layer.color,
                // Same RGB with zero alpha so the glow fades without greying.
                layer.color.withValues(alpha: 0.0),
              ],
              const <double>[0.0, 1.0],
            ),
        );

      case BrewLinearLayer():
        final double radians = layer.angleDegrees * math.pi / 180.0;
        // CSS: 0° points up, 90° right, 180° down. Screen y grows downward.
        final Offset direction = Offset(
          math.sin(radians),
          -math.cos(radians),
        );
        final double length =
            (size.width * direction.dx).abs() +
            (size.height * direction.dy).abs();
        final Offset start = bounds.center - direction * (length / 2.0);
        final Offset end = bounds.center + direction * (length / 2.0);
        canvas.drawRect(
          bounds,
          Paint()
            ..shader = ui.Gradient.linear(
              start,
              end,
              layer.colors,
              layer.stops ?? _evenStops(layer.colors.length),
            ),
        );

      case BrewRadialEllipseLayer():
        final Offset center = Offset(
          size.width * layer.xPercent / 100.0,
          size.height * layer.yPercent / 100.0,
        );
        // CSS ellipse farthest-corner: the ending ellipse meets the farthest
        // corner and keeps the box's aspect ratio. rx = k*w, ry = k*h with
        // k = sqrt((dx/w)^2 + (dy/h)^2) of the farthest corner.
        double k = 0.0;
        for (final Offset corner in corners) {
          final double dx = (corner.dx - center.dx).abs() / size.width;
          final double dy = (corner.dy - center.dy).abs() / size.height;
          k = math.max(k, math.sqrt(dx * dx + dy * dy));
        }
        if (k <= 0) {
          continue;
        }
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.scale(k * size.width, k * size.height);
        canvas.drawRect(
          Rect.fromCircle(center: Offset.zero, radius: 1.0),
          Paint()
            ..shader = ui.Gradient.radial(
              Offset.zero,
              1.0,
              layer.colors,
              layer.stops,
            ),
        );
        canvas.restore();

      case BrewGridLayer():
        final double spacing = layer.spacing * size.width / 360.0;
        if (spacing <= 0) {
          continue;
        }
        final Paint paint = Paint()
          ..color = layer.color
          ..strokeWidth = 1.0;
        for (double x = 0.0; x <= size.width; x += spacing) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
        }
        for (double y = 0.0; y <= size.height; y += spacing) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
        }
    }
  }
  canvas.restore();
}

List<double> _evenStops(int count) {
  if (count <= 1) {
    return const <double>[0.0];
  }
  return <double>[for (int i = 0; i < count; i++) i / (count - 1)];
}

// ---------------------------------------------------------------------------
// The 10 themes
// ---------------------------------------------------------------------------

/// A named background theme from `docs/DROPA_THEMES.md`.
@immutable
class BrewBackgroundTheme {
  const BrewBackgroundTheme({
    required this.id,
    required this.name,
    required this.isLight,
    required this.layers,
  });

  final int id;
  final String name;

  /// Light themes use `#2A1D14` text, labels, graph grid and arc track.
  final bool isLight;

  /// Background layers, first entry on top.
  final List<BrewThemeLayer> layers;

  /// Opaque colour of the bottom-most layer (used as the page fallback).
  Color get baseColor {
    final BrewThemeLayer bottom = layers.last;
    return switch (bottom) {
      BrewSolidLayer() => bottom.color,
      BrewLinearLayer() => bottom.colors.last,
      BrewRadialEllipseLayer() => bottom.colors.last,
      BrewGridLayer() => const Color(0xFF050506),
      BrewGlowLayer() => const Color(0xFF050506),
    };
  }
}

/// The 10 themes in the order of `docs/DROPA_THEMES.md`. Theme 1 is default.
const List<BrewBackgroundTheme> kBrewBackgroundThemes = <BrewBackgroundTheme>[
  BrewBackgroundTheme(
    id: 1,
    name: 'สตูดิโอดำ',
    isLight: false,
    layers: <BrewThemeLayer>[
      BrewRadialEllipseLayer(
        xPercent: 50,
        yPercent: 0,
        colors: <Color>[Color(0xFF5A5348), Color(0xFF050506)],
        stops: <double>[0.0, 0.68],
      ),
    ],
  ),
  BrewBackgroundTheme(
    id: 2,
    name: 'ดำดุดัน',
    isLight: false,
    layers: <BrewThemeLayer>[
      BrewGlowLayer(xPercent: 50, yPercent: 108, color: Color(0xFF8A2408)),
      BrewSolidLayer(Color(0xFF070708)),
    ],
  ),
  BrewBackgroundTheme(
    id: 3,
    name: 'Aurora',
    isLight: false,
    layers: <BrewThemeLayer>[
      BrewGlowLayer(xPercent: 0, yPercent: 10, color: Color(0xFF7B3FF2)),
      BrewGlowLayer(xPercent: 100, yPercent: 50, color: Color(0xFFC73B86)),
      BrewGlowLayer(xPercent: 10, yPercent: 100, color: Color(0xFF147F99)),
      BrewSolidLayer(Color(0xFF15102B)),
    ],
  ),
  BrewBackgroundTheme(
    id: 4,
    name: 'Matcha',
    isLight: true,
    layers: <BrewThemeLayer>[
      BrewGlowLayer(xPercent: 100, yPercent: 0, color: Color(0xFFC7DCA0)),
      BrewGlowLayer(xPercent: 0, yPercent: 100, color: Color(0xFFF4C7B5)),
      BrewSolidLayer(Color(0xFFF3EEDC)),
    ],
  ),
  BrewBackgroundTheme(
    id: 5,
    name: 'Y2K Grid',
    isLight: false,
    layers: <BrewThemeLayer>[
      // #6C7BFF at 25% alpha (0x40 / 255).
      BrewGridLayer(spacing: 40, color: Color(0x406C7BFF)),
      BrewSolidLayer(Color(0xFF0B0B12)),
    ],
  ),
  BrewBackgroundTheme(
    id: 6,
    name: 'ลาเต้',
    isLight: true,
    layers: <BrewThemeLayer>[
      BrewGlowLayer(xPercent: 30, yPercent: 0, color: Color(0xFFFFF6E6)),
      BrewLinearLayer(
        angleDegrees: 180,
        colors: <Color>[Color(0xFFE9D3B5), Color(0xFFC69C74)],
      ),
    ],
  ),
  BrewBackgroundTheme(
    id: 7,
    name: 'คั่วเข้ม',
    isLight: false,
    layers: <BrewThemeLayer>[
      BrewGlowLayer(xPercent: 80, yPercent: 10, color: Color(0xFF7A4424)),
      BrewLinearLayer(
        angleDegrees: 180,
        colors: <Color>[Color(0xFF2A160C), Color(0xFF0F0805)],
      ),
    ],
  ),
  BrewBackgroundTheme(
    id: 8,
    name: 'มหาสมุทร',
    isLight: false,
    layers: <BrewThemeLayer>[
      BrewLinearLayer(
        angleDegrees: 160,
        colors: <Color>[
          Color(0xFF0E4C6E),
          Color(0xFF08202F),
          Color(0xFF031018),
        ],
        stops: <double>[0.0, 0.55, 1.0],
      ),
    ],
  ),
  BrewBackgroundTheme(
    id: 9,
    name: 'ซันเซ็ต',
    isLight: false,
    layers: <BrewThemeLayer>[
      BrewLinearLayer(
        angleDegrees: 180,
        colors: <Color>[
          Color(0xFF2B1650),
          Color(0xFF8E2F63),
          Color(0xFFD9632F),
        ],
        stops: <double>[0.0, 0.55, 1.0],
      ),
    ],
  ),
  BrewBackgroundTheme(
    id: 10,
    name: 'ซากุระ',
    isLight: true,
    layers: <BrewThemeLayer>[
      BrewGlowLayer(xPercent: 20, yPercent: 10, color: Color(0xFFFFFFFF)),
      BrewLinearLayer(
        angleDegrees: 160,
        colors: <Color>[Color(0xFFFFE1EA), Color(0xFFE9C7F2)],
      ),
    ],
  ),
];

/// Theme for [id]; falls back to the default theme when unknown.
BrewBackgroundTheme brewBackgroundThemeById(int id) {
  for (final BrewBackgroundTheme theme in kBrewBackgroundThemes) {
    if (theme.id == id) {
      return theme;
    }
  }
  return kBrewBackgroundThemes.first;
}

// ---------------------------------------------------------------------------
// Persisted background selection
// ---------------------------------------------------------------------------

enum BrewBackgroundMode { theme, image, custom }

/// The chosen Brew background: one of the 10 themes, a gallery photo, or a
/// custom solid colour. Persisted by `BrewBackgroundStore`.
@immutable
class BrewBackgroundSelection {
  const BrewBackgroundSelection.theme(this.themeId)
    : mode = BrewBackgroundMode.theme,
      customColor = kBrewV3DefaultCustomColor,
      imagePath = null;

  const BrewBackgroundSelection.image(String path)
    : mode = BrewBackgroundMode.image,
      themeId = kBrewV3DefaultThemeId,
      customColor = kBrewV3DefaultCustomColor,
      imagePath = path;

  const BrewBackgroundSelection.custom(Color color)
    : mode = BrewBackgroundMode.custom,
      themeId = kBrewV3DefaultThemeId,
      customColor = color,
      imagePath = null;

  static const BrewBackgroundSelection studioBlack =
      BrewBackgroundSelection.theme(kBrewV3DefaultThemeId);

  final BrewBackgroundMode mode;
  final int themeId;
  final Color customColor;
  final String? imagePath;

  BrewBackgroundTheme get theme => brewBackgroundThemeById(themeId);

  /// Light themes and bright custom colours use dark text (#2A1D14). A gallery
  /// photo always carries the 55% black shade, so it keeps light text.
  bool get isLight => switch (mode) {
    BrewBackgroundMode.theme => theme.isLight,
    BrewBackgroundMode.custom => customColorUsesDarkText(customColor),
    BrewBackgroundMode.image => false,
  };

  /// Fallback page colour behind the background layer.
  Color get baseColor => switch (mode) {
    BrewBackgroundMode.theme => theme.baseColor,
    BrewBackgroundMode.custom => customColor,
    BrewBackgroundMode.image => const Color(0xFF050506),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BrewBackgroundSelection &&
          other.mode == mode &&
          other.themeId == themeId &&
          other.customColor == customColor &&
          other.imagePath == imagePath;

  @override
  int get hashCode => Object.hash(mode, themeId, customColor, imagePath);
}

/// Paints the selected theme or custom colour. Gallery photos are painted by
/// `BrewV3Background` with [Image.file]; this painter only supplies the dark
/// fallback for that mode.
class BrewBackgroundPainter extends CustomPainter {
  const BrewBackgroundPainter({required this.selection});

  final BrewBackgroundSelection selection;

  static const Color _imageFallback = Color(0xFF050506);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    switch (selection.mode) {
      case BrewBackgroundMode.theme:
        paintBrewThemeLayers(canvas, size, selection.theme.layers);
      case BrewBackgroundMode.custom:
        canvas.drawRect(
          Offset.zero & size,
          Paint()..color = selection.customColor,
        );
      case BrewBackgroundMode.image:
        canvas.drawRect(
          Offset.zero & size,
          Paint()..color = _imageFallback,
        );
    }
  }

  @override
  bool shouldRepaint(covariant BrewBackgroundPainter oldDelegate) =>
      oldDelegate.selection != selection;
}
