import 'package:material_ui/material_ui.dart';

import '../recipes/drip_recipe.dart';
import 'brew_v3_appearance.dart';
import 'brew_v3_tokens.dart';

/// Orange-family ink that stays readable on both dark and light cards.
Color _actionInk(BrewV3Appearance appearance) =>
    appearance.isLight ? const Color(0xFFB23A0C) : BrewV3Colors.accent;

/// Badge shown for recipes whose timing in the source is approximate
/// (`"timing_estimated": true`).
class DripEstimatedBadge extends StatelessWidget {
  const DripEstimatedBadge({super.key, required this.appearance});

  final BrewV3Appearance appearance;

  static const String label = 'เวลาโดยประมาณ';

  @override
  Widget build(BuildContext context) {
    final Color ink = _actionInk(appearance);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: appearance.accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: appearance.accent.withValues(alpha: 0.55)),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: BrewV3Typography.sans(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
          height: 1.1,
          color: ink,
        ),
      ),
    );
  }
}

/// Active recipe guidance shown on the Brew screen between the Start/Reset row
/// and the history graph.
///
/// While a timer exists (Demo Mode) it shows the current step and action, the
/// current step's cumulative target weight (เป้าสะสม), the water temperature
/// and the countdown to the next step. Without a timer (Real Scale Mode
/// today) it shows the selected recipe's plan for step 1 with an honest
/// "no timer" placeholder instead of a fabricated clock.
class BrewRecipePanel extends StatelessWidget {
  const BrewRecipePanel({
    super.key,
    required this.progress,
    required this.appearance,
    this.compact = false,
    this.onChangeRecipe,
    this.onClearRecipe,
  });

  final DripBrewProgress progress;
  final BrewV3Appearance appearance;

  /// Slim 2-line bar used when the compact HUD above the Start/Reset row
  /// already displays step, target, temperature, remaining and action so
  /// nothing is duplicated or conflicts with no-scale units.
  final bool compact;
  final VoidCallback? onChangeRecipe;
  final VoidCallback? onClearRecipe;

  @override
  Widget build(BuildContext context) {
    final DripRecipe recipe = progress.recipe;
    final Color actionInk = _actionInk(appearance);
    final bool stepHasTemp = progress.currentStep.tempC != null;
    final String tempCaption = stepHasTemp
        ? 'อุณหภูมิน้ำขั้นนี้'
        : (recipe.tempC.contains('→') || recipe.tempC.contains('->')
              ? 'อุณหภูมิสูตร (${recipe.tempLabel})'
              : 'อุณหภูมิสูตร');
    final Color statusColor = switch (progress.phase) {
      DripBrewPhase.completed => appearance.targetGreen,
      DripBrewPhase.brewing || DripBrewPhase.paused => appearance.accent,
      DripBrewPhase.ready || DripBrewPhase.unavailable => appearance.textLabel,
    };

    if (compact) {
      return Container(
        key: const Key('brew-recipe-panel'),
        margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 7),
        decoration: BoxDecoration(
          color: appearance.chartCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: appearance.chartBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Row(
                children: <Widget>[
                  Text(
                    'โปรไฟล์ดริป',
                    maxLines: 1,
                    style: BrewV3Typography.sans(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                      color: actionInk,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      recipe.brewerName,
                      key: const Key('brew-recipe-name'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BrewV3Typography.sans(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: appearance.textPrimary,
                        height: 1.15,
                      ),
                    ),
                  ),
                  if (recipe.timingEstimated) ...<Widget>[
                    const SizedBox(width: 6),
                    DripEstimatedBadge(
                      key: const Key('brew-recipe-estimated-badge'),
                      appearance: appearance,
                    ),
                  ],
                ],
              ),
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          progress.statusLabel,
                          key: const Key('brew-recipe-status'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: BrewV3Typography.sans(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: statusColor,
                            height: 1.15,
                          ),
                        ),
                      ),
                      if (progress.elapsedClockText != null) ...<Widget>[
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            progress.elapsedClockText!,
                            key: const Key('brew-recipe-clock'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: BrewV3Typography.mono(
                              fontSize: 9.5,
                              color: appearance.textLabel,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                if (onChangeRecipe != null)
                  _PanelAction(
                    actionKey: const Key('brew-recipe-change'),
                    label: 'เปลี่ยนสูตร',
                    onTap: onChangeRecipe!,
                    color: actionInk,
                    compact: true,
                  ),
                if (onClearRecipe != null)
                  _PanelAction(
                    actionKey: const Key('brew-recipe-clear'),
                    label: 'ล้างสูตร',
                    onTap: onClearRecipe!,
                    color: appearance.textSub,
                    compact: true,
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Text(
                'ที่มา: ${recipe.sourceHosts.join(' · ')}',
                key: const Key('brew-recipe-sources'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: BrewV3Typography.sans(
                  fontSize: 9.5,
                  color: appearance.textLabel,
                  height: 1.1,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      key: const Key('brew-recipe-panel'),
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: appearance.chartCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: appearance.chartBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'โปรไฟล์ดริป',
                maxLines: 1,
                style: BrewV3Typography.sans(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                  color: actionInk,
                  height: 1.1,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  recipe.brewerName,
                  key: const Key('brew-recipe-name'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: BrewV3Typography.sans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: appearance.textPrimary,
                    height: 1.15,
                  ),
                ),
              ),
              if (recipe.timingEstimated) ...<Widget>[
                const SizedBox(width: 6),
                DripEstimatedBadge(
                  key: const Key('brew-recipe-estimated-badge'),
                  appearance: appearance,
                ),
              ],
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: <Widget>[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        progress.statusLabel,
                        key: const Key('brew-recipe-status'),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: BrewV3Typography.sans(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                          height: 1.15,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '·',
                      style: BrewV3Typography.sans(
                        fontSize: 11,
                        color: appearance.textLabel,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        progress.stepCounterText,
                        key: const Key('brew-recipe-step'),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: BrewV3Typography.sans(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: appearance.textPrimary,
                          height: 1.15,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (progress.elapsedClockText != null) ...<Widget>[
                const SizedBox(width: 6),
                Text(
                  progress.elapsedClockText!,
                  key: const Key('brew-recipe-clock'),
                  maxLines: 1,
                  style: BrewV3Typography.mono(
                    fontSize: 10.5,
                    color: appearance.textLabel,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 3),
          Text(
            progress.currentStep.action,
            key: const Key('brew-recipe-action'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BrewV3Typography.sans(
              fontSize: 11.5,
              color: appearance.textSub,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: _RecipeMetric(
                  tileKey: const Key('brew-recipe-target-tile'),
                  valueKey: const Key('brew-recipe-target'),
                  label: 'เป้าสะสม',
                  value: '${formatDripGrams(progress.cumulativeTargetG)} g',
                  caption: 'รวม ${formatDripGrams(recipe.waterG)} g',
                  appearance: appearance,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _RecipeMetric(
                  tileKey: const Key('brew-recipe-temp-tile'),
                  valueKey: const Key('brew-recipe-temp'),
                  label: 'อุณหภูมิ',
                  value: progress.temperatureValueText,
                  caption: tempCaption,
                  appearance: appearance,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _RecipeMetric(
                  tileKey: const Key('brew-recipe-countdown-tile'),
                  valueKey: const Key('brew-recipe-countdown'),
                  label: 'ขั้นถัดไป',
                  value: progress.countdownValueText,
                  caption: progress.countdownCaptionText,
                  appearance: appearance,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'ที่มา: ${recipe.sourceHosts.join(' · ')}',
                  key: const Key('brew-recipe-sources'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: BrewV3Typography.sans(
                    fontSize: 10,
                    color: appearance.textLabel,
                    height: 1.2,
                  ),
                ),
              ),
              if (onChangeRecipe != null)
                _PanelAction(
                  actionKey: const Key('brew-recipe-change'),
                  label: 'เปลี่ยนสูตร',
                  onTap: onChangeRecipe!,
                  color: actionInk,
                ),
              if (onClearRecipe != null)
                _PanelAction(
                  actionKey: const Key('brew-recipe-clear'),
                  label: 'ล้างสูตร',
                  onTap: onClearRecipe!,
                  color: appearance.textSub,
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            progress.disclaimerTh,
            key: const Key('brew-recipe-disclaimer'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: BrewV3Typography.sans(
              fontSize: 10,
              color: appearance.textLabel,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _RecipeMetric extends StatelessWidget {
  const _RecipeMetric({
    required this.tileKey,
    required this.valueKey,
    required this.label,
    required this.value,
    required this.caption,
    required this.appearance,
  });

  final Key tileKey;
  final Key valueKey;
  final String label;
  final String value;
  final String caption;
  final BrewV3Appearance appearance;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: tileKey,
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 7),
      decoration: BoxDecoration(
        color: appearance.sheetButtonFill,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: appearance.chartBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            style: BrewV3Typography.sans(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: appearance.textLabel,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            key: valueKey,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BrewV3Typography.sans(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: appearance.textPrimary,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BrewV3Typography.sans(
              fontSize: 9.5,
              color: appearance.textLabel,
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }
}

class _PanelAction extends StatelessWidget {
  const _PanelAction({
    required this.actionKey,
    required this.label,
    required this.onTap,
    required this.color,
    this.compact = false,
  });

  final Key actionKey;
  final String label;
  final VoidCallback onTap;
  final Color color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: actionKey,
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: compact ? 28 : 32,
              minWidth: compact ? 36 : 44,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 5 : 7,
                vertical: compact ? 5 : 7,
              ),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  maxLines: 1,
                  style: BrewV3Typography.sans(
                    fontSize: compact ? 10.5 : 11,
                    fontWeight: FontWeight.w700,
                    color: color,
                    height: 1.1,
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
