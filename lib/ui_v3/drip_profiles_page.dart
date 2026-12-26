import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../recipes/custom_profile_store.dart';
import '../recipes/drip_recipe.dart';
import 'brew_v3_appearance.dart';
import 'brew_v3_recipe_panel.dart';
import 'brew_v3_themes.dart';
import 'brew_v3_tokens.dart';
import 'brew_v3_view.dart';
import 'custom_profile_editor_page.dart';

TextStyle _sans({
  double size = 12,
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

Color _actionInk(BrewV3Appearance appearance) =>
    appearance.isLight ? const Color(0xFFB23A0C) : BrewV3Colors.accent;

/// "โปรไฟล์ดริป" page: lists the curated recipes from
/// `assets/recipes/dropa_recipes.json` and lets the user pick one to apply to
/// the Brew screen (dose, target water weight and pour steps).
///
/// Every recipe shows its attribution (brewer, event, source URLs), the
/// "เวลาโดยประมาณ" badge when `timing_estimated` is true and the book's Thai
/// disclaimer. Selecting "ใช้สูตรนี้" pops the page with a
/// [DripRecipeSelection]; the Brew screen applies it. The page never talks to
/// the scale.
class DripProfilesPage extends StatefulWidget {
  const DripProfilesPage({
    super.key,
    this.initialBook,
    this.loader,
    this.customProfileStore,
    this.selectedRecipeId,
    this.doseLocked = false,
    this.background = BrewBackgroundSelection.studioBlack,
    this.onSelected,
    this.onClose,
  });

  /// Pre-loaded book (tests / render harness). When null the page loads
  /// [loader] (defaults to the bundled asset) and shows loading / error states.
  final DripRecipeBook? initialBook;
  final DripRecipeBookLoader? loader;

  /// Injectable store for user-created profiles ("โปรไฟล์ของฉัน").
  final CustomProfileStore? customProfileStore;

  /// True while brewing: dose adjustment is locked so targets stay stable.
  final bool doseLocked;

  /// Id of the recipe currently applied on the Brew screen, marked "ใช้อยู่".
  final String? selectedRecipeId;

  /// Background theme selected on the Brew screen.
  final BrewBackgroundSelection background;

  /// Called when there is no route to pop (standalone hosting/tests).
  final ValueChanged<DripRecipeSelection>? onSelected;

  /// Called by the back button when there is no route to pop.
  final VoidCallback? onClose;

  @override
  State<DripProfilesPage> createState() => _DripProfilesPageState();
}

class _DripProfilesPageState extends State<DripProfilesPage> {
  late final CustomProfileStore _customStore;
  DripRecipeBook? _book;
  List<DripRecipe> _customProfiles = <DripRecipe>[];
  bool _loading = false;
  bool _failed = false;
  DripRecipe? _detail;
  double _detailDoseG = 15.0;

  @override
  void initState() {
    super.initState();
    _customStore =
        widget.customProfileStore ??
        const SharedPreferencesCustomProfileStore();
    unawaited(_loadCustomProfiles());
    final DripRecipeBook? initial = widget.initialBook;
    if (initial != null) {
      _book = initial;
    } else {
      _loading = true;
      unawaited(_fetch());
    }
  }

  Future<void> _loadCustomProfiles() async {
    try {
      final List<DripRecipe> loaded = await _customStore.loadProfiles();
      if (!mounted) {
        return;
      }
      setState(() => _customProfiles = loaded);
    } catch (_) {
      // Best-effort custom profile load.
    }
  }

  Future<void> _saveCustomProfiles(List<DripRecipe> next) async {
    setState(() => _customProfiles = next);
    try {
      await _customStore.saveProfiles(next);
    } catch (_) {
      // Best-effort persistence.
    }
  }

  Future<void> _createProfile() async {
    final DripRecipe? created = await Navigator.of(context).push<DripRecipe>(
      MaterialPageRoute<DripRecipe>(
        builder: (BuildContext context) => CustomProfileEditorPage(
          title: 'สร้างโปรไฟล์ใหม่',
          background: widget.background,
        ),
      ),
    );
    if (!mounted || created == null) {
      return;
    }
    await _saveCustomProfiles(<DripRecipe>[created, ..._customProfiles]);
  }

  Future<void> _editProfile(DripRecipe recipe) async {
    final DripRecipe? updated = await Navigator.of(context).push<DripRecipe>(
      MaterialPageRoute<DripRecipe>(
        builder: (BuildContext context) => CustomProfileEditorPage(
          initialProfile: recipe,
          title: 'แก้ไขโปรไฟล์',
          background: widget.background,
        ),
      ),
    );
    if (!mounted || updated == null) {
      return;
    }
    final List<DripRecipe> next = <DripRecipe>[
      for (final DripRecipe item in _customProfiles)
        item.id == recipe.id ? updated : item,
    ];
    await _saveCustomProfiles(next);
    if (mounted && _detail?.id == recipe.id) {
      setState(() => _detail = updated);
    }
  }

  Future<void> _duplicateProfile(DripRecipe recipe) async {
    final DripRecipe copy = recipe.copyAsCustom(
      newId: newCustomProfileId(DateTime.now()),
      brewerName: '${recipe.brewerName} (สำเนา)',
    );
    final DripRecipe? saved = await Navigator.of(context).push<DripRecipe>(
      MaterialPageRoute<DripRecipe>(
        builder: (BuildContext context) => CustomProfileEditorPage(
          initialProfile: copy,
          title: 'คัดลอกเป็นโปรไฟล์ของฉัน',
          background: widget.background,
        ),
      ),
    );
    if (!mounted || saved == null) {
      return;
    }
    await _saveCustomProfiles(<DripRecipe>[saved, ..._customProfiles]);
    if (mounted) {
      setState(() => _detail = saved);
    }
  }

  Future<void> _confirmDeleteProfile(DripRecipe recipe) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('ลบโปรไฟล์นี้?'),
        content: Text('ต้องการลบ "${recipe.brewerName}" ใช่ไหม'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('ยกเลิก'),
          ),
          TextButton(
            key: const Key('recipe-delete-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('ลบ'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) {
      return;
    }
    final List<DripRecipe> next = _customProfiles
        .where((DripRecipe item) => item.id != recipe.id)
        .toList();
    await _saveCustomProfiles(next);
    if (mounted && _detail?.id == recipe.id) {
      setState(() => _detail = null);
    }
  }

  Future<void> _fetch() async {
    try {
      final DripRecipeBookLoader loader =
          widget.loader ?? loadDripRecipeBookFromAsset;
      final DripRecipeBook book = await loader();
      if (!mounted) {
        return;
      }
      setState(() {
        _book = book;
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

  void _retry() {
    setState(() {
      _loading = true;
      _failed = false;
    });
    unawaited(_fetch());
  }

  void _openDetail(DripRecipe recipe) {
    setState(() {
      _detail = recipe;
      _detailDoseG = recipe.doseG.clamp(8.0, 40.0);
    });
  }

  DripRecipe _scaledRecipe(DripRecipe base, double doseG) {
    if ((doseG - base.doseG).abs() < 0.05) {
      return base;
    }
    final double factor = doseG / base.doseG;
    final double newWater = (base.waterG * factor).roundToDouble();
    final List<DripRecipeStep> scaledSteps = <DripRecipeStep>[];
    for (int i = 0; i < base.steps.length; i++) {
      final DripRecipeStep s = base.steps[i];
      final double target = i == base.steps.length - 1
          ? newWater
          : (s.pourToG * factor).roundToDouble();
      scaledSteps.add(
        DripRecipeStep(
          atSec: s.atSec,
          pourToG: target,
          tempC: s.tempC,
          action: s.action,
        ),
      );
    }
    return DripRecipe(
      id: base.id,
      brewerName: base.brewerName,
      event: base.event,
      dripper: base.dripper,
      doseG: doseG,
      waterG: newWater,
      ratio: doseG > 0 ? newWater / doseG : base.ratio,
      tempC: base.tempC,
      totalSec: base.totalSec,
      grind: base.grind,
      timingEstimated: base.timingEstimated,
      steps: List<DripRecipeStep>.unmodifiable(scaledSteps),
      noteTh: base.noteTh,
      sources: base.sources,
      isCustom: base.isCustom,
    );
  }

  void _stepDetailDose(double delta) {
    if (widget.doseLocked) {
      return;
    }
    setState(() {
      _detailDoseG = (_detailDoseG + delta).clamp(8.0, 40.0);
    });
  }

  void _back() {
    if (_detail != null) {
      setState(() => _detail = null);
      return;
    }
    widget.onClose?.call();
    final NavigatorState? navigator = Navigator.maybeOf(context);
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
    }
  }

  void _apply(DripRecipe recipe) {
    final DripRecipeBook? book = _book;
    if (book == null) {
      return;
    }
    final DripRecipe scaled = _scaledRecipe(recipe, _detailDoseG);
    final DripRecipeSelection selection = book.selectionFor(scaled);
    final NavigatorState? navigator = Navigator.maybeOf(context);
    if (navigator != null && navigator.canPop()) {
      navigator.pop(selection);
    }
    widget.onSelected?.call(selection);
  }

  @override
  Widget build(BuildContext context) {
    final BrewV3Appearance appearance = BrewV3Appearance.of(widget.background);
    final DripRecipeBook? book = _book;
    final DripRecipe? detail = _detail;
    final bool showingDetail = detail != null && book != null;
    return Scaffold(
      backgroundColor: widget.background.baseColor,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned.fill(
            child: BrewV3Background(selection: widget.background),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Column(
                  children: <Widget>[
                    _PageTopBar(
                      appearance: appearance,
                      title: showingDetail ? 'รายละเอียดสูตร' : 'โปรไฟล์ดริป',
                      backKey: showingDetail
                          ? const Key('recipe-detail-back')
                          : const Key('recipe-back-button'),
                      onBack: _back,
                    ),
                    Expanded(
                      child: _buildBody(appearance, book, detail),
                    ),
                    if (showingDetail)
                      _ApplyBar(
                        appearance: appearance,
                        onApply: () => _apply(detail),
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

  Widget _buildBody(
    BrewV3Appearance appearance,
    DripRecipeBook? book,
    DripRecipe? detail,
  ) {
    if (_loading) {
      return Center(
        key: const Key('recipe-loading'),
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
              style: _sans(size: 12.5, color: appearance.textSub),
            ),
          ],
        ),
      );
    }
    if (_failed || book == null) {
      return Center(
        key: const Key('recipe-error'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'โหลดสูตรไม่สำเร็จ',
                style: _sans(
                  size: 16,
                  weight: FontWeight.w700,
                  color: appearance.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'ลองอีกครั้งเพื่ออ่านไฟล์สูตรที่มาพร้อมแอป',
                textAlign: TextAlign.center,
                style: _sans(size: 12.5, color: appearance.textSub),
              ),
              const SizedBox(height: 14),
              _PillAction(
                actionKey: const Key('recipe-retry-button'),
                label: 'ลองใหม่',
                appearance: appearance,
                primary: true,
                onTap: _retry,
              ),
            ],
          ),
        ),
      );
    }
    if (detail != null) {
      return _buildDetail(appearance, book, detail);
    }
    return _buildList(appearance, book);
  }

  Widget _buildList(BrewV3Appearance appearance, DripRecipeBook book) {
    final String? selectedId = widget.selectedRecipeId;
    return ListView(
      key: const Key('recipe-list'),
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 22),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
          child: Text(
            'เลือกสูตรเพื่อตั้ง dose, target และขั้นการรินบนหน้าชงให้อัตโนมัติ '
            '· สูตรสำเร็จรูปแก้ได้โดยคัดลอกก่อน · ไม่มีการส่งคำสั่งไปที่ตาชั่ง',
            style: _sans(size: 11.5, color: appearance.textSub, height: 1.35),
          ),
        ),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'โปรไฟล์ของฉัน (${_customProfiles.length})',
                key: const Key('recipe-my-section-title'),
                style: _sans(
                  size: 13.5,
                  weight: FontWeight.w700,
                  color: appearance.textPrimary,
                ),
              ),
            ),
            TextButton.icon(
              key: const Key('recipe-create-button'),
              onPressed: () => unawaited(_createProfile()),
              icon: const Icon(Icons.add, size: 18),
              label: Text(
                'สร้างโปรไฟล์',
                style: _sans(
                  size: 13,
                  weight: FontWeight.w700,
                  color: _actionInk(appearance),
                ),
              ),
              style: TextButton.styleFrom(
                foregroundColor: _actionInk(appearance),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (_customProfiles.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _CardShell(
              appearance: appearance,
              child: Text(
                'ยังไม่มีโปรไฟล์ของฉัน — กด “สร้างโปรไฟล์” หรือเปิดสูตรสำเร็จรูปแล้วกด “คัดลอกไปแก้ไข”',
                key: const Key('recipe-my-empty'),
                style: _sans(size: 11.5, color: appearance.textLabel, height: 1.35),
              ),
            ),
          )
        else
          for (final DripRecipe custom in _customProfiles)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _RecipeCard(
                recipe: custom,
                appearance: appearance,
                selected: custom.id == selectedId,
                onTap: () => _openDetail(custom),
              ),
            ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
          child: Text(
            'สูตรสำเร็จรูป (${book.recipes.length})',
            style: _sans(
              size: 13.5,
              weight: FontWeight.w700,
              color: appearance.textPrimary,
            ),
          ),
        ),
        for (final DripRecipe recipe in book.recipes)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _RecipeCard(
              recipe: recipe,
              appearance: appearance,
              selected: recipe.id == selectedId,
              onTap: () => _openDetail(recipe),
            ),
          ),
        const SizedBox(height: 2),
        _AttributionCard(book: book, appearance: appearance),
      ],
    );
  }

  Widget _buildDetail(
    BrewV3Appearance appearance,
    DripRecipeBook book,
    DripRecipe recipe,
  ) {
    final bool selected = recipe.id == widget.selectedRecipeId;
    final DripRecipe displayRecipe = _scaledRecipe(recipe, _detailDoseG);
    return ListView(
      key: const Key('recipe-detail'),
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      children: <Widget>[
        _DetailHeaderCard(
          recipe: displayRecipe,
          appearance: appearance,
          selected: selected,
        ),
        const SizedBox(height: 8),
        _CardShell(
          cardKey: const Key('recipe-dose-card'),
          appearance: appearance,
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      'ปรับปริมาณกาแฟ (8–40 g)',
                      style: _sans(
                        size: 12.5,
                        weight: FontWeight.w700,
                        color: appearance.textPrimary,
                      ),
                    ),
                    Text(
                      widget.doseLocked
                          ? 'ล็อกระหว่างชง'
                          : 'น้ำและทุกขั้นปรับตามสัดส่วนอัตโนมัติ',
                      style: _sans(size: 10.5, color: appearance.textLabel),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const Key('recipe-dose-minus'),
                onPressed: widget.doseLocked || _detailDoseG <= 8.0
                    ? null
                    : () => _stepDetailDose(-0.5),
                icon: const Icon(Icons.remove_circle_outline),
                color: appearance.textPrimary,
              ),
              Text(
                '${formatDripGrams(_detailDoseG)} g',
                key: const Key('recipe-dose-value'),
                style: _sans(
                  size: 14,
                  weight: FontWeight.w700,
                  color: appearance.textPrimary,
                ),
              ),
              IconButton(
                key: const Key('recipe-dose-plus'),
                onPressed: widget.doseLocked || _detailDoseG >= 40.0
                    ? null
                    : () => _stepDetailDose(0.5),
                icon: const Icon(Icons.add_circle_outline),
                color: appearance.textPrimary,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (recipe.isCustom) ...<Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _PillAction(
                actionKey: const Key('recipe-edit-button'),
                label: 'แก้ไข',
                appearance: appearance,
                onTap: () => unawaited(_editProfile(recipe)),
              ),
              _PillAction(
                actionKey: const Key('recipe-duplicate-button'),
                label: 'คัดลอก',
                appearance: appearance,
                onTap: () => unawaited(_duplicateProfile(recipe)),
              ),
              _PillAction(
                actionKey: const Key('recipe-delete-button'),
                label: 'ลบ',
                appearance: appearance,
                onTap: () => unawaited(_confirmDeleteProfile(recipe)),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ] else
          const SizedBox(height: 2),
        _StepsCard(
          recipe: displayRecipe,
          appearance: appearance,
          headerTrailing: recipe.isCustom
              ? null
              : _PillAction(
                  actionKey: const Key('recipe-duplicate-button'),
                  label: 'คัดลอกไปแก้ไข',
                  appearance: appearance,
                  onTap: () => unawaited(_duplicateProfile(recipe)),
                ),
        ),
        if (recipe.noteTh.trim().isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          _NoteCard(recipe: recipe, appearance: appearance),
        ],
        const SizedBox(height: 10),
        _SourcesCard(recipe: recipe, appearance: appearance),
        const SizedBox(height: 10),
        _AttributionCard(book: book, appearance: appearance),
      ],
    );
  }
}

class _PageTopBar extends StatelessWidget {
  const _PageTopBar({
    required this.appearance,
    required this.title,
    required this.backKey,
    required this.onBack,
  });

  final BrewV3Appearance appearance;
  final String title;
  final Key backKey;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 6),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 48,
            height: 48,
            child: BackButton(
              key: backKey,
              color: appearance.textPrimary,
              onPressed: onBack,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              title,
              key: const Key('recipe-page-title'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _sans(
                size: 20,
                weight: FontWeight.w700,
                color: appearance.textPrimary,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard({
    required this.recipe,
    required this.appearance,
    required this.selected,
    required this.onTap,
  });

  final DripRecipe recipe;
  final BrewV3Appearance appearance;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: appearance.chartCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? appearance.accent : appearance.chartBorder,
          width: selected ? 1.4 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('recipe-card-${recipe.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      recipe.brewerName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: _sans(
                        size: 15,
                        weight: FontWeight.w700,
                        color: appearance.textPrimary,
                        height: 1.2,
                      ),
                    ),
                  ),
                  if (selected)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: _SelectedChip(
                        chipKey: Key('recipe-selected-chip-${recipe.id}'),
                        appearance: appearance,
                      ),
                    ),
                  if (recipe.timingEstimated)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: DripEstimatedBadge(
                        key: Key('recipe-estimated-badge-${recipe.id}'),
                        appearance: appearance,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                '${recipe.event} · ${recipe.dripper}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _sans(size: 11.5, color: appearance.textSub, height: 1.3),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  _FactChip(
                    chipKey: Key('recipe-macros-${recipe.id}'),
                    label:
                        '${formatDripGrams(recipe.doseG)} g · '
                        '${formatDripGrams(recipe.waterG)} g · '
                        '${recipe.ratioText}',
                    appearance: appearance,
                    strong: true,
                  ),
                  _FactChip(
                    label: recipe.tempLabel,
                    appearance: appearance,
                  ),
                  _FactChip(
                    label: recipe.timingEstimated
                        ? 'เวลา ~${recipe.totalClock}'
                        : 'เวลา ${recipe.totalClock}',
                    appearance: appearance,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'บด ${recipe.grind} · ${recipe.steps.length} ขั้น',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _sans(size: 11, color: appearance.textLabel),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'ดูสูตร ›',
                    style: _sans(
                      size: 11.5,
                      weight: FontWeight.w700,
                      color: _actionInk(appearance),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailHeaderCard extends StatelessWidget {
  const _DetailHeaderCard({
    required this.recipe,
    required this.appearance,
    required this.selected,
  });

  final DripRecipe recipe;
  final BrewV3Appearance appearance;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      appearance: appearance,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  recipe.brewerName,
                  key: const Key('recipe-detail-name'),
                  style: _sans(
                    size: 18,
                    weight: FontWeight.w700,
                    color: appearance.textPrimary,
                    height: 1.2,
                  ),
                ),
              ),
              if (selected)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: _SelectedChip(
                    chipKey: const Key('recipe-detail-selected-chip'),
                    appearance: appearance,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            recipe.event,
            style: _sans(size: 12.5, color: appearance.textSub, height: 1.3),
          ),
          const SizedBox(height: 2),
          Text(
            'ดริปเปอร์: ${recipe.dripper}',
            style: _sans(size: 12, color: appearance.textSub, height: 1.3),
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              _FactChip(
                chipKey: const Key('recipe-detail-macros'),
                label:
                    '${formatDripGrams(recipe.doseG)} g · '
                    '${formatDripGrams(recipe.waterG)} g · '
                    '${recipe.ratioText}',
                appearance: appearance,
                strong: true,
              ),
              _FactChip(label: recipe.tempLabel, appearance: appearance),
              _FactChip(
                label: recipe.timingEstimated
                    ? 'เวลา ~${recipe.totalClock}'
                    : 'เวลา ${recipe.totalClock}',
                appearance: appearance,
              ),
              _FactChip(
                label: 'บด ${recipe.grind}',
                appearance: appearance,
              ),
            ],
          ),
          if (recipe.timingEstimated) ...<Widget>[
            const SizedBox(height: 9),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                DripEstimatedBadge(
                  key: const Key('recipe-detail-estimated-badge'),
                  appearance: appearance,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'เวลารวมและจังหวะของแต่ละขั้นเป็นค่าประมาณจากสูตรต้นฉบับ',
                    style: _sans(
                      size: 11,
                      color: appearance.textLabel,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StepsCard extends StatelessWidget {
  const _StepsCard({
    required this.recipe,
    required this.appearance,
    this.headerTrailing,
  });

  final DripRecipe recipe;
  final BrewV3Appearance appearance;
  final Widget? headerTrailing;

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      appearance: appearance,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      'ขั้นการริน (${recipe.steps.length} ขั้น)',
                      style: _sans(
                        size: 13,
                        weight: FontWeight.w700,
                        color: appearance.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'เป้าสะสมคือน้ำหนักน้ำรวมที่ต้องได้ในขั้นนั้น',
                      style: _sans(size: 10.5, color: appearance.textLabel),
                    ),
                  ],
                ),
              ),
              if (headerTrailing != null) ...<Widget>[
                const SizedBox(width: 8),
                headerTrailing!,
              ],
            ],
          ),
          const SizedBox(height: 6),
          for (int i = 0; i < recipe.steps.length; i++) ...<Widget>[
            if (i > 0)
              Divider(height: 1, thickness: 1, color: appearance.chartBorder),
            _StepRow(
              index: i,
              step: recipe.steps[i],
              appearance: appearance,
            ),
          ],
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.index,
    required this.step,
    required this.appearance,
  });

  final int index;
  final DripRecipeStep step;
  final BrewV3Appearance appearance;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: Key('recipe-step-$index'),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 46,
            child: Text(
              formatDripClock(step.atSec),
              maxLines: 1,
              style: BrewV3Typography.mono(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: appearance.textPrimary,
              ),
            ),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      'ขั้น ${index + 1}',
                      style: _sans(
                        size: 10.5,
                        weight: FontWeight.w700,
                        color: appearance.textLabel,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'เป้าสะสม ${formatDripGrams(step.pourToG)} g',
                        key: Key('recipe-step-target-$index'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _sans(
                          size: 12.5,
                          weight: FontWeight.w700,
                          color: appearance.textPrimary,
                        ),
                      ),
                    ),
                    if (step.tempC != null) ...<Widget>[
                      const SizedBox(width: 8),
                      Text(
                        '${step.tempC} °C',
                        key: Key('recipe-step-temp-$index'),
                        maxLines: 1,
                        style: _sans(
                          size: 11.5,
                          weight: FontWeight.w600,
                          color: appearance.textSub,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  step.action,
                  key: Key('recipe-step-action-$index'),
                  style: _sans(
                    size: 12,
                    color: appearance.textSub,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.recipe, required this.appearance});

  final DripRecipe recipe;
  final BrewV3Appearance appearance;

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      cardKey: const Key('recipe-note'),
      appearance: appearance,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'หมายเหตุ',
            style: _sans(
              size: 12.5,
              weight: FontWeight.w700,
              color: appearance.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            recipe.noteTh,
            key: const Key('recipe-note-text'),
            style: _sans(
              size: 12,
              color: appearance.textSub,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _SourcesCard extends StatelessWidget {
  const _SourcesCard({required this.recipe, required this.appearance});

  final DripRecipe recipe;
  final BrewV3Appearance appearance;

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      cardKey: const Key('recipe-sources'),
      appearance: appearance,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'ที่มาและเครดิต',
            style: _sans(
              size: 12.5,
              weight: FontWeight.w700,
              color: appearance.textPrimary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '${recipe.brewerName} — ${recipe.event}',
            style: _sans(size: 11.5, color: appearance.textSub, height: 1.3),
          ),
          const SizedBox(height: 6),
          for (int i = 0; i < recipe.sources.length; i++)
            Padding(
              key: Key('recipe-source-$i'),
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: appearance.textLabel,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          dripSourceHost(recipe.sources[i]),
                          key: Key('recipe-source-host-$i'),
                          style: _sans(
                            size: 11.5,
                            weight: FontWeight.w700,
                            color: appearance.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          recipe.sources[i],
                          key: Key('recipe-source-url-$i'),
                          style: _sans(
                            size: 10.5,
                            color: appearance.textLabel,
                            height: 1.3,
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
}

class _AttributionCard extends StatelessWidget {
  const _AttributionCard({required this.book, required this.appearance});

  final DripRecipeBook book;
  final BrewV3Appearance appearance;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('recipe-attribution'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: appearance.sheetButtonFill.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: appearance.chartBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            book.disclaimerTh,
            key: const Key('recipe-disclaimer'),
            style: _sans(
              size: 11.5,
              weight: FontWeight.w600,
              color: appearance.textPrimary,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'ตรวจสอบข้อมูล: ${book.checked} · แอปไม่ส่งคำสั่งเขียนไปยังตาชั่ง',
            key: const Key('recipe-checked'),
            style: _sans(
              size: 10.5,
              color: appearance.textLabel,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _ApplyBar extends StatelessWidget {
  const _ApplyBar({required this.appearance, required this.onApply});

  final BrewV3Appearance appearance;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: appearance.sheetSurface.withValues(alpha: 0.94),
        border: Border(top: BorderSide(color: appearance.sheetBorder)),
      ),
      child: Material(
        color: appearance.accent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('recipe-apply-button'),
          onTap: onApply,
          child: SizedBox(
            height: 50,
            width: double.infinity,
            child: Center(
              child: Text(
                'ใช้สูตรนี้',
                maxLines: 1,
                style: _sans(
                  size: 15,
                  weight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardShell extends StatelessWidget {
  const _CardShell({this.cardKey, required this.appearance, required this.child});

  final Key? cardKey;
  final BrewV3Appearance appearance;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: cardKey,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: appearance.chartCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: appearance.chartBorder),
      ),
      child: child,
    );
  }
}

class _FactChip extends StatelessWidget {
  const _FactChip({
    this.chipKey,
    required this.label,
    required this.appearance,
    this.strong = false,
  });

  final Key? chipKey;
  final String label;
  final BrewV3Appearance appearance;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: chipKey,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: appearance.sheetButtonFill,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: appearance.chartBorder),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: _sans(
          size: 11,
          weight: strong ? FontWeight.w700 : FontWeight.w500,
          color: strong ? appearance.textPrimary : appearance.textSub,
        ),
      ),
    );
  }
}

class _SelectedChip extends StatelessWidget {
  const _SelectedChip({required this.chipKey, required this.appearance});

  final Key chipKey;
  final BrewV3Appearance appearance;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: chipKey,
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: appearance.targetGreen.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: appearance.targetGreen.withValues(alpha: 0.5),
        ),
      ),
      child: Text(
        'ใช้อยู่',
        maxLines: 1,
        style: _sans(
          size: 9.5,
          weight: FontWeight.w700,
          color: appearance.targetGreen,
        ),
      ),
    );
  }
}

class _PillAction extends StatelessWidget {
  const _PillAction({
    required this.actionKey,
    required this.label,
    required this.appearance,
    required this.onTap,
    this.primary = false,
  });

  final Key actionKey;
  final String label;
  final BrewV3Appearance appearance;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: primary ? appearance.accent : appearance.sheetButtonFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(
          color: primary ? Colors.transparent : appearance.sheetButtonBorder,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: actionKey,
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: _sans(
                  size: 13,
                  weight: FontWeight.w700,
                  color: primary ? Colors.white : appearance.sheetText,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
