import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../guided/guided_brew_engine.dart';
import '../guided/guided_log.dart';
import '../guided/guided_services.dart';
import '../recipes/drip_recipe.dart';
import 'brew_v3_appearance.dart';
import 'brew_v3_recipe_panel.dart';
import 'brew_v3_themes.dart';
import 'brew_v3_tokens.dart';
import 'guided_finish_page.dart';
import 'guided_widgets.dart';

/// Guided brewing screen: big moving **target** (เป้า), step action, countdown
/// bar, per-step result buttons, pause/resume, cancel and sound toggle.
///
/// * The big number is computed from [GuidedPlan] + wall-clock elapsed time.
///   It is explicitly labelled as a target and never shown as a real weight;
///   no weight/flow chart is drawn.
/// * Thai voice + vibration fire at step start, 3 seconds before the next
///   step (or the end), and at the end. Muting stops the voice only.
/// * The session clock is anchored to the wall clock and the page also listens
///   for app resume, so switching apps never makes time drift.
/// * The screen is kept awake while brewing.
class GuidedBrewPage extends StatefulWidget {
  const GuidedBrewPage({
    super.key,
    required this.background,
    required this.plan,
    required this.settings,
    required this.noScale,
    required this.store,
    required this.services,
    required this.clock,
    this.onSoundChanged,
  });

  final BrewBackgroundSelection background;
  final GuidedPlan plan;
  final GuidedSettings settings;
  final bool noScale;
  final GuidedStore store;
  final GuidedServices services;
  final DateTime Function() clock;
  final ValueChanged<bool>? onSoundChanged;

  @override
  State<GuidedBrewPage> createState() => _GuidedBrewPageState();
}

class _GuidedBrewPageState extends State<GuidedBrewPage>
    with WidgetsBindingObserver {
  late final GuidedBrewSession _session;
  Timer? _timer;
  late bool _soundOn;

  /// True once the finish screen has been opened or the brew was cancelled;
  /// late timer callbacks then do nothing.
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _soundOn = widget.settings.soundOn;
    _session = GuidedBrewSession(plan: widget.plan, clock: widget.clock);
    _session.start();
    // Step 1 cue fires immediately at t = 0.
    _announce(_session.advance(widget.clock()));
    unawaited(widget.services.enableWakeLock());
    _timer = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => _tick(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    unawaited(widget.services.disableWakeLock());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from the background: recompute from the wall clock right
    // away so the countdown and target jump to where they should be.
    if (state == AppLifecycleState.resumed && mounted) {
      _tick();
    }
  }

  void _announce(List<GuidedCueEvent> events) {
    for (final GuidedCueEvent event in events) {
      unawaited(
        widget.services.announce(event.text, soundOn: _soundOn),
      );
    }
  }

  void _tick() {
    if (!mounted || _leaving) {
      return;
    }
    final List<GuidedCueEvent> events = _session.advance(widget.clock());
    if (events.isNotEmpty) {
      _announce(events);
    }
    if (_session.isCompleted) {
      _leaving = true;
      _timer?.cancel();
      unawaited(widget.services.disableWakeLock());
      if (mounted) {
        setState(() {});
      }
      unawaited(_openFinish());
      return;
    }
    if (!_session.isPaused) {
      setState(() {});
    }
  }

  Future<void> _openFinish() async {
    final GuidedPlan plan = widget.plan;
    final int elapsedSeconds = _session.elapsedSeconds
        .round()
        .clamp(0, plan.totalSec);
    final GuidedBrewEntry? entry = await Navigator.of(context)
        .push<GuidedBrewEntry>(
          MaterialPageRoute<GuidedBrewEntry>(
            builder: (BuildContext context) => GuidedFinishPage(
              background: widget.background,
              plan: plan,
              outcomes: _session.snapshotOutcomes(),
              elapsedSeconds: elapsedSeconds,
              settings: widget.settings.copyWith(soundOn: _soundOn),
              noScale: widget.noScale,
              store: widget.store,
              clock: widget.clock,
            ),
          ),
        );
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop(entry);
  }

  void _togglePause() {
    if (_leaving) {
      return;
    }
    final DateTime now = widget.clock();
    if (_session.isPaused) {
      _session.resume(now);
      _tick();
      return;
    }
    // If the end is already due, let the tick open the finish screen.
    if (_session.isPastEnd) {
      _tick();
      return;
    }
    _session.pause(now);
    setState(() {});
  }

  void _setOutcome(GuidedPourOutcome outcome) {
    final int index = _session.currentStepIndex;
    setState(() => _session.setOutcome(index, outcome));
  }

  void _toggleSound() {
    final bool next = !_soundOn;
    setState(() => _soundOn = next);
    if (!next) {
      unawaited(widget.services.stopSpeech());
    }
    widget.onSoundChanged?.call(next);
    unawaited(_persistSound(next));
  }

  Future<void> _persistSound(bool soundOn) async {
    try {
      await widget.store.saveSettings(
        widget.settings.copyWith(soundOn: soundOn),
      );
    } catch (_) {
      // Best-effort persistence.
    }
  }

  Future<void> _confirmCancel() async {
    if (_leaving) {
      return;
    }
    final BrewV3Appearance appearance = BrewV3Appearance.of(widget.background);
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: appearance.sheetSurface,
        title: Text(
          'ยกเลิกการชง?',
          style: guidedSans(
            size: 17,
            weight: FontWeight.w700,
            color: appearance.sheetText,
          ),
        ),
        content: Text(
          'เวลาที่เดินอยู่จะไม่ถูกบันทึกในสมุดบันทึก',
          style: guidedSans(size: 13, color: appearance.sheetSubText),
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('guided-cancel-keep'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'ชงต่อ',
              style: guidedSans(
                size: 13.5,
                weight: FontWeight.w600,
                color: appearance.sheetText,
              ),
            ),
          ),
          TextButton(
            key: const Key('guided-cancel-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'ยกเลิกการชง',
              style: guidedSans(
                size: 13.5,
                weight: FontWeight.w700,
                color: appearance.overTarget,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _leaving) {
      return;
    }
    _leaving = true;
    _timer?.cancel();
    _session.cancel(widget.clock());
    unawaited(widget.services.stopSpeech());
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final BrewV3Appearance appearance = BrewV3Appearance.of(widget.background);
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) {
          unawaited(_confirmCancel());
        }
      },
      child: GuidedPageFrame(
        key: const Key('guided-brew-page'),
        background: widget.background,
        title: 'กำลังนำดริป',
        titleKey: const Key('guided-brew-title'),
        backKey: const Key('guided-brew-back-button'),
        onBack: () => unawaited(_confirmCancel()),
        trailing: GuidedChoiceChip(
          chipKey: const Key('guided-sound-toggle'),
          labelKey: const Key('guided-sound-toggle-label'),
          label: _soundOn ? 'เสียงเปิด' : 'เสียงปิด',
          selected: !_soundOn,
          onTap: _toggleSound,
          appearance: appearance,
        ),
        child: _buildBody(appearance),
      ),
    );
  }

  Widget _buildBody(BrewV3Appearance appearance) {
    final GuidedPlan plan = widget.plan;
    final DateTime now = widget.clock();
    final double elapsed = _session.elapsedSecondsAt(now);
    final int index = plan.stepIndexAt(elapsed);
    final GuidedStepPlan step = plan.steps[index];
    final double target = plan.targetAt(elapsed);
    final int bigTarget = target.round().clamp(0, plan.totalWaterGrams).toInt();
    final bool isPouring = step.isPouringAt(elapsed);
    final bool isLast = index == plan.steps.length - 1;
    final double remaining = step.nextAtSec - elapsed;
    final int countdownSeconds = remaining <= 0 ? 0 : remaining.ceil();
    final String countdownText = isLast
        ? 'จบในอีก $countdownSeconds วิ'
        : 'ขั้นต่อไปในอีก $countdownSeconds วิ';
    final double progress = step.stepProgressAt(elapsed);
    final bool paused = _session.isPaused;
    final GuidedPourOutcome? outcome = _session.outcomes[index];
    final Color ink = guidedActionInk(appearance);
    final String phaseWord = isPouring ? 'ริน' : 'หยุด รอ';
    final double elapsedClamped = elapsed.clamp(0.0, plan.totalSec.toDouble());

    final String bigText = widget.noScale
        ? '≈ ${formatGuidedEstimate(target / widget.settings.mlPerMark)}'
        : '$bigTarget';
    final String unitText = widget.noScale
        ? 'ขีด · $kGuidedApproxLabel · เป้าขั้นนี้ ${guidedMarksText(step.targetGrams.toDouble(), widget.settings.mlPerMark)} (${step.targetGrams} g)'
        : 'g · เป้าขั้นนี้ ${step.targetGrams} g';
    final String targetLabel = widget.noScale
        ? 'เป้า · เป้าน้ำหนักสะสม (ประมาณ)'
        : 'เป้า · $kGuidedScaleTargetLabel';
    final String targetCaption = widget.noScale
        ? 'ตัวเลขวิ่งคือเป้าประมาณจากขีดเหยือก ไม่ใช่ค่าน้ำหนักจริง'
        : 'ตัวเลขวิ่งคือเป้าตามเวลา ไม่ใช่ค่าน้ำหนักจริงจากตาชั่ง';

    return ListView(
      key: const Key('guided-brew-scroll'),
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 28),
      children: <Widget>[
        GuidedCard(
          appearance: appearance,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      plan.recipe.brewerName,
                      key: const Key('guided-brew-recipe-name'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: guidedSans(
                        size: 15,
                        weight: FontWeight.w700,
                        color: appearance.textPrimary,
                      ),
                    ),
                  ),
                  if (plan.timingEstimated) ...<Widget>[
                    const SizedBox(width: 6),
                    DripEstimatedBadge(
                      key: const Key('guided-brew-estimated-badge'),
                      appearance: appearance,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'ขั้น ${index + 1}/${plan.steps.length} · $phaseWord · '
                '${formatDripClock(elapsedClamped.floor())}',
                key: const Key('guided-step-label'),
                style: guidedSans(
                  size: 13,
                  weight: FontWeight.w700,
                  color: paused ? appearance.textSub : ink,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                step.tempC != null
                    ? '${step.action} · ${step.tempC} °C'
                    : step.action,
                key: const Key('guided-step-action'),
                style: guidedSans(
                  size: 12.5,
                  color: appearance.textPrimary,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'อุณหภูมิ ${plan.recipe.tempLabel} · บด ${plan.recipe.grind}',
                key: const Key('guided-brew-info'),
                style: guidedSans(
                  size: 11,
                  color: appearance.textSub,
                  height: 1.3,
                ),
              ),
              if (widget.noScale) ...<Widget>[
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    GuidedBadge(
                      key: const Key('guided-brew-approx-badge'),
                      label: kGuidedApproxLabel,
                      appearance: appearance,
                      emphasized: true,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'ผง ${formatDripGrams(plan.doseGrams)} g '
                        '${guidedSpoonsText(plan.doseGrams, widget.settings.gramsPerSpoon)} '
                        '· 1 ขีด = ${formatDripGrams(widget.settings.mlPerMark)} มล.',
                        key: const Key('guided-brew-approx-info'),
                        maxLines: 2,
                        style: guidedSans(
                          size: 10.5,
                          weight: FontWeight.w600,
                          color: ink,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        GuidedCard(
          key: const Key('guided-target-card'),
          appearance: appearance,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: <Widget>[
                  GuidedBadge(
                    key: const Key('guided-target-pill'),
                    label: 'เป้า',
                    appearance: appearance,
                    emphasized: true,
                  ),
                  Text(
                    targetLabel,
                    key: const Key('guided-target-label'),
                    style: guidedSans(
                      size: 12,
                      weight: FontWeight.w700,
                      color: appearance.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                bigText,
                key: const Key('guided-big-target'),
                textAlign: TextAlign.center,
                maxLines: 1,
                style: BrewV3Typography.sans(
                  fontSize: widget.noScale ? 70 : 88,
                  fontWeight: FontWeight.w700,
                  color: paused ? appearance.textSub : appearance.textPrimary,
                  height: 1.08,
                ).copyWith(fontFeatures: const <FontFeature>[
                  FontFeature.tabularFigures(),
                ]),
              ),
              Text(
                unitText,
                key: const Key('guided-target-unit'),
                textAlign: TextAlign.center,
                style: guidedSans(
                  size: 12,
                  weight: FontWeight.w600,
                  color: appearance.textSub,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                targetCaption,
                key: const Key('guided-target-caption'),
                textAlign: TextAlign.center,
                style: guidedSans(
                  size: 10.5,
                  color: appearance.textSub,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  key: const Key('guided-countdown-bar'),
                  value: progress,
                  minHeight: 8,
                  backgroundColor: appearance.arcTrack,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    paused ? appearance.textLabel : appearance.accent,
                  ),
                ),
              ),
              const SizedBox(height: 7),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      countdownText,
                      key: const Key('guided-next-countdown'),
                      style: guidedSans(
                        size: 12,
                        weight: FontWeight.w700,
                        color: appearance.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    '${formatDripClock(elapsedClamped.floor())} / '
                    '${formatDripClock(plan.totalSec)}',
                    key: const Key('guided-elapsed'),
                    style: BrewV3Typography.mono(
                      fontSize: 11,
                      color: appearance.textSub,
                    ),
                  ),
                ],
              ),
              if (paused) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  'หยุดเวลาไว้ · กดชงต่อเพื่อเดินต่อ',
                  key: const Key('guided-paused-note'),
                  textAlign: TextAlign.center,
                  style: guidedSans(
                    size: 11.5,
                    weight: FontWeight.w600,
                    color: ink,
                  ),
                ),
              ],
            ],
          ),
        ),
        GuidedCard(
          key: const Key('guided-feedback-card'),
          appearance: appearance,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                widget.noScale
                    ? 'เทียบกับเป้าประมาณตอนจบขั้น'
                    : 'ตาชั่งของคุณตอนจบการริน',
                style: guidedSans(
                  size: 11.5,
                  weight: FontWeight.w600,
                  color: appearance.textSub,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  for (final GuidedPourOutcome option
                      in GuidedPourOutcome.values) ...<Widget>[
                    if (option != GuidedPourOutcome.values.first)
                      const SizedBox(width: 6),
                    Expanded(
                      child: GuidedChoiceChip(
                        chipKey: Key('guided-feedback-${option.code}'),
                        label: option.label,
                        selected: outcome == option,
                        onTap: () => _setOutcome(option),
                        appearance: appearance,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Text(
                outcome != null
                    ? 'บันทึกแล้ว: ขั้น ${index + 1} ${outcome.label}'
                    : 'เป้าเป็นน้ำหนักสะสม ขั้นต่อไปรินให้ถึงเลขเป้าได้เลย',
                key: const Key('guided-feedback-status'),
                style: guidedSans(
                  size: 11,
                  weight: outcome != null ? FontWeight.w600 : FontWeight.w400,
                  color: outcome != null ? ink : appearance.textSub,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        Row(
          children: <Widget>[
            Expanded(
              child: GuidedButton(
                buttonKey: const Key('guided-pause-button'),
                label: paused ? 'ชงต่อ' : 'พัก',
                appearance: appearance,
                onTap: _togglePause,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: GuidedButton(
                buttonKey: const Key('guided-cancel-button'),
                label: 'ยกเลิก',
                appearance: appearance,
                onTap: () => unawaited(_confirmCancel()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        GuidedCard(
          key: const Key('guided-steps-card'),
          appearance: appearance,
          padding: const EdgeInsets.fromLTRB(14, 11, 14, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'ขั้นตอนทั้งหมด (เป้าสะสม)',
                style: guidedSans(
                  size: 11,
                  weight: FontWeight.w700,
                  color: ink,
                ),
              ),
              const SizedBox(height: 5),
              for (final GuidedStepPlan s in plan.steps)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      SizedBox(
                        width: 38,
                        child: Text(
                          formatDripClock(s.atSec),
                          style: BrewV3Typography.mono(
                            fontSize: 10.5,
                            color: s.index == index
                                ? appearance.textPrimary
                                : appearance.textSub,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 54,
                        child: Text(
                          '${s.targetGrams} g',
                          style: guidedSans(
                            size: 11.5,
                            weight: s.index == index
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: s.index == index
                                ? ink
                                : appearance.textPrimary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          s.action,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: guidedSans(
                            size: 11,
                            weight: s.index == index
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: s.index == index
                                ? appearance.textPrimary
                                : appearance.textSub,
                          ),
                        ),
                      ),
                      if (s.index == index)
                        Text(
                          '●',
                          style: guidedSans(
                            size: 9,
                            color: ink,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
