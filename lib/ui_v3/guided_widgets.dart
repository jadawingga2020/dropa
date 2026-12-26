import 'package:material_ui/material_ui.dart';

import 'brew_v3_appearance.dart';
import 'brew_v3_themes.dart';
import 'brew_v3_tokens.dart';
import 'brew_v3_view.dart';

/// Shared building blocks for the guided drip mode pages. The guided pages use
/// the same painted background and light/dark palette (`BrewV3Appearance`) as
/// the rest of the app (`docs/guided/DROPA_GUIDED_MODE.md`: "หน้าตาใช้ธีมของ
/// แอพ").
TextStyle guidedSans({
  double size = 13,
  FontWeight weight = FontWeight.w400,
  required Color color,
  double? height,
  double? letterSpacing,
}) {
  return BrewV3Typography.sans(
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
  );
}

/// Orange-family ink readable on both dark and light cards.
Color guidedActionInk(BrewV3Appearance appearance) =>
    appearance.isLight ? const Color(0xFFB23A0C) : BrewV3Colors.accent;

Color guidedCardBorder(BrewV3Appearance appearance) => appearance.chartBorder;

InputDecoration guidedInputDecoration(
  BrewV3Appearance appearance, {
  String? hint,
  String? suffix,
}) {
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    isDense: true,
    filled: true,
    fillColor: appearance.buttonFill,
    hintText: hint,
    hintStyle: guidedSans(size: 14, color: appearance.textSub.withValues(alpha: 0.7)),
    suffixText: suffix,
    suffixStyle: guidedSans(size: 13, color: appearance.textSub),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
    enabledBorder: border(appearance.buttonBorder),
    focusedBorder: border(appearance.accent, 1.5),
    errorBorder: border(appearance.overTarget),
    focusedErrorBorder: border(appearance.overTarget, 1.5),
    errorStyle: guidedSans(size: 11, color: appearance.overTarget),
  );
}

/// Page scaffold: same painted background as the Brew screen, centred 430 px
/// column with a back/title bar.
class GuidedPageFrame extends StatelessWidget {
  const GuidedPageFrame({
    super.key,
    required this.background,
    required this.title,
    required this.titleKey,
    required this.child,
    this.onBack,
    this.backKey,
    this.trailing,
  });

  final BrewBackgroundSelection background;
  final String title;
  final Key titleKey;
  final Widget child;
  final VoidCallback? onBack;
  final Key? backKey;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final BrewV3Appearance appearance = BrewV3Appearance.of(background);
    void handleBack() {
      if (onBack != null) {
        onBack!();
        return;
      }
      final NavigatorState? navigator = Navigator.maybeOf(context);
      if (navigator != null && navigator.canPop()) {
        navigator.pop();
      }
    }

    return Scaffold(
      backgroundColor: background.baseColor,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned.fill(child: BrewV3Background(selection: background)),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Column(
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
                      child: Row(
                        children: <Widget>[
                          SizedBox(
                            width: 48,
                            height: 48,
                            child: BackButton(
                              key: backKey,
                              color: appearance.textPrimary,
                              onPressed: handleBack,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Expanded(
                            child: Text(
                              title,
                              key: titleKey,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: guidedSans(
                                size: 19,
                                weight: FontWeight.w700,
                                color: appearance.textPrimary,
                                height: 1.2,
                              ),
                            ),
                          ),
                          ?trailing,
                        ],
                      ),
                    ),
                    Expanded(child: child),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Translucent card used for every guided section.
class GuidedCard extends StatelessWidget {
  const GuidedCard({
    super.key,
    required this.appearance,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin = const EdgeInsets.only(bottom: 10),
  });

  final BrewV3Appearance appearance;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: appearance.chartCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: appearance.chartBorder),
      ),
      child: child,
    );
  }
}

/// Full-width primary (orange) or secondary button (prototype `.o` / default).
class GuidedButton extends StatelessWidget {
  const GuidedButton({
    super.key,
    required this.buttonKey,
    required this.label,
    required this.onTap,
    required this.appearance,
    this.primary = false,
    this.height = 50,
    this.labelKey,
  });

  final Key buttonKey;
  final Key? labelKey;
  final String label;
  final VoidCallback? onTap;
  final BrewV3Appearance appearance;
  final bool primary;
  final double height;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    final Color background = primary
        ? appearance.accent
        : appearance.buttonFill;
    final Color textColor = primary
        ? Colors.white
        : appearance.buttonText;
    final Color borderColor = primary
        ? Colors.transparent
        : appearance.buttonBorder;
    return Opacity(
      opacity: enabled ? 1.0 : 0.45,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: buttonKey,
          onTap: onTap,
          child: SizedBox(
            height: height,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  label,
                  key: labelKey,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: guidedSans(
                    size: 14.5,
                    weight: primary ? FontWeight.w700 : FontWeight.w600,
                    color: textColor,
                    height: 1.15,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Selectable pill (mode switch, taste rating, step result).
class GuidedChoiceChip extends StatelessWidget {
  const GuidedChoiceChip({
    super.key,
    required this.chipKey,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.appearance,
    this.labelKey,
    this.expand = false,
  });

  final Key chipKey;
  final Key? labelKey;
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final BrewV3Appearance appearance;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final Widget chip = Material(
      color: selected ? appearance.accent : appearance.buttonFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? appearance.accent : appearance.buttonBorder,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: chipKey,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Center(
            child: Text(
              label,
              key: labelKey,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: guidedSans(
                size: 13,
                weight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? Colors.white : appearance.buttonText,
                height: 1.15,
              ),
            ),
          ),
        ),
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: chip) : chip;
  }
}

/// Small outlined label pill, e.g. `ค่าประมาณ` / `เวลาโดยประมาณ`.
class GuidedBadge extends StatelessWidget {
  const GuidedBadge({
    super.key,
    required this.label,
    required this.appearance,
    this.textKey,
    this.emphasized = false,
  });

  final String label;
  final BrewV3Appearance appearance;
  final Key? textKey;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final Color ink = emphasized ? Colors.white : guidedActionInk(appearance);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: emphasized
            ? appearance.accent
            : appearance.accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: emphasized
              ? appearance.accent
              : appearance.accent.withValues(alpha: 0.55),
        ),
      ),
      child: Text(
        label,
        key: textKey,
        maxLines: 1,
        style: guidedSans(
          size: 10.5,
          weight: FontWeight.w700,
          color: ink,
          height: 1.1,
          letterSpacing: 0.1,
        ),
      ),
    );
  }
}
