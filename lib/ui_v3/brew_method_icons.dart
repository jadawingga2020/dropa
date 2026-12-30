import 'package:material_ui/material_ui.dart';

import '../journal/brew_journal_models.dart';
import 'brew_v3_appearance.dart';
import 'brew_v3_tokens.dart';

/// Minimal handcrafted vector line icon for a [BrewMethod].
class BrewMethodIcon extends StatelessWidget {
  const BrewMethodIcon({
    super.key,
    required this.method,
    this.size = 28,
    required this.color,
    this.accentColor,
  });

  final BrewMethod method;
  final double size;
  final Color color;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: BrewMethodIconPainter(
          method: method,
          color: color,
          accentColor: accentColor,
        ),
      ),
    );
  }
}

/// Vector line icon painter (48×48 logical artboard) for every [BrewMethod].
class BrewMethodIconPainter extends CustomPainter {
  const BrewMethodIconPainter({
    required this.method,
    required this.color,
    this.accentColor,
  });

  final BrewMethod method;
  final Color color;
  final Color? accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48.0, size.height / 48.0);

    final Paint stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final Paint thin = Paint()
      ..color = color.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final Paint accent = Paint()
      ..color = accentColor ?? color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final Paint fillAccent = Paint()
      ..color = (accentColor ?? color).withValues(alpha: 0.22)
      ..style = PaintingStyle.fill;

    switch (method) {
      case BrewMethod.v60:
        _drawV60(canvas, stroke, thin, fillAccent);
      case BrewMethod.origami:
        _drawOrigami(canvas, stroke, thin);
      case BrewMethod.harioSwitch:
        _drawSwitch(canvas, stroke, thin, accent);
      case BrewMethod.kalitaWave:
        _drawKalitaWave(canvas, stroke, thin);
      case BrewMethod.kalita:
        _drawKalita(canvas, stroke, thin);
      case BrewMethod.orea:
      case BrewMethod.soloFlat:
        _drawFlatBed(canvas, stroke, thin, method == BrewMethod.orea);
      case BrewMethod.ufo:
        _drawUfo(canvas, stroke, thin, accent);
      case BrewMethod.chemex:
        _drawChemex(canvas, stroke, thin, accent);
      case BrewMethod.clever:
        _drawClever(canvas, stroke, thin);
      case BrewMethod.aeropress:
        _drawAeroPress(canvas, stroke, thin, inverted: false);
      case BrewMethod.aeropressInverted:
        _drawAeroPress(canvas, stroke, thin, inverted: true);
      case BrewMethod.frenchPress:
        _drawFrenchPress(canvas, stroke, thin);
      case BrewMethod.mokaPot:
        _drawMokaPot(canvas, stroke, thin);
      case BrewMethod.woodneck:
        _drawWoodneck(canvas, stroke, thin, accent);
      case BrewMethod.custom:
        _drawCustomDrop(canvas, stroke, fillAccent);
    }

    canvas.restore();
  }

  void _drawV60(Canvas c, Paint s, Paint t, Paint fill) {
    final Path cone = Path()
      ..moveTo(9, 12)
      ..lineTo(36, 12)
      ..lineTo(26, 36)
      ..lineTo(19, 36)
      ..close();
    c.drawPath(cone, fill);
    c.drawPath(cone, s);
    // Base flange.
    c.drawLine(const Offset(12, 37), const Offset(33, 37), s);
    // Spiral ribs.
    c.drawLine(const Offset(15, 13), const Offset(21, 33), t);
    c.drawLine(const Offset(22.5, 13), const Offset(22.5, 33), t);
    c.drawLine(const Offset(30, 13), const Offset(24, 33), t);
    // Side handle.
    c.drawPath(
      Path()
        ..moveTo(35, 15)
        ..cubicTo(42, 15, 42, 26, 31, 29),
      s,
    );
  }

  void _drawOrigami(Canvas c, Paint s, Paint t) {
    c.drawPath(
      Path()
        ..moveTo(8, 12)
        ..lineTo(40, 12)
        ..lineTo(28, 35)
        ..lineTo(20, 35)
        ..close(),
      s,
    );
    for (final double x in <double>[13, 18, 24, 30, 35]) {
      final double bx = 24 + (x - 24) * 0.28;
      c.drawLine(Offset(x, 12), Offset(bx, 35), t);
    }
    c.drawLine(const Offset(15, 37.5), const Offset(33, 37.5), s);
  }

  void _drawSwitch(Canvas c, Paint s, Paint t, Paint a) {
    c.drawPath(
      Path()
        ..moveTo(10, 10)
        ..lineTo(38, 10)
        ..lineTo(28, 31)
        ..lineTo(20, 31)
        ..close(),
      s,
    );
    c.drawLine(const Offset(17, 11), const Offset(22, 29), t);
    c.drawLine(const Offset(24, 11), const Offset(24, 29), t);
    c.drawLine(const Offset(31, 11), const Offset(26, 29), t);
    // Silicone base & toggle switch.
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(16, 31, 16, 7),
        const Radius.circular(2.5),
      ),
      s,
    );
    c.drawLine(const Offset(11, 39), const Offset(37, 39), s);
    c.drawLine(const Offset(32, 34.5), const Offset(39, 31), a);
    c.drawCircle(const Offset(24, 34.5), 2.0, a);
  }

  void _drawKalitaWave(Canvas c, Paint s, Paint t) {
    c.drawPath(
      Path()
        ..moveTo(10, 14)
        ..lineTo(35, 14)
        ..lineTo(31, 33)
        ..lineTo(14, 33)
        ..close(),
      s,
    );
    for (final double y in <double>[19, 24, 29]) {
      final double dx = (y - 14) * 0.19;
      c.drawLine(Offset(10.5 + dx, y), Offset(34.5 - dx, y), t);
    }
    c.drawLine(const Offset(9, 35.5), const Offset(36, 35.5), s);
    c.drawPath(
      Path()
        ..moveTo(34.5, 17)
        ..cubicTo(41.5, 17, 41.5, 29, 32, 29),
      s,
    );
  }

  void _drawKalita(Canvas c, Paint s, Paint t) {
    c.drawPath(
      Path()
        ..moveTo(11, 13)
        ..lineTo(34, 13)
        ..lineTo(29, 34)
        ..lineTo(16, 34)
        ..close(),
      s,
    );
    c.drawLine(const Offset(17, 14), const Offset(19, 33), t);
    c.drawLine(const Offset(28, 14), const Offset(26, 33), t);
    c.drawLine(const Offset(11, 36.5), const Offset(34, 36.5), s);
    c.drawPath(
      Path()
        ..moveTo(33.5, 16)
        ..cubicTo(40, 16, 40, 27, 30.5, 28),
      s,
    );
  }

  void _drawFlatBed(Canvas c, Paint s, Paint t, bool wideRim) {
    if (wideRim) {
      c.drawLine(const Offset(9, 13), const Offset(39, 13), s);
    }
    c.drawPath(
      Path()
        ..moveTo(12, 13)
        ..lineTo(36, 13)
        ..lineTo(33, 33)
        ..lineTo(15, 33)
        ..close(),
      s,
    );
    c.drawLine(const Offset(11, 35), const Offset(37, 35), s);
    c.drawLine(const Offset(18, 35), const Offset(18, 39), t);
    c.drawLine(const Offset(24, 35), const Offset(24, 39), t);
    c.drawLine(const Offset(30, 35), const Offset(30, 39), t);
  }

  void _drawUfo(Canvas c, Paint s, Paint t, Paint a) {
    c.drawPath(
      Path()
        ..moveTo(6, 16)
        ..lineTo(42, 16)
        ..lineTo(28, 35)
        ..lineTo(20, 35)
        ..close(),
      s,
    );
    c.drawLine(const Offset(13, 17), const Offset(22, 34), t);
    c.drawLine(const Offset(35, 17), const Offset(26, 34), t);
    c.drawLine(const Offset(11, 13), const Offset(37, 13), a);
    c.drawLine(const Offset(16, 37.5), const Offset(32, 37.5), s);
  }

  void _drawChemex(Canvas c, Paint s, Paint t, Paint a) {
    c.drawPath(
      Path()
        ..moveTo(13, 8)
        ..lineTo(35, 8)
        ..lineTo(27.5, 21)
        ..lineTo(36, 39)
        ..quadraticBezierTo(36, 41, 33, 41)
        ..lineTo(15, 41)
        ..quadraticBezierTo(12, 41, 12, 39)
        ..lineTo(20.5, 21)
        ..close(),
      s,
    );
    // Wooden collar + tie.
    c.drawLine(const Offset(19, 21), const Offset(29, 21), a);
    c.drawLine(const Offset(18.5, 25), const Offset(29.5, 25), a);
    c.drawCircle(const Offset(24, 23), 1.6, a);
    // Subtle liquid level line.
    c.drawLine(const Offset(15, 34), const Offset(33, 34), t);
  }

  void _drawClever(Canvas c, Paint s, Paint t) {
    c.drawLine(const Offset(9, 11), const Offset(36, 11), s);
    c.drawPath(
      Path()
        ..moveTo(11, 11)
        ..lineTo(34, 11)
        ..lineTo(30, 32)
        ..lineTo(15, 32)
        ..close(),
      s,
    );
    c.drawLine(const Offset(13, 36), const Offset(32, 36), s);
    c.drawLine(const Offset(16, 32), const Offset(16, 36), t);
    c.drawLine(const Offset(29, 32), const Offset(29, 36), t);
    c.drawPath(
      Path()
        ..moveTo(33.5, 14)
        ..cubicTo(41, 14, 41, 29, 31, 30),
      s,
    );
  }

  void _drawAeroPress(Canvas c, Paint s, Paint t, {required bool inverted}) {
    if (!inverted) {
      c.drawLine(const Offset(16, 8), const Offset(32, 8), s);
      c.drawRect(const Rect.fromLTWH(20, 8, 8, 13), s);
      c.drawRect(const Rect.fromLTWH(17, 21, 14, 16), s);
      c.drawLine(const Offset(13, 37), const Offset(35, 37), s);
      c.drawLine(const Offset(18, 39.5), const Offset(30, 39.5), t);
    } else {
      c.drawLine(const Offset(18, 8.5), const Offset(30, 8.5), t);
      c.drawLine(const Offset(13, 11), const Offset(35, 11), s);
      c.drawRect(const Rect.fromLTWH(17, 11, 14, 16), s);
      c.drawRect(const Rect.fromLTWH(20, 27, 8, 13), s);
      c.drawLine(const Offset(16, 40), const Offset(32, 40), s);
    }
  }

  void _drawFrenchPress(Canvas c, Paint s, Paint t) {
    c.drawLine(const Offset(24, 6), const Offset(24, 13), s);
    c.drawCircle(const Offset(24, 6), 1.8, s);
    c.drawLine(const Offset(13, 13), const Offset(32, 13), s);
    c.drawRRect(
      RRect.fromRectAndCorners(
        const Rect.fromLTWH(14, 13, 17, 27),
        bottomLeft: const Radius.circular(3),
        bottomRight: const Radius.circular(3),
      ),
      s,
    );
    // Plunger rod & mesh screen.
    c.drawLine(const Offset(22.5, 13), const Offset(22.5, 29), t);
    c.drawLine(const Offset(15, 29), const Offset(30, 29), t);
    c.drawLine(const Offset(12, 40), const Offset(33, 40), s);
    // Handle.
    c.drawPath(
      Path()
        ..moveTo(31, 18)
        ..cubicTo(39, 18, 39, 34, 31, 34),
      s,
    );
  }

  void _drawMokaPot(Canvas c, Paint s, Paint t) {
    // Lid knob.
    c.drawCircle(const Offset(24, 7.5), 1.8, s);
    // Upper chamber.
    c.drawPath(
      Path()
        ..moveTo(14, 12)
        ..lineTo(34, 12)
        ..lineTo(30, 25)
        ..lineTo(18, 25)
        ..close(),
      s,
    );
    c.drawLine(const Offset(24, 12), const Offset(24, 25), t);
    // Lower boiler.
    c.drawPath(
      Path()
        ..moveTo(17, 25)
        ..lineTo(31, 25)
        ..lineTo(34, 40)
        ..lineTo(14, 40)
        ..close(),
      s,
    );
    c.drawLine(const Offset(24, 25), const Offset(24, 40), t);
    // Side handle & spout.
    c.drawPath(
      Path()
        ..moveTo(32.5, 14)
        ..cubicTo(40, 14, 40, 24, 31, 24),
      s,
    );
    c.drawLine(const Offset(14, 12), const Offset(10, 10), s);
  }

  void _drawWoodneck(Canvas c, Paint s, Paint t, Paint a) {
    c.drawPath(
      Path()
        ..moveTo(13, 10)
        ..lineTo(35, 10)
        ..lineTo(29.5, 22)
        ..lineTo(36, 38)
        ..quadraticBezierTo(35.5, 41, 32, 41)
        ..lineTo(16, 41)
        ..quadraticBezierTo(12.5, 41, 12, 38)
        ..lineTo(18.5, 22)
        ..close(),
      s,
    );
    c.drawLine(const Offset(18, 22), const Offset(30, 22), a);
    c.drawLine(const Offset(18, 25.5), const Offset(30, 25.5), a);
    c.drawLine(const Offset(15.5, 34), const Offset(32.5, 34), t);
  }

  void _drawCustomDrop(Canvas c, Paint s, Paint fill) {
    final Path drop = Path()
      ..moveTo(24, 8)
      ..cubicTo(14, 21, 12, 28, 12, 31)
      ..arcToPoint(
        const Offset(36, 31),
        radius: const Radius.circular(12),
        clockwise: false,
      )
      ..cubicTo(36, 28, 34, 21, 24, 8)
      ..close();
    c.drawPath(drop, fill);
    c.drawPath(drop, s);
  }

  @override
  bool shouldRepaint(covariant BrewMethodIconPainter oldDelegate) =>
      oldDelegate.method != method ||
      oldDelegate.color != color ||
      oldDelegate.accentColor != accentColor;
}

/// Visual bottom sheet grid picker for choosing a [BrewMethod].
class BrewMethodPickerSheet extends StatefulWidget {
  const BrewMethodPickerSheet({
    super.key,
    required this.selected,
    required this.appearance,
  });

  final BrewMethod selected;
  final BrewV3Appearance appearance;

  @override
  State<BrewMethodPickerSheet> createState() => _BrewMethodPickerSheetState();
}

class _BrewMethodPickerSheetState extends State<BrewMethodPickerSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final BrewV3Appearance a = widget.appearance;
    final String q = _query.trim().toLowerCase();
    final List<BrewMethod> items = q.isEmpty
        ? BrewMethod.values
        : BrewMethod.values
              .where(
                (BrewMethod m) =>
                    m.label.toLowerCase().contains(q) ||
                    m.subtitle.toLowerCase().contains(q) ||
                    m.category.toLowerCase().contains(q),
              )
              .toList(growable: false);

    return Material(
      key: const Key('brew-method-picker-sheet'),
      color: a.sheetSurface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        side: BorderSide(color: a.sheetBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            16 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: a.sheetSubText.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'เลือกอุปกรณ์ชง',
                      style: BrewV3Typography.sans(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: a.sheetText,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: a.sheetSubText),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              TextField(
                key: const Key('brew-method-search'),
                controller: _searchCtrl,
                onChanged: (String v) => setState(() => _query = v),
                style: BrewV3Typography.sans(fontSize: 13, color: a.sheetText),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: a.sheetSubText,
                  ),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'ล้างคำค้นหา',
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: a.sheetSubText,
                          ),
                          onPressed: () => setState(() {
                            _searchCtrl.clear();
                            _query = '';
                          }),
                        ),
                  hintText: 'ค้นหาอุปกรณ์ เช่น V60, Origami, AeroPress',
                  hintStyle: BrewV3Typography.sans(
                    fontSize: 12.5,
                    color: a.sheetSubText,
                  ),
                  filled: true,
                  fillColor: a.sheetButtonFill,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: a.sheetBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: a.sheetBorder),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 380),
                  child: GridView.builder(
                    shrinkWrap: true,
                    itemCount: items.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 0.92,
                        ),
                    itemBuilder: (BuildContext context, int index) {
                      final BrewMethod method = items[index];
                      final bool active = method == widget.selected;
                      return Material(
                        color: active
                            ? a.accent.withValues(alpha: 0.16)
                            : a.sheetButtonFill,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: active ? a.accent : a.sheetBorder,
                            width: active ? 1.5 : 1,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: Key('brew-method-tile-${method.id}'),
                          onTap: () => Navigator.of(context).pop(method),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 8,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                BrewMethodIcon(
                                  method: method,
                                  size: 38,
                                  color: active ? a.accent : a.sheetText,
                                  accentColor: a.accent,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  method.label,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: BrewV3Typography.sans(
                                    fontSize: 11,
                                    fontWeight: active
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: active ? a.accent : a.sheetText,
                                    height: 1.15,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
