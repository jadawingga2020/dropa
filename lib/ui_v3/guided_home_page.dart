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
import 'guided_brew_page.dart';
import 'guided_logbook_page.dart';
import 'guided_widgets.dart';

/// Guided drip mode home / pre-brew setup:
/// choose recipe, adjust dose 8–40 g, preview the scaled water target of every
/// step, check the pre-brew checklist, switch between scale mode and the
/// no-scale spoon / pitcher-mark mode ("ค่าประมาณ"), see temperature + grind
/// and open the on-device logbook.
///
/// No Bluetooth, no BLE controller and no real weight/flow graph are involved
/// here; the recipe book is the same `assets/recipes/dropa_recipes.json` used
/// by "โปรไฟล์ดริป". Nothing in this flow writes to any scale.
class GuidedHomePage extends StatefulWidget {
  const GuidedHomePage({
    super.key,
    required this.background,
    required this.store,
    required this.services,
    this.recipeBook,
    this.recipeLoader,
    this.clock,
    this.initialRecipeId,
    this.initialDoseGrams,
  });

  final BrewBackgroundSelection background;
  final GuidedStore store;
  final GuidedServices services;

  /// Pre-loaded recipe book for tests / render harness; otherwise loaded from
  /// the bundled asset with [recipeLoader].
  final DripRecipeBook? recipeBook;
  final DripRecipeBookLoader? recipeLoader;

  /// Injectable wall clock (defaults to `DateTime.now`).
  final DateTime Function()? clock;
  final String? initialRecipeId;
  final double? initialDoseGrams;

  @override
  State<GuidedHomePage> createState() => _GuidedHomePageState();
}

class _GuidedHomePageState extends State<GuidedHomePage> {
  DripRecipeBook? _book;
  bool _loading = true;
  bool _failed = false;

  String? _recipeId;
  final TextEditingController _doseController = TextEditingController(text: '15');
  double _dose = 15.0;
  String? _doseError;

  final List<bool> _checks = <bool>[false, false, false, false];

  bool _noScale = false;
  bool _soundOn = true;
  double _gramsPerSpoon = 5.0;
  double _mlPerMark = 50.0;
  final TextEditingController _spoonController = TextEditingController(
    text: '5',
  );
  final TextEditingController _mlController = TextEditingController(text: '50');
  String? _spoonError;
  String? _mlError;

  List<GuidedBrewEntry> _entries = <GuidedBrewEntry>[];

  DateTime Function() get _clock => widget.clock ?? DateTime.now;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _doseController.dispose();
    _spoonController.dispose();
    _mlController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final DripRecipeBook book =
          widget.recipeBook ??
          await (widget.recipeLoader ?? loadDripRecipeBookFromAsset)();
      final List<GuidedBrewEntry> entries = await widget.store.loadEntries();
      final GuidedSettings settings = await widget.store.loadSettings();
      if (!mounted) {
        return;
      }
      final DripRecipe recipe =
          book.byId(widget.initialRecipeId) ?? book.recipes.first;
      final double? initialDose = widget.initialDoseGrams;
      final double dose = clampGuidedDose(
        initialDose != null && initialDose.isFinite
            ? initialDose
            : recipe.doseG,
      );
      setState(() {
        _book = book;
        _entries = entries;
        _soundOn = settings.soundOn;
        _gramsPerSpoon = settings.gramsPerSpoon;
        _mlPerMark = settings.mlPerMark;
        _spoonController.text = formatDripGrams(settings.gramsPerSpoon);
        _mlController.text = formatDripGrams(settings.mlPerMark);
        _recipeId = recipe.id;
        _dose = dose;
        _doseController.text = formatDripGrams(dose);
        _doseError = null;
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  DripRecipe? get _recipe {
    final DripRecipeBook? book = _book;
    if (book == null) {
      return null;
    }
    return book.byId(_recipeId);
  }

  bool get _noScaleFieldsValid => _spoonError == null && _mlError == null;

  bool get _canStart =>
      _recipe != null &&
      _doseError == null &&
      (!_noScale || _noScaleFieldsValid);

  Future<void> _persistSettings() async {
    await _persist(GuidedSettings(
      soundOn: _soundOn,
      gramsPerSpoon: _gramsPerSpoon,
      mlPerMark: _mlPerMark,
    ));
  }

  Future<void> _persist(GuidedSettings settings) async {
    try {
      await widget.store.saveSettings(settings);
    } catch (_) {
      // Persistence is best-effort; the current session keeps the values.
    }
  }

  Future<void> _reloadEntries() async {
    try {
      final List<GuidedBrewEntry> entries = await widget.store.loadEntries();
      if (mounted) {
        setState(() => _entries = entries);
      }
    } catch (_) {
      // Keep the entries already shown.
    }
  }

  void _selectRecipe(String? id) {
    final DripRecipe? recipe = _book?.byId(id);
    if (recipe == null) {
      return;
    }
    final double dose = clampGuidedDose(recipe.doseG);
    setState(() {
      _recipeId = recipe.id;
      _dose = dose;
      _doseController.text = formatDripGrams(dose);
      _doseError = null;
    });
  }

  void _onDoseChanged(String raw) {
    final double? value = double.tryParse(raw.trim());
    setState(() {
      if (value == null || !value.isFinite) {
        _doseError = 'กรอกตัวเลข 8–40 g';
      } else if (value < kGuidedMinDoseGrams || value > kGuidedMaxDoseGrams) {
        _dose = value;
        _doseError = 'รับได้ 8–40 g';
      } else {
        _dose = value;
        _doseError = null;
      }
    });
  }

  void _stepDose(double delta) {
    final double next = clampGuidedDose(clampGuidedDose(_dose) + delta);
    _doseController.text = formatDripGrams(next);
    _doseController.selection = TextSelection.collapsed(
      offset: _doseController.text.length,
    );
    setState(() {
      _dose = next;
      _doseError = null;
    });
  }

  void _setNoScale(bool value) {
    setState(() => _noScale = value);
  }

  void _onSpoonChanged(String raw) {
    final double? value = double.tryParse(raw.trim());
    setState(() {
      if (value == null || !value.isFinite || value < 1 || value > 50) {
        _spoonError = 'รับได้ 1–50 g ต่อช้อน';
      } else {
        _spoonError = null;
        _gramsPerSpoon = value;
      }
    });
    if (_spoonError == null) {
      unawaited(_persistSettings());
    }
  }

  void _stepSpoon(double delta) {
    final double next = clampGuidedGramsPerSpoon(_gramsPerSpoon + delta);
    _spoonController.text = formatDripGrams(next);
    _spoonController.selection = TextSelection.collapsed(
      offset: _spoonController.text.length,
    );
    setState(() {
      _gramsPerSpoon = next;
      _spoonError = null;
    });
    unawaited(_persistSettings());
  }

  void _onMlChanged(String raw) {
    final double? value = double.tryParse(raw.trim());
    setState(() {
      if (value == null || !value.isFinite || value < 5 || value > 500) {
        _mlError = 'รับได้ 5–500 มล. ต่อขีด';
      } else {
        _mlError = null;
        _mlPerMark = value;
      }
    });
    if (_mlError == null) {
      unawaited(_persistSettings());
    }
  }

  void _stepMl(double delta) {
    final double next = clampGuidedMlPerMark(_mlPerMark + delta);
    _mlController.text = formatDripGrams(next);
    _mlController.selection = TextSelection.collapsed(
      offset: _mlController.text.length,
    );
    setState(() {
      _mlPerMark = next;
      _mlError = null;
    });
    unawaited(_persistSettings());
  }

  void _toggleCheck(int index) {
    setState(() => _checks[index] = !_checks[index]);
  }

  void _handleSoundChanged(bool on) {
    if (!mounted) {
      return;
    }
    setState(() => _soundOn = on);
    unawaited(_persistSettings());
  }

  Future<void> _startBrew() async {
    final DripRecipe? recipe = _recipe;
    if (recipe == null || !_canStart) {
      return;
    }
    final double dose = clampGuidedDose(_dose);
    final GuidedPlan plan = GuidedPlan.scale(recipe, dose);
    final GuidedSettings settings = GuidedSettings(
      soundOn: _soundOn,
      gramsPerSpoon: _gramsPerSpoon,
      mlPerMark: _mlPerMark,
    );
    unawaited(_persist(settings));
    final GuidedBrewEntry? saved = await Navigator.of(context)
        .push<GuidedBrewEntry>(
          MaterialPageRoute<GuidedBrewEntry>(
            builder: (BuildContext context) => GuidedBrewPage(
              background: widget.background,
              plan: plan,
              settings: settings,
              noScale: _noScale,
              store: widget.store,
              services: widget.services,
              clock: _clock,
              onSoundChanged: _handleSoundChanged,
            ),
          ),
        );
    if (!mounted) {
      return;
    }
    if (saved != null) {
      await _reloadEntries();
    }
  }

  Future<void> _openLogbook() async {
    final GuidedBrewAgainRequest? request = await Navigator.of(context)
        .push<GuidedBrewAgainRequest>(
          MaterialPageRoute<GuidedBrewAgainRequest>(
            builder: (BuildContext context) => GuidedLogbookPage(
              background: widget.background,
              store: widget.store,
            ),
          ),
        );
    if (!mounted) {
      return;
    }
    await _reloadEntries();
    if (!mounted || request == null) {
      return;
    }
    final DripRecipe? recipe = _book?.byId(request.recipeId);
    if (recipe == null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('ไม่พบสูตรนี้ในคลังสูตรแล้ว')),
      );
      return;
    }
    setState(() {
      _recipeId = recipe.id;
      _dose = clampGuidedDose(request.doseGrams);
      _doseController.text = formatDripGrams(_dose);
      _doseError = null;
      _noScale = request.noScale;
      _gramsPerSpoon = request.gramsPerSpoon;
      _mlPerMark = request.mlPerMark;
      _spoonController.text = formatDripGrams(_gramsPerSpoon);
      _mlController.text = formatDripGrams(_mlPerMark);
      _spoonError = null;
      _mlError = null;
      _checks
        ..[0] = false
        ..[1] = false
        ..[2] = false
        ..[3] = false;
    });
    unawaited(_persistSettings());
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          'ตั้งค่า ${recipe.brewerName} · ${formatDripGrams(_dose)} g ให้แล้ว พร้อมเริ่มชง',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final BrewV3Appearance appearance = BrewV3Appearance.of(widget.background);
    return GuidedPageFrame(
      key: const Key('guided-home-page'),
      background: widget.background,
      title: 'โหมดนำดริป',
      titleKey: const Key('guided-home-title'),
      backKey: const Key('guided-back-button'),
      child: _buildBody(appearance),
    );
  }

  Widget _buildBody(BrewV3Appearance appearance) {
    if (_loading) {
      return Center(
        key: const Key('guided-loading'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                strokeWidth: 2.6,
                color: appearance.accent,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'กำลังโหลดสูตร…',
              style: guidedSans(size: 12.5, color: appearance.textSub),
            ),
          ],
        ),
      );
    }
    final DripRecipeBook? book = _book;
    final DripRecipe? recipe = _recipe;
    if (_failed || book == null || recipe == null) {
      return Center(
        key: const Key('guided-error'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'โหลดสูตรไม่สำเร็จ',
                style: guidedSans(
                  size: 16,
                  weight: FontWeight.w700,
                  color: appearance.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'ลองอีกครั้งเพื่ออ่านไฟล์สูตรที่มาพร้อมแอป',
                textAlign: TextAlign.center,
                style: guidedSans(size: 12.5, color: appearance.textSub),
              ),
              const SizedBox(height: 14),
              GuidedButton(
                buttonKey: const Key('guided-retry-button'),
                label: 'ลองใหม่',
                appearance: appearance,
                primary: true,
                onTap: () {
                  setState(() {
                    _loading = true;
                    _failed = false;
                  });
                  unawaited(_load());
                },
              ),
            ],
          ),
        ),
      );
    }

    final double dose = clampGuidedDose(_dose);
    final GuidedPlan plan = GuidedPlan.scale(recipe, dose);
    final int checkedCount = _checks.where((bool c) => c).length;
    return ListView(
      key: const Key('guided-home-scroll'),
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 28),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
          child: Text(
            'นำชงทีละขั้นด้วยเวลาและเป้าน้ำหนัก · ใช้ได้ทั้งตาชั่งธรรมดาและไม่มีตาชั่ง '
            '· ไม่ต้องใช้บลูทูธ',
            style: guidedSans(
              size: 11.5,
              color: appearance.textSub,
              height: 1.4,
            ),
          ),
        ),
        _buildSetupCard(appearance, book, recipe, plan),
        _buildModeCard(appearance, plan),
        _buildChecklistCard(appearance, checkedCount),
        const SizedBox(height: 2),
        GuidedButton(
          buttonKey: const Key('guided-start-button'),
          label: 'เริ่มชง · ${recipe.brewerName}',
          appearance: appearance,
          primary: true,
          height: 54,
          onTap: _canStart ? _startBrew : null,
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Text(
            _noScale
                ? 'โหมดไม่มีตาชั่ง: ใช้ช้อนตวงผงและขีดเหยือกตวงน้ำ '
                  'ทุกตัวเลขเป็น$kGuidedApproxLabel'
                : 'ใช้เวลาและเป้าน้ำหนักนำจังหวะ · ตัวเลขวิ่งเป็นเป้า ไม่ใช่ค่าน้ำหนักจริง',
            textAlign: TextAlign.center,
            style: guidedSans(
              size: 11,
              color: appearance.textSub,
              height: 1.35,
            ),
          ),
        ),
        const SizedBox(height: 12),
        _buildLogPreviewCard(appearance, book),
      ],
    );
  }

  Widget _buildSetupCard(
    BrewV3Appearance appearance,
    DripRecipeBook book,
    DripRecipe recipe,
    GuidedPlan plan,
  ) {
    final Color ink = guidedActionInk(appearance);
    return GuidedCard(
      key: const Key('guided-setup-card'),
      appearance: appearance,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'สูตรและปริมาณ',
            style: guidedSans(
              size: 11,
              weight: FontWeight.w700,
              letterSpacing: 0.3,
              color: ink,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: appearance.buttonFill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: appearance.buttonBorder),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                key: const Key('guided-recipe-dropdown'),
                value: _recipeId,
                isExpanded: true,
                dropdownColor: appearance.sheetSurface,
                borderRadius: BorderRadius.circular(12),
                iconEnabledColor: appearance.textPrimary,
                style: guidedSans(
                  size: 14.5,
                  weight: FontWeight.w600,
                  color: appearance.textPrimary,
                ),
                items: <DropdownMenuItem<String>>[
                  for (final DripRecipe r in book.recipes)
                    DropdownMenuItem<String>(
                      value: r.id,
                      child: Text(
                        r.brewerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: guidedSans(
                          size: 14.5,
                          weight: FontWeight.w600,
                          color: appearance.sheetText,
                        ),
                      ),
                    ),
                ],
                onChanged: _selectRecipe,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${recipe.event} · ${recipe.dripper}',
            key: const Key('guided-recipe-event'),
            style: guidedSans(
              size: 11.5,
              color: appearance.textSub,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (recipe.timingEstimated)
                DripEstimatedBadge(
                  key: const Key('guided-estimated-badge'),
                  appearance: appearance,
                ),
              if (_noScale)
                GuidedBadge(
                  key: const Key('guided-approx-badge'),
                  label: kGuidedApproxLabel,
                  appearance: appearance,
                  emphasized: true,
                ),
            ],
          ),
          const SizedBox(height: 10),
          _InfoLine(
            label: 'อุณหภูมิ',
            value: recipe.tempLabel,
            valueKey: const Key('guided-recipe-temp'),
            appearance: appearance,
          ),
          _InfoLine(
            label: 'เบอร์บด',
            value: recipe.grind,
            valueKey: const Key('guided-recipe-grind'),
            appearance: appearance,
          ),
          _InfoLine(
            label: 'อัตราส่วน',
            value: recipe.ratioText,
            valueKey: const Key('guided-recipe-ratio'),
            appearance: appearance,
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Text(
                'ผงกาแฟ (g)',
                style: guidedSans(
                  size: 12.5,
                  weight: FontWeight.w600,
                  color: appearance.textPrimary,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '8–40 g · ปรับแล้วสเกลน้ำทุกขั้นตามสัดส่วน',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: guidedSans(size: 10.5, color: appearance.textSub),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _StepButton(
                buttonKey: const Key('guided-dose-minus'),
                label: '−',
                appearance: appearance,
                onTap: () => _stepDose(-0.5),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  key: const Key('guided-dose-field'),
                  controller: _doseController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textAlign: TextAlign.center,
                  onChanged: _onDoseChanged,
                  style: guidedSans(
                    size: 17,
                    weight: FontWeight.w700,
                    color: appearance.textPrimary,
                  ),
                  decoration: guidedInputDecoration(
                    appearance,
                    suffix: 'g',
                  ).copyWith(errorText: _doseError),
                ),
              ),
              const SizedBox(width: 6),
              _StepButton(
                buttonKey: const Key('guided-dose-plus'),
                label: '+',
                appearance: appearance,
                onTap: () => _stepDose(0.5),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            key: const Key('guided-plan-summary'),
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: appearance.buttonFill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: appearance.buttonBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        _noScale ? 'น้ำรวม (ค่าประมาณ)' : 'น้ำรวมตามสูตร',
                        style: guidedSans(
                          size: 12,
                          weight: FontWeight.w600,
                          color: appearance.textSub,
                        ),
                      ),
                    ),
                    Text(
                      '${plan.totalWaterGrams} g',
                      key: const Key('guided-total-water'),
                      style: guidedSans(
                        size: 18,
                        weight: FontWeight.w700,
                        color: appearance.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'เป้าสะสมทุกขั้นถูกสเกลตาม dose · เวลารวม ${formatDripClock(plan.totalSec)}'
                  '${recipe.timingEstimated ? ' ($kGuidedEstimatedTimingLabel)' : ''}',
                  style: guidedSans(
                    size: 10.5,
                    color: appearance.textSub,
                    height: 1.35,
                  ),
                ),
                if (_noScale) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    'ผง ${formatDripGrams(plan.doseGrams)} g '
                    '${guidedSpoonsText(plan.doseGrams, _gramsPerSpoon)} · '
                    'น้ำ ${plan.totalWaterGrams} g '
                    '${guidedMarksText(plan.totalWaterGrams.toDouble(), _mlPerMark)} '
                    '($kGuidedApproxLabel)',
                    key: const Key('guided-approx-summary'),
                    style: guidedSans(
                      size: 11.5,
                      weight: FontWeight.w600,
                      color: ink,
                      height: 1.35,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                for (final GuidedStepPlan step in plan.steps)
                  Padding(
                    key: Key('guided-plan-step-${step.index}'),
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        SizedBox(
                          width: 38,
                          child: Text(
                            formatDripClock(step.atSec),
                            style: BrewV3Typography.mono(
                              fontSize: 10.5,
                              color: appearance.textSub,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 54,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '${step.targetGrams} g',
                                style: guidedSans(
                                  size: 12,
                                  weight: FontWeight.w700,
                                  color: appearance.textPrimary,
                                ),
                              ),
                              if (_noScale)
                                Text(
                                  guidedMarksText(
                                    step.targetGrams.toDouble(),
                                    _mlPerMark,
                                  ),
                                  style: guidedSans(
                                    size: 9.5,
                                    weight: FontWeight.w600,
                                    color: ink,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Text(
                            step.tempC != null
                                ? '${step.action} · ${step.tempC} °C'
                                : step.action,
                            style: guidedSans(
                              size: 11.5,
                              color: appearance.textSub,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeCard(BrewV3Appearance appearance, GuidedPlan plan) {
    final Color ink = guidedActionInk(appearance);
    return GuidedCard(
      key: const Key('guided-mode-card'),
      appearance: appearance,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'วิธีตวง',
                  style: guidedSans(
                    size: 11,
                    weight: FontWeight.w700,
                    letterSpacing: 0.3,
                    color: ink,
                  ),
                ),
              ),
              if (_noScale)
                GuidedBadge(
                  label: kGuidedApproxLabel,
                  appearance: appearance,
                  emphasized: true,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: GuidedChoiceChip(
                  chipKey: const Key('guided-mode-scale'),
                  label: 'มีตาชั่ง',
                  selected: !_noScale,
                  onTap: () => _setNoScale(false),
                  appearance: appearance,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GuidedChoiceChip(
                  chipKey: const Key('guided-mode-noscale'),
                  label: 'ไม่มีตาชั่ง (ช้อน/ขีด)',
                  selected: _noScale,
                  onTap: () => _setNoScale(true),
                  appearance: appearance,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (!_noScale)
            Text(
              'ใช้เวลานำจังหวะและเป้าน้ำหนัก · ไม่ต้องเชื่อมต่อบลูทูธ '
              '· ตัวเลขวิ่งคือเป้าตามเวลา ไม่ใช่ค่าน้ำหนักจริง',
              key: const Key('guided-scale-caption'),
              style: guidedSans(
                size: 11,
                color: appearance.textSub,
                height: 1.4,
              ),
            )
          else ...<Widget>[
            Text(
              '$kGuidedApproxCaption · ตั้งค่าช้อนและขีดเหยือกของคุณเองได้',
              key: const Key('guided-approx-caption'),
              style: guidedSans(
                size: 11,
                weight: FontWeight.w600,
                color: ink,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'ผงกาแฟ 1 ช้อน = กี่กรัม (ตั้งเองได้ 1–50)',
              style: guidedSans(
                size: 11.5,
                weight: FontWeight.w600,
                color: appearance.textPrimary,
              ),
            ),
            const SizedBox(height: 5),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _StepButton(
                  buttonKey: const Key('guided-grams-per-spoon-minus'),
                  label: '−',
                  appearance: appearance,
                  onTap: () => _stepSpoon(-0.5),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    key: const Key('guided-grams-per-spoon'),
                    controller: _spoonController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textAlign: TextAlign.center,
                    onChanged: _onSpoonChanged,
                    style: guidedSans(
                      size: 15,
                      weight: FontWeight.w700,
                      color: appearance.textPrimary,
                    ),
                    decoration: guidedInputDecoration(
                      appearance,
                      suffix: 'g/ช้อน',
                    ).copyWith(errorText: _spoonError),
                  ),
                ),
                const SizedBox(width: 6),
                _StepButton(
                  buttonKey: const Key('guided-grams-per-spoon-plus'),
                  label: '+',
                  appearance: appearance,
                  onTap: () => _stepSpoon(0.5),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'น้ำ 1 ขีดเหยือก = กี่มล. (ตั้งเองได้ 5–500)',
              style: guidedSans(
                size: 11.5,
                weight: FontWeight.w600,
                color: appearance.textPrimary,
              ),
            ),
            const SizedBox(height: 5),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _StepButton(
                  buttonKey: const Key('guided-ml-per-mark-minus'),
                  label: '−',
                  appearance: appearance,
                  onTap: () => _stepMl(-5),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    key: const Key('guided-ml-per-mark'),
                    controller: _mlController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textAlign: TextAlign.center,
                    onChanged: _onMlChanged,
                    style: guidedSans(
                      size: 15,
                      weight: FontWeight.w700,
                      color: appearance.textPrimary,
                    ),
                    decoration: guidedInputDecoration(
                      appearance,
                      suffix: 'มล./ขีด',
                    ).copyWith(errorText: _mlError),
                  ),
                ),
                const SizedBox(width: 6),
                _StepButton(
                  buttonKey: const Key('guided-ml-per-mark-plus'),
                  label: '+',
                  appearance: appearance,
                  onTap: () => _stepMl(5),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'ตัวอย่าง: ผง ${formatDripGrams(plan.doseGrams)} g '
              '${guidedSpoonsText(plan.doseGrams, _gramsPerSpoon)} · '
              'น้ำรวม ${plan.totalWaterGrams} g '
              '${guidedMarksText(plan.totalWaterGrams.toDouble(), _mlPerMark)} '
              '· $kGuidedApproxLabel',
              key: const Key('guided-approx-example'),
              style: guidedSans(
                size: 11,
                color: appearance.textSub,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildChecklistCard(BrewV3Appearance appearance, int checkedCount) {
    final List<String> items = <String>[
      'ล้างกระดาษกรองและอุ่นอุปกรณ์',
      'น้ำได้อุณหภูมิแล้ว',
      'บดกาแฟและเกลี่ยหน้าเรียบ',
      _noScale ? 'เตรียมช้อนตวงและขีดเหยือก' : 'กด Tare ตาชั่ง (ถ้ามี)',
    ];
    return GuidedCard(
      key: const Key('guided-checklist-card'),
      appearance: appearance,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'เช็กก่อนชง',
                  style: guidedSans(
                    size: 13,
                    weight: FontWeight.w700,
                    color: appearance.textPrimary,
                  ),
                ),
              ),
              Text(
                '$checkedCount/${items.length}',
                key: const Key('guided-checklist-count'),
                style: guidedSans(
                  size: 11.5,
                  weight: FontWeight.w600,
                  color: appearance.textSub,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (int i = 0; i < items.length; i++)
            Semantics(
              checked: _checks[i],
              button: true,
              child: InkWell(
                key: Key('guided-checklist-$i'),
                borderRadius: BorderRadius.circular(10),
                onTap: () => _toggleCheck(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: _checks[i]
                              ? appearance.accent
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: _checks[i]
                                ? appearance.accent
                                : appearance.buttonBorder,
                            width: 1.4,
                          ),
                        ),
                        child: _checks[i]
                            ? const Icon(
                                Icons.check_rounded,
                                size: 16,
                                color: Colors.white,
                              )
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          items[i],
                          style: guidedSans(
                            size: 12.5,
                            color: appearance.textPrimary,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLogPreviewCard(
    BrewV3Appearance appearance,
    DripRecipeBook book,
  ) {
    final List<GuidedBrewEntry> latest = _entries.reversed.take(3).toList();
    return GuidedCard(
      key: const Key('guided-log-card'),
      appearance: appearance,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'สมุดบันทึก',
                  style: guidedSans(
                    size: 13,
                    weight: FontWeight.w700,
                    color: appearance.textPrimary,
                  ),
                ),
              ),
              GuidedChoiceChip(
                chipKey: const Key('guided-open-logbook'),
                label: 'ดูทั้งหมด${_entries.isEmpty ? '' : ' (${_entries.length})'}',
                selected: false,
                onTap: _openLogbook,
                appearance: appearance,
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (latest.isEmpty)
            Text(
              'ยังไม่มีบันทึก',
              key: const Key('guided-log-empty-preview'),
              style: guidedSans(size: 12, color: appearance.textSub),
            )
          else
            for (int i = 0; i < latest.length; i++)
              Padding(
                key: Key('guided-preview-entry-$i'),
                padding: const EdgeInsets.only(bottom: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${latest[i].dateLabel} · ${latest[i].recipeName} '
                      '${formatDripGrams(latest[i].doseGrams)} g · '
                      '${latest[i].tasteLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: guidedSans(
                        size: 12,
                        weight: FontWeight.w600,
                        color: appearance.textPrimary,
                      ),
                    ),
                    if (latest[i].note.isNotEmpty)
                      Text(
                        latest[i].note,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: guidedSans(
                          size: 11,
                          color: appearance.textSub,
                        ),
                      ),
                  ],
                ),
              ),
          const SizedBox(height: 4),
          Text(
            '${book.disclaimerTh} · ตรวจล่าสุด ${book.checked}',
            style: guidedSans(
              size: 10,
              color: appearance.textSub,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.label,
    required this.value,
    required this.valueKey,
    required this.appearance,
  });

  final String label;
  final String value;
  final Key valueKey;
  final BrewV3Appearance appearance;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 66,
            child: Text(
              label,
              style: guidedSans(size: 11.5, color: appearance.textSub),
            ),
          ),
          Expanded(
            child: Text(
              value,
              key: valueKey,
              style: guidedSans(
                size: 12.5,
                weight: FontWeight.w600,
                color: appearance.textPrimary,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.buttonKey,
    required this.label,
    required this.appearance,
    required this.onTap,
  });

  final Key buttonKey;
  final String label;
  final BrewV3Appearance appearance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: appearance.buttonFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: appearance.buttonBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: buttonKey,
        onTap: onTap,
        child: SizedBox(
          width: 46,
          height: 46,
          child: Center(
            child: Text(
              label,
              style: guidedSans(
                size: 20,
                weight: FontWeight.w700,
                color: appearance.buttonText,
                height: 1.0,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
