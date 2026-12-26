import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../guided/guided_brew_engine.dart';
import '../guided/guided_log.dart';
import '../recipes/drip_recipe.dart';
import 'brew_v3_appearance.dart';
import 'brew_v3_recipe_panel.dart';
import 'brew_v3_themes.dart';
import 'brew_v3_tokens.dart';
import 'guided_widgets.dart';

/// Post-brew screen: taste rating + one-at-a-time adjustment advice, notes and
/// the per-step results summary. "บันทึก" stores the entry in the on-device
/// logbook and returns to the guided home.
class GuidedFinishPage extends StatefulWidget {
  const GuidedFinishPage({
    super.key,
    required this.background,
    required this.plan,
    required this.outcomes,
    required this.elapsedSeconds,
    required this.settings,
    required this.noScale,
    required this.store,
    required this.clock,
  });

  final BrewBackgroundSelection background;
  final GuidedPlan plan;
  final List<GuidedPourOutcome?> outcomes;
  final int elapsedSeconds;
  final GuidedSettings settings;
  final bool noScale;
  final GuidedStore store;
  final DateTime Function() clock;

  @override
  State<GuidedFinishPage> createState() => _GuidedFinishPageState();
}

class _GuidedFinishPageState extends State<GuidedFinishPage> {
  GuidedTaste? _taste;
  final TextEditingController _noteController = TextEditingController();
  bool _saving = false;
  String? _saveError;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) {
      return;
    }
    setState(() {
      _saving = true;
      _saveError = null;
    });
    final DateTime now = widget.clock();
    final GuidedBrewEntry entry = buildGuidedBrewEntry(
      id: 'guided-${now.microsecondsSinceEpoch}',
      createdAt: now,
      plan: widget.plan,
      outcomes: widget.outcomes,
      elapsedSeconds: widget.elapsedSeconds,
      settings: widget.settings,
      noScale: widget.noScale,
      taste: _taste,
      note: _noteController.text,
    );
    try {
      final List<GuidedBrewEntry> existing = await widget.store.loadEntries();
      await widget.store.saveEntries(<GuidedBrewEntry>[...existing, entry]);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(entry);
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _saveError = 'บันทึกไม่สำเร็จ ลองอีกครั้ง';
      });
    }
  }

  void _discard() {
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final BrewV3Appearance appearance = BrewV3Appearance.of(widget.background);
    final GuidedTaste? taste = _taste;
    return GuidedPageFrame(
      key: const Key('guided-finish-page'),
      background: widget.background,
      title: 'ชงเสร็จแล้ว',
      titleKey: const Key('guided-finish-title'),
      backKey: const Key('guided-finish-back-button'),
      onBack: _discard,
      child: _buildBody(appearance, taste),
    );
  }

  Widget _buildBody(BrewV3Appearance appearance, GuidedTaste? taste) {
    final GuidedPlan plan = widget.plan;
    final DripRecipe recipe = plan.recipe;
    final Color ink = guidedActionInk(appearance);
    return ListView(
      key: const Key('guided-finish-scroll'),
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 28),
      children: <Widget>[
        GuidedCard(
          key: const Key('guided-finish-summary'),
          appearance: appearance,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      recipe.brewerName,
                      key: const Key('guided-finish-recipe-name'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: guidedSans(
                        size: 16,
                        weight: FontWeight.w700,
                        color: appearance.textPrimary,
                      ),
                    ),
                  ),
                  if (recipe.timingEstimated) ...<Widget>[
                    const SizedBox(width: 6),
                    DripEstimatedBadge(
                      key: const Key('guided-finish-estimated-badge'),
                      appearance: appearance,
                    ),
                  ],
                  if (widget.noScale) ...<Widget>[
                    const SizedBox(width: 6),
                    GuidedBadge(
                      key: const Key('guided-finish-approx-badge'),
                      label: kGuidedApproxLabel,
                      appearance: appearance,
                      emphasized: true,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'ผง ${formatDripGrams(plan.doseGrams)} g → น้ำ '
                '${plan.totalWaterGrams} g · ใช้เวลา '
                '${formatDripClock(widget.elapsedSeconds)}',
                key: const Key('guided-finish-summary-text'),
                style: guidedSans(
                  size: 12.5,
                  weight: FontWeight.w600,
                  color: appearance.textPrimary,
                  height: 1.35,
                ),
              ),
              if (widget.noScale) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  'ผง ${formatDripGrams(plan.doseGrams)} g '
                  '${guidedSpoonsText(plan.doseGrams, widget.settings.gramsPerSpoon)} · '
                  'น้ำ ${plan.totalWaterGrams} g '
                  '${guidedMarksText(plan.totalWaterGrams.toDouble(), widget.settings.mlPerMark)} '
                  '($kGuidedApproxLabel)',
                  key: const Key('guided-finish-approx-text'),
                  style: guidedSans(
                    size: 11,
                    weight: FontWeight.w600,
                    color: ink,
                    height: 1.35,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              for (final GuidedStepPlan step in plan.steps)
                Padding(
                  key: Key('guided-summary-step-${step.index}'),
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      SizedBox(
                        width: 36,
                        child: Text(
                          formatDripClock(step.atSec),
                          style: BrewV3Typography.mono(
                            fontSize: 10.5,
                            color: appearance.textSub,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 50,
                        child: Text(
                          '${step.targetGrams} g',
                          style: guidedSans(
                            size: 11.5,
                            weight: FontWeight.w700,
                            color: appearance.textPrimary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          step.action,
                          style: guidedSans(
                            size: 11,
                            color: appearance.textSub,
                            height: 1.3,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        step.index < widget.outcomes.length &&
                                widget.outcomes[step.index] != null
                            ? widget.outcomes[step.index]!.label
                            : 'ไม่ได้ระบุ',
                        key: Key('guided-summary-outcome-${step.index}'),
                        style: guidedSans(
                          size: 11,
                          weight: step.index < widget.outcomes.length &&
                                  widget.outcomes[step.index] != null
                              ? FontWeight.w700
                              : FontWeight.w400,
                          color: step.index < widget.outcomes.length &&
                                  widget.outcomes[step.index] != null
                              ? ink
                              : appearance.textSub,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        GuidedCard(
          key: const Key('guided-taste-card'),
          appearance: appearance,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'รสชาติเป็นยังไง',
                style: guidedSans(
                  size: 17,
                  weight: FontWeight.w700,
                  color: appearance.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'ให้คะแนนรส แล้วรับคำแนะนำปรับครั้งหน้าเพียงอย่างเดียว',
                style: guidedSans(
                  size: 11.5,
                  color: appearance.textSub,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 10),
              for (final GuidedTaste option in GuidedTaste.values) ...<Widget>[
                GuidedChoiceChip(
                  chipKey: Key('guided-taste-${option.code}'),
                  label: option.label,
                  selected: taste == option,
                  onTap: () => setState(() => _taste = option),
                  appearance: appearance,
                  expand: true,
                ),
                if (option != GuidedTaste.values.last) const SizedBox(height: 6),
              ],
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: appearance.buttonFill,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: appearance.buttonBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'คำแนะนำปรับครั้งหน้า (ทีละอย่าง)',
                      style: guidedSans(
                        size: 10.5,
                        weight: FontWeight.w700,
                        color: appearance.textSub,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      taste?.advice ?? kGuidedTasteHint,
                      key: const Key('guided-advice'),
                      style: guidedSans(
                        size: 13,
                        weight: FontWeight.w600,
                        color: taste != null
                            ? ink
                            : appearance.textSub,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        GuidedCard(
          key: const Key('guided-note-card'),
          appearance: appearance,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'โน้ต',
                style: guidedSans(
                  size: 12.5,
                  weight: FontWeight.w700,
                  color: appearance.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                key: const Key('guided-note-field'),
                controller: _noteController,
                maxLines: 3,
                minLines: 2,
                style: guidedSans(
                  size: 13,
                  color: appearance.textPrimary,
                  height: 1.35,
                ),
                decoration: guidedInputDecoration(
                  appearance,
                  hint: 'เมล็ด เบอร์บด หรือโน้ต',
                ),
              ),
            ],
          ),
        ),
        if (_saveError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              _saveError!,
              key: const Key('guided-save-error'),
              textAlign: TextAlign.center,
              style: guidedSans(
                size: 12,
                weight: FontWeight.w600,
                color: appearance.overTarget,
              ),
            ),
          ),
        GuidedButton(
          buttonKey: const Key('guided-save-button'),
          label: _saving ? 'กำลังบันทึก…' : 'บันทึก',
          appearance: appearance,
          primary: true,
          height: 52,
          onTap: _saving ? null : () => unawaited(_save()),
        ),
        const SizedBox(height: 8),
        GuidedButton(
          buttonKey: const Key('guided-finish-discard-button'),
          label: 'กลับโดยไม่บันทึก',
          appearance: appearance,
          onTap: _saving ? null : _discard,
        ),
      ],
    );
  }
}
