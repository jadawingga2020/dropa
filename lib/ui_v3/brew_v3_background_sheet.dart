import 'package:material_ui/material_ui.dart';

import 'brew_v3_appearance.dart';
import 'brew_v3_themes.dart';
import 'brew_v3_tokens.dart';

/// Outcome chosen from the "เลือกพื้นหลัง" bottom sheet
/// (`docs/DROPA_THEMES.md`).
@immutable
sealed class BrewBackgroundSheetResult {
  const BrewBackgroundSheetResult();
}

/// One of the 10 painted themes was tapped.
final class BrewThemeSelected extends BrewBackgroundSheetResult {
  const BrewThemeSelected(this.themeId);

  final int themeId;
}

/// "รูปจากคลัง": the sheet closes and the gallery picker is opened.
final class BrewGalleryRequested extends BrewBackgroundSheetResult {
  const BrewGalleryRequested();
}

/// "ใช้สีนี้" in the custom-colour editor.
final class BrewCustomColorSelected extends BrewBackgroundSheetResult {
  const BrewCustomColorSelected(this.color);

  final Color color;
}

/// Bottom sheet contents for choosing the Brew background.
///
/// Layout per `docs/DROPA_THEMES.md`:
///  * title "เลือกพื้นหลัง" + close button;
///  * 5×2 grid of the 10 themes (the selected one has an orange `#FF5A1F`
///    frame, the previews are painted with the same [BrewBackgroundPainter]
///    as the real screen);
///  * "รูปจากคลัง" and "สีเอง" actions, highlighted when that mode is active;
///  * "สีเอง" opens an in-sheet editor with R/G/B sliders, hex value, a live
///    preview whose text follows `0.3R + 0.59G + 0.11B > 140` and an apply
///    button.
///
/// Choosing a theme / gallery / custom colour calls [Navigator.pop] with a
/// [BrewBackgroundSheetResult] (or [onResult] when the sheet is hosted
/// without a route, e.g. in render tests).
class BrewBackgroundSheet extends StatefulWidget {
  const BrewBackgroundSheet({
    super.key,
    required this.selection,
    this.onResult,
    this.onClose,
  });

  /// Currently active background; decides the selected theme frame and the
  /// active "รูปจากคลัง" / "สีเอง" highlight.
  final BrewBackgroundSelection selection;

  /// Called when there is no route to pop (standalone hosting).
  final ValueChanged<BrewBackgroundSheetResult>? onResult;

  /// Called when the close button is used and there is no route to pop.
  final VoidCallback? onClose;

  @override
  State<BrewBackgroundSheet> createState() => _BrewBackgroundSheetState();
}

class _BrewBackgroundSheetState extends State<BrewBackgroundSheet> {
  bool _editingCustom = false;
  late Color _draftColor;

  @override
  void initState() {
    super.initState();
    _draftColor = widget.selection.mode == BrewBackgroundMode.custom
        ? widget.selection.customColor
        : kBrewV3DefaultCustomColor;
  }

  void _finish(BrewBackgroundSheetResult result) {
    final NavigatorState? navigator = Navigator.maybeOf(context);
    if (navigator != null && navigator.canPop()) {
      navigator.pop(result);
    }
    widget.onResult?.call(result);
  }

  void _close() {
    final NavigatorState? navigator = Navigator.maybeOf(context);
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
    }
    widget.onClose?.call();
  }

  @override
  Widget build(BuildContext context) {
    final BrewV3Appearance appearance = BrewV3Appearance.of(widget.selection);
    return Material(
      color: Colors.transparent,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: appearance.sheetSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: Border(top: BorderSide(color: appearance.sheetBorder)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            child: _editingCustom
                ? _buildCustomEditor(appearance)
                : _buildThemePicker(appearance),
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Theme picker
  // -------------------------------------------------------------------------

  Widget _buildThemePicker(BrewV3Appearance appearance) {
    final bool galleryActive =
        widget.selection.mode == BrewBackgroundMode.image;
    final bool customActive =
        widget.selection.mode == BrewBackgroundMode.custom;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _SheetHeader(
          appearance: appearance,
          title: 'เลือกพื้นหลัง',
          titleKey: const Key('brew-theme-sheet-title'),
          leading: const SizedBox.shrink(),
          onClose: _close,
        ),
        const SizedBox(height: 10),
        GridView.count(
          key: const Key('brew-theme-grid'),
          crossAxisCount: 5,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 6,
          childAspectRatio: 0.7,
          children: <Widget>[
            for (final BrewBackgroundTheme theme in kBrewBackgroundThemes)
              _ThemeTile(
                theme: theme,
                selected:
                    widget.selection.mode == BrewBackgroundMode.theme &&
                    widget.selection.themeId == theme.id,
                appearance: appearance,
                onTap: () => _finish(BrewThemeSelected(theme.id)),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: _SheetActionButton(
                key: const Key('brew-theme-gallery-button'),
                label: 'รูปจากคลัง',
                active: galleryActive,
                appearance: appearance,
                onTap: () => _finish(const BrewGalleryRequested()),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _SheetActionButton(
                key: const Key('brew-theme-custom-button'),
                label: 'สีเอง',
                active: customActive,
                appearance: appearance,
                onTap: () => setState(() => _editingCustom = true),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // Custom colour editor
  // -------------------------------------------------------------------------

  Widget _buildCustomEditor(BrewV3Appearance appearance) {
    final int r = (_draftColor.r * 255.0).round().clamp(0, 255);
    final int g = (_draftColor.g * 255.0).round().clamp(0, 255);
    final int b = (_draftColor.b * 255.0).round().clamp(0, 255);
    final bool darkText = customColorUsesDarkText(_draftColor);
    final Color previewText = darkText ? kBrewV3LightTextColor : Colors.white;
    final String hex =
        '#${(_draftColor.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _SheetHeader(
          appearance: appearance,
          title: 'สีพื้นหลังเอง',
          titleKey: const Key('brew-custom-title'),
          leading: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _SheetSmallButton(
              key: const Key('brew-custom-back-button'),
              label: 'ย้อนกลับ',
              appearance: appearance,
              onTap: () => setState(() => _editingCustom = false),
            ),
          ),
          onClose: _close,
        ),
        const SizedBox(height: 10),
        Container(
          key: const Key('brew-custom-preview'),
          height: 88,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: _draftColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: appearance.tileBorder),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '128.5 g',
                      key: const Key('brew-custom-preview-number'),
                      maxLines: 1,
                      style: BrewV3Typography.sans(
                        fontSize: 27,
                        fontWeight: FontWeight.w700,
                        color: previewText,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'ตัวอย่างตัวหนังสือและตัวเลข',
                      key: const Key('brew-custom-preview-label'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BrewV3Typography.sans(
                        fontSize: 11.5,
                        color: previewText,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: previewText.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  darkText ? 'ตัวหนังสือเข้ม' : 'ตัวหนังสือสว่าง',
                  key: const Key('brew-custom-preview-contrast'),
                  maxLines: 1,
                  style: BrewV3Typography.sans(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: previewText,
                    height: 1.1,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Text(
              hex,
              key: const Key('brew-custom-hex'),
              style: BrewV3Typography.mono(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: appearance.sheetText,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'R $r · G $g · B $b',
                key: const Key('brew-custom-rgb'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: BrewV3Typography.sans(
                  fontSize: 11.5,
                  color: appearance.sheetSubText,
                  height: 1.2,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _ChannelSlider(
          channel: 'R',
          sliderKey: const Key('brew-custom-r-slider'),
          valueKey: const Key('brew-custom-r-value'),
          value: r,
          appearance: appearance,
          onChanged: (int v) => setState(
            () => _draftColor = Color.fromARGB(255, v, g, b),
          ),
        ),
        _ChannelSlider(
          channel: 'G',
          sliderKey: const Key('brew-custom-g-slider'),
          valueKey: const Key('brew-custom-g-value'),
          value: g,
          appearance: appearance,
          onChanged: (int v) => setState(
            () => _draftColor = Color.fromARGB(255, r, v, b),
          ),
        ),
        _ChannelSlider(
          channel: 'B',
          sliderKey: const Key('brew-custom-b-slider'),
          valueKey: const Key('brew-custom-b-value'),
          value: b,
          appearance: appearance,
          onChanged: (int v) => setState(
            () => _draftColor = Color.fromARGB(255, r, g, v),
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          key: const Key('brew-custom-apply-button'),
          behavior: HitTestBehavior.opaque,
          onTap: () =>
              _finish(BrewCustomColorSelected(_draftColor)),
          child: Container(
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: BrewV3Colors.accent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'ใช้สีนี้',
              style: BrewV3Typography.sans(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                // Dark ink on the orange accent gives the best contrast.
                color: const Color(0xFF1A0F0A),
                height: 1.15,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SheetHeader extends StatelessWidget {
  const _SheetHeader({
    required this.appearance,
    required this.title,
    required this.titleKey,
    required this.leading,
    required this.onClose,
  });

  final BrewV3Appearance appearance;
  final String title;
  final Key titleKey;
  final Widget leading;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: Row(
        children: <Widget>[
          leading,
          Expanded(
            child: Text(
              title,
              key: titleKey,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: BrewV3Typography.sans(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: appearance.sheetText,
                height: 1.2,
              ),
            ),
          ),
          const SizedBox(width: 8),
          _SheetSmallButton(
            key: const Key('brew-theme-sheet-close'),
            label: 'ปิด',
            appearance: appearance,
            onTap: onClose,
          ),
        ],
      ),
    );
  }
}

class _SheetSmallButton extends StatelessWidget {
  const _SheetSmallButton({
    super.key,
    required this.label,
    required this.appearance,
    required this.onTap,
  });

  final String label;
  final BrewV3Appearance appearance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: appearance.sheetButtonFill,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: appearance.sheetButtonBorder),
          ),
          child: Text(
            label,
            maxLines: 1,
            style: BrewV3Typography.sans(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: appearance.sheetText,
              height: 1.1,
            ),
          ),
        ),
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.theme,
    required this.selected,
    required this.appearance,
    required this.onTap,
  });

  final BrewBackgroundTheme theme;
  final bool selected;
  final BrewV3Appearance appearance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color frameColor = selected
        ? BrewV3Colors.accent
        : appearance.tileBorder;
    final double frameWidth = selected ? 2.5 : 1.0;
    return Semantics(
      button: true,
      selected: selected,
      label: 'ธีม ${theme.name}',
      child: GestureDetector(
        key: Key('brew-theme-tile-${theme.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: Container(
                key: Key('brew-theme-frame-${theme.id}'),
                padding: EdgeInsets.all(frameWidth),
                decoration: BoxDecoration(
                  color: frameColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10 - frameWidth),
                  child: CustomPaint(
                    painter: BrewBackgroundPainter(
                      selection: BrewBackgroundSelection.theme(theme.id),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              theme.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: BrewV3Typography.sans(
                fontSize: 10,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: appearance.sheetText,
                height: 1.15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetActionButton extends StatelessWidget {
  const _SheetActionButton({
    super.key,
    required this.label,
    required this.active,
    required this.appearance,
    required this.onTap,
  });

  final String label;
  final bool active;
  final BrewV3Appearance appearance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: appearance.sheetButtonFill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? BrewV3Colors.accent : appearance.sheetButtonBorder,
              width: active ? 2.0 : 1.0,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            style: BrewV3Typography.sans(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: active ? BrewV3Colors.accent : appearance.sheetText,
              height: 1.15,
            ),
          ),
        ),
      ),
    );
  }
}

class _ChannelSlider extends StatelessWidget {
  const _ChannelSlider({
    required this.channel,
    required this.sliderKey,
    required this.valueKey,
    required this.value,
    required this.appearance,
    required this.onChanged,
  });

  final String channel;
  final Key sliderKey;
  final Key valueKey;
  final int value;
  final BrewV3Appearance appearance;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 16,
            child: Text(
              channel,
              style: BrewV3Typography.sans(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: appearance.sheetSubText,
                height: 1.1,
              ),
            ),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderThemeData(
                trackHeight: 3,
                activeTrackColor: BrewV3Colors.accent,
                inactiveTrackColor: appearance.sheetButtonBorder,
                thumbColor: BrewV3Colors.accent,
                overlayColor: BrewV3Colors.accent.withValues(alpha: 0.14),
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                trackShape: const RoundedRectSliderTrackShape(),
                showValueIndicator: ShowValueIndicator.never,
              ),
              child: Slider(
                key: sliderKey,
                value: value.toDouble(),
                min: 0,
                max: 255,
                divisions: 255,
                onChanged: (double v) => onChanged(v.round()),
              ),
            ),
          ),
          SizedBox(
            width: 30,
            child: Text(
              '$value',
              key: valueKey,
              maxLines: 1,
              textAlign: TextAlign.right,
              style: BrewV3Typography.mono(
                fontSize: 11.5,
                color: appearance.sheetText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
