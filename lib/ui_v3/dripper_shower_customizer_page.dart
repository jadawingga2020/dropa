import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../gear/dripper_shower_models.dart';
import '../gear/dripper_shower_store.dart';
import 'brew_studio_painter.dart';
import 'brew_v3_appearance.dart';
import 'brew_v3_state.dart';
import 'brew_v3_themes.dart';
import 'brew_v3_tokens.dart';
import 'brew_v3_view.dart';
import 'dripper_shower_painters.dart';

TextStyle _gSans({
  double size = 13,
  FontWeight weight = FontWeight.w400,
  required Color color,
  double? height,
}) => BrewV3Typography.sans(
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
);

/// Clean, focused "ดริปเปอร์และเหยือกดริปกาแฟ" selector page with **independent**
/// dripper & server mixing (`5 × 5 = 25` combinations) and live brewing preview
/// animation for every dripper and carafe.
class DripperShowerCustomizerPage extends StatefulWidget {
  const DripperShowerCustomizerPage({
    super.key,
    required this.initialConfig,
    this.store,
    this.background = BrewBackgroundSelection.studioBlack,
  });

  final BrewGearConfig initialConfig;
  final BrewGearStore? store;
  final BrewBackgroundSelection background;

  @override
  State<DripperShowerCustomizerPage> createState() =>
      _DripperShowerCustomizerPageState();
}

class _DripperShowerCustomizerPageState
    extends State<DripperShowerCustomizerPage>
    with SingleTickerProviderStateMixin {
  late final BrewGearStore _store;
  late final AnimationController _previewAnim;
  late BrewGearConfig _draft;
  List<SavedGearPreset> _presets = const <SavedGearPreset>[];
  int _activeTab = 0; // 0 = ดริปเปอร์, 1 = เหยือกดริปกาแฟ
  GearPreviewAngle _angle = GearPreviewAngle.side;
  bool _reduceMotionApplied = false;

  @override
  void initState() {
    super.initState();
    _store = widget.store ?? const SharedPreferencesBrewGearStore();
    _draft = widget.initialConfig.copyWith(showerEnabled: false);
    _previewAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
      value: 0.28,
    );
    unawaited(_loadPresets());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce != _reduceMotionApplied || !_previewAnim.isAnimating && !reduce) {
      _reduceMotionApplied = reduce;
      if (reduce) {
        _previewAnim.stop();
      } else {
        _previewAnim.repeat();
      }
    }
  }

  @override
  void dispose() {
    _previewAnim.dispose();
    super.dispose();
  }

  Future<void> _loadPresets() async {
    final List<SavedGearPreset> loaded = await _store.loadPresets();
    if (!mounted) return;
    setState(() => _presets = loaded);
  }

  void _update(BrewGearConfig next) {
    setState(() => _draft = next.copyWith(showerEnabled: false));
  }

  void _selectDripper(DripperOption next) {
    final BrewGearConfig updated = _draft.withDripper(next);
    setState(() {
      _draft = updated;
      if (next.topAsset == null) {
        _angle = GearPreviewAngle.side;
      }
    });
  }

  void _selectServer(ServerOption next) {
    _update(_draft.withServer(next));
  }

  void _resetAll() {
    setState(() {
      _draft = BrewGearConfig.defaults;
      _angle = GearPreviewAngle.side;
    });
  }

  Future<void> _savePreset() async {
    final BrewV3Appearance a = BrewV3Appearance.of(widget.background);
    final TextEditingController nameCtrl = TextEditingController(
      text: _draft.presetName ?? _draft.shortSummary,
    );
    final String? entered = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          backgroundColor: a.sheetSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: a.sheetBorder),
          ),
          title: Text(
            'บันทึกชุดของฉัน',
            style: _gSans(size: 16, weight: FontWeight.w700, color: a.sheetText),
          ),
          content: TextField(
            key: const Key('gear-preset-name-input'),
            controller: nameCtrl,
            maxLength: 48,
            autofocus: true,
            style: _gSans(size: 14, color: a.sheetText),
            decoration: InputDecoration(
              hintText: 'ตั้งชื่อชุด เช่น กาไก่ดำ + เหยือกใส',
              hintStyle: _gSans(size: 13, color: a.sheetSubText),
              filled: true,
              fillColor: a.sheetButtonFill,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: a.sheetBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: a.accent),
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'ยกเลิก',
                style: _gSans(size: 13.5, color: a.sheetSubText),
              ),
            ),
            FilledButton(
              key: const Key('gear-preset-confirm-save'),
              style: FilledButton.styleFrom(
                backgroundColor: BrewV3Colors.accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () {
                final String trimmed = nameCtrl.text.trim();
                Navigator.of(ctx).pop(
                  trimmed.isEmpty ? _draft.shortSummary : trimmed,
                );
              },
              child: Text(
                'บันทึก',
                style: _gSans(
                  size: 13.5,
                  weight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        );
      },
    );
    nameCtrl.dispose();
    if (entered == null || !mounted) return;

    final SavedGearPreset preset = SavedGearPreset(
      id: 'gear_${DateTime.now().microsecondsSinceEpoch}',
      name: entered,
      config: _draft.copyWith(presetName: entered, showerEnabled: false),
      createdAt: DateTime.now().toUtc().toIso8601String(),
    );
    final List<SavedGearPreset> next = <SavedGearPreset>[preset, ..._presets];
    await _store.savePresets(next);
    if (!mounted) return;
    setState(() {
      _presets = next.take(kMaxSavedGearPresets).toList();
      _draft = _draft.copyWith(presetName: entered, showerEnabled: false);
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          margin: const EdgeInsets.fromLTRB(14, 0, 14, 68),
          content: Text('บันทึกชุด "$entered" ไว้ในเครื่องแล้ว'),
        ),
      );
  }

  Future<void> _deletePreset(SavedGearPreset preset) async {
    final List<SavedGearPreset> next = _presets
        .where((SavedGearPreset p) => p.id != preset.id)
        .toList();
    await _store.savePresets(next);
    if (!mounted) return;
    setState(() => _presets = next);
  }

  Future<void> _applyAndClose() async {
    final BrewGearConfig clean = _draft.copyWith(showerEnabled: false);
    await _store.saveActive(clean);
    if (!mounted) return;
    Navigator.of(context).pop(clean);
  }

  @override
  Widget build(BuildContext context) {
    final BrewV3Appearance a = BrewV3Appearance.of(widget.background);

    return Scaffold(
      key: const Key('gear-customizer-page'),
      backgroundColor: widget.background.baseColor,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned.fill(child: BrewV3Background(selection: widget.background)),
          SafeArea(
            child: Column(
              children: <Widget>[
                _buildHeader(a),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 2, 14, 0),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _buildPreviewCard(a),
                          const SizedBox(height: 8),
                          _buildTabs(a),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: SingleChildScrollView(
                    key: const Key('gear-scroll-view'),
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            if (_activeTab == 0)
                              _buildDripperTab(a)
                            else
                              _buildCarafeTab(a),
                            if (_presets.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 8),
                              _buildSavedPresetsSection(a),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                _buildBottomActionBar(a),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BrewV3Appearance a) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 14, 4),
      child: Row(
        children: <Widget>[
          IconButton(
            key: const Key('gear-back-button'),
            tooltip: 'ย้อนกลับ',
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(Icons.arrow_back_rounded, color: a.textPrimary),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'ดริปเปอร์และเหยือกดริปกาแฟ',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _gSans(
                    size: 16.5,
                    weight: FontWeight.w700,
                    color: a.textPrimary,
                  ),
                ),
                Text(
                  'ชุดจริง 5 แบบ · จับคู่ตรงรุ่นสวยสมจริงไร้ภาพซ้อน',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _gSans(size: 11, color: a.textSub),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewCard(BrewV3Appearance a) {
    final DripperOption dripper = _draft.activeDripper;
    final ServerOption server = _draft.activeServer;
    final bool isCarafeTab = _activeTab == 1;
    final bool showTopView =
        !isCarafeTab &&
        _angle == GearPreviewAngle.top &&
        dripper.topAsset != null;
    final bool showAngleToggle = !isCarafeTab && dripper.topAsset != null;

    Widget heroStage;
    if (showTopView) {
      heroStage = Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const ColoredBox(color: Color(0xFF060608)),
          Padding(
            padding: const EdgeInsets.fromLTRB(26, 22, 26, 16),
            child: Image.asset(
              dripper.topAsset!,
              key: dripper == DripperOption.clearSwitch
                  ? const Key('gear-clear-dripper-hero-image')
                  : const Key('gear-dripper-top-hero-image'),
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ],
      );
    } else if (isCarafeTab) {
      heroStage = _AnimatedPreviewStage(
        config: _draft,
        showCarafeOnly: true,
        phase: _previewAnim,
        appearance: a,
      );
    } else {
      heroStage = _AnimatedPreviewStage(
        config: _draft,
        showCarafeOnly: false,
        phase: _previewAnim,
        appearance: a,
      );
    }

    return Container(
      key: const Key('gear-live-preview-card'),
      decoration: BoxDecoration(
        color: a.chartCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: a.chartBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          SizedBox(
            height: 224,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                heroStage,
                Positioned(
                  left: 10,
                  top: 10,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (dripper.isLampang || server.isLampang) ...<Widget>[
                        const _SpecialBadge(label: 'รุ่นพิเศษ'),
                        const SizedBox(width: 6),
                      ],
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.56),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: Color(0xFF3DDC97),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'อนิเมะชั่นสด',
                              style: _gSans(
                                size: 9.8,
                                weight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (showAngleToggle)
                  Positioned(
                    right: 10,
                    top: 10,
                    child: Container(
                      decoration: BoxDecoration(
                        color: a.pillFill,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: a.pillBorder),
                      ),
                      padding: const EdgeInsets.all(2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          _AngleChip(
                            chipKey: const Key('gear-angle-side'),
                            label: 'ด้านข้าง',
                            selected: _angle == GearPreviewAngle.side,
                            appearance: a,
                            onTap: () =>
                                setState(() => _angle = GearPreviewAngle.side),
                          ),
                          _AngleChip(
                            chipKey: const Key('gear-angle-top'),
                            label: 'ด้านบน',
                            selected: _angle == GearPreviewAngle.top,
                            appearance: a,
                            onTap: () =>
                                setState(() => _angle = GearPreviewAngle.top),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 9),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: a.chartBorder)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  isCarafeTab ? server.label : dripper.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _gSans(
                    size: 13.5,
                    weight: FontWeight.w700,
                    color: a.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    _PairChip(
                      icon: Icons.filter_alt_outlined,
                      label: dripper.shortLabel,
                      active: _activeTab == 0,
                      appearance: a,
                      onTap: () => setState(() => _activeTab = 0),
                    ),
                    Text(
                      '+',
                      style: _gSans(
                        size: 13,
                        weight: FontWeight.w700,
                        color: BrewV3Colors.accent,
                      ),
                    ),
                    _PairChip(
                      icon: Icons.coffee_rounded,
                      label: server.shortLabel,
                      active: _activeTab == 1,
                      appearance: a,
                      onTap: () => setState(() {
                        _activeTab = 1;
                        _angle = GearPreviewAngle.side;
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  _draft.detailSummary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _gSans(size: 10.6, color: a.textSub, height: 1.25),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabs(BrewV3Appearance a) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: a.chartCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: a.chartBorder),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _SegmentTab(
              tabKey: const Key('gear-tab-dripper'),
              label: 'ดริปเปอร์',
              icon: Icons.filter_alt_outlined,
              selected: _activeTab == 0,
              appearance: a,
              onTap: () => setState(() => _activeTab = 0),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _SegmentTab(
              tabKey: const Key('gear-tab-carafe'),
              label: 'เหยือกดริปกาแฟ',
              icon: Icons.coffee_rounded,
              selected: _activeTab == 1,
              appearance: a,
              onTap: () => setState(() {
                _activeTab = 1;
                _angle = GearPreviewAngle.side;
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDripperTab(BrewV3Appearance a) {
    final DripperOption activeDripper = _draft.activeDripper;
    final bool isLampang = activeDripper.isLampang;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          key: const Key('gear-lampang-card'),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: a.chartCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isLampang
                  ? BrewV3Colors.accent
                  : BrewV3Colors.accent.withValues(alpha: 0.42),
              width: isLampang ? 1.8 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const _SpecialBadge(label: 'รุ่นพิเศษ'),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'กาไก่ลำปาง (เซรามิกพู่กันไทย)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _gSans(
                        size: 14.5,
                        weight: FontWeight.w700,
                        color: a.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'แตะเลือกสีชุดที่ชอบ ระบบจะจับคู่ดริปเปอร์และเหยือกกาไก่ลายเดียวกันให้อัตโนมัติ',
                style: _gSans(size: 11.2, color: a.textSub, height: 1.3),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  for (int i = 0; i < LampangRoosterColorway.values.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _LampangColorwayTile(
                        tileKey: Key(
                          'gear-lampang-${LampangRoosterColorway.values[i].id}',
                        ),
                        colorway: LampangRoosterColorway.values[i],
                        selected:
                            activeDripper ==
                            DripperOption.fromLampangColorway(
                              LampangRoosterColorway.values[i],
                            ),
                        angle: _angle,
                        isCarafeOnly: false,
                        appearance: a,
                        onTap: () => _selectDripper(
                          DripperOption.fromLampangColorway(
                            LampangRoosterColorway.values[i],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _GearOptionCard(
          cardKey: const Key('gear-dripper-clear-glass'),
          assetPath: _angle == GearPreviewAngle.top
              ? kClearSwitchDripperTopAsset
              : kClearSwitchDripperFilledSideAsset,
          title: 'แบบใส · แก้วใสสวิตช์',
          subtitle:
              'ใช้คู่กับเหยือกแก้วใสเท่านั้น · ฐานซิลิโคนดำและก้านสวิตช์ใส',
          selected: activeDripper == DripperOption.clearSwitch,
          appearance: a,
          onTap: () => _selectDripper(DripperOption.clearSwitch),
        ),
        const SizedBox(height: 8),
        _GearOptionCard(
          cardKey: const Key('gear-select-standard'),
          assetPath: kStandardV60StandThumbAsset,
          title: 'ชุดแก้วมาตรฐาน · V60 (พร้อมขาตั้ง)',
          subtitle: 'ดริปเปอร์แก้วใสบนขาตั้งเหล็กสีดำดั้งเดิมของ DROPA',
          selected: activeDripper == DripperOption.standardV60,
          appearance: a,
          onTap: () => _selectDripper(DripperOption.standardV60),
        ),
      ],
    );
  }

  Widget _buildCarafeTab(BrewV3Appearance a) {
    final ServerOption activeServer = _draft.activeServer;
    final bool isLampang = activeServer.isLampang;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          key: const Key('gear-carafe-card'),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: a.chartCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isLampang
                  ? BrewV3Colors.accent
                  : BrewV3Colors.accent.withValues(alpha: 0.42),
              width: isLampang ? 1.8 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const _SpecialBadge(label: 'รุ่นพิเศษ'),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'เหยือกดริปกาแฟ กาไก่ลำปาง (3 แบบ)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _gSans(
                        size: 14.5,
                        weight: FontWeight.w700,
                        color: a.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'แตะเลือกเหยือกที่ชอบ ระบบจะสลับเป็นชุดดริปเปอร์ที่เข้าคู่กันให้อัตโนมัติ',
                style: _gSans(size: 11.2, color: a.textSub, height: 1.3),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  for (int i = 0; i < LampangRoosterColorway.values.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _LampangColorwayTile(
                        tileKey: Key(
                          'gear-carafe-${LampangRoosterColorway.values[i].id}',
                        ),
                        colorway: LampangRoosterColorway.values[i],
                        selected:
                            activeServer ==
                            ServerOption.fromLampangColorway(
                              LampangRoosterColorway.values[i],
                            ),
                        angle: GearPreviewAngle.side,
                        isCarafeOnly: true,
                        appearance: a,
                        onTap: () => _selectServer(
                          ServerOption.fromLampangColorway(
                            LampangRoosterColorway.values[i],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _GearOptionCard(
          cardKey: const Key('gear-carafe-clear-glass'),
          assetPath: kClearGlassServerAsset,
          title: 'แบบใส · เหยือกแก้วใส',
          subtitle: 'คู่ดริปเปอร์แก้วใสสวิตช์เท่านั้น · ขีด 300/400/500 ml',
          selected: activeServer == ServerOption.clearGlass,
          appearance: a,
          onTap: () => _selectServer(ServerOption.clearGlass),
        ),
        const SizedBox(height: 8),
        _GearOptionCard(
          cardKey: const Key('gear-select-standard'),
          assetPath: kStandardGlassServerThumbAsset,
          title: 'แบบใส · เหยือกแก้ว V60 มาตรฐาน',
          subtitle: 'คู่ชุดแก้วมาตรฐานพร้อมขาตั้งเหล็กสีดำดั้งเดิม',
          selected: activeServer == ServerOption.standardGlass,
          appearance: a,
          onTap: () => _selectServer(ServerOption.standardGlass),
        ),
      ],
    );
  }

  Widget _buildSavedPresetsSection(BrewV3Appearance a) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: a.chartCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: a.chartBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'ชุดของฉัน (${_presets.length})',
            style: _gSans(
              size: 13.5,
              weight: FontWeight.w700,
              color: a.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _presets.map((SavedGearPreset p) {
              return InputChip(
                backgroundColor: a.sheetButtonFill,
                side: BorderSide(color: a.sheetBorder),
                label: Text(
                  p.name,
                  style: _gSans(
                    size: 12,
                    weight: FontWeight.w600,
                    color: a.textPrimary,
                  ),
                ),
                onPressed: () =>
                    _update(p.config.copyWith(presetName: p.name)),
                onDeleted: () => unawaited(_deletePreset(p)),
                deleteIconColor: a.textSub,
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomActionBar(BrewV3Appearance a) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: a.sheetSurface.withValues(alpha: 0.96),
        border: Border(top: BorderSide(color: a.sheetBorder)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Row(
            children: <Widget>[
              OutlinedButton(
                key: const Key('gear-reset-button'),
                onPressed: _resetAll,
                style: OutlinedButton.styleFrom(
                  foregroundColor: a.textPrimary,
                  side: BorderSide(color: a.buttonBorder),
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  'รีเซ็ต',
                  style: _gSans(
                    size: 12.5,
                    weight: FontWeight.w600,
                    color: a.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                key: const Key('gear-save-preset-button'),
                onPressed: _savePreset,
                style: OutlinedButton.styleFrom(
                  foregroundColor: a.textPrimary,
                  side: BorderSide(color: a.buttonBorder),
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  'บันทึกชุดของฉัน',
                  style: _gSans(
                    size: 12.5,
                    weight: FontWeight.w600,
                    color: a.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  key: const Key('gear-apply-button'),
                  onPressed: _applyAndClose,
                  style: FilledButton.styleFrom(
                    backgroundColor: BrewV3Colors.accent,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'ใช้กับการชง',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _gSans(
                      size: 13.5,
                      weight: FontWeight.w700,
                      color: Colors.white,
                    ),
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

/// Live animated hero preview showing the exact selected dripper + server
/// composition (or zoomed carafe on Tab 2) with rising backlit amber coffee,
/// ripples, falling amber stream, curling steam wisps, and volume gauge.
class _AnimatedPreviewStage extends StatelessWidget {
  const _AnimatedPreviewStage({
    required this.config,
    required this.showCarafeOnly,
    required this.phase,
    required this.appearance,
  });

  final BrewGearConfig config;
  final bool showCarafeOnly;
  final Animation<double> phase;
  final BrewV3Appearance appearance;

  @override
  Widget build(BuildContext context) {
    final DripperOption dripper = config.activeDripper;
    final ServerOption server = config.activeServer;

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, 0.16),
          radius: 0.85,
          colors: <Color>[
            Color(0xFF331A0A),
            Color(0xFF0E0B09),
            Color(0xFF050506),
          ],
          stops: <double>[0.0, 0.56, 1.0],
        ),
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final double w = box.maxWidth;
          final double h = box.maxHeight;
          final double cx = w * 0.5;

          const BrewViewState previewState = BrewViewState(
            demoMode: true,
            lightOn: true,
            weightGrams: 165,
            elapsed: Duration(seconds: 95),
            flowGramsPerSecond: 3.1,
            targetGrams: 300,
            doseGrams: 20,
            isBrewing: true,
            primaryLabel: 'Stop',
            canReset: true,
          );

          if (showCarafeOnly) {
            final Rect srvRect = switch (server) {
              ServerOption.clearGlass => Rect.fromCenter(
                center: Offset(cx + 14, h * 0.56),
                width: 174,
                height: 141,
              ),
              ServerOption.standardGlass => Rect.fromCenter(
                center: Offset(cx + 10, h * 0.56),
                width: 178,
                height: 154,
              ),
              _ => Rect.fromCenter(
                center: Offset(cx + 8, h * 0.56),
                width: 176,
                height: 156,
              ),
            };
            final double mouthX = switch (server) {
              ServerOption.clearGlass => srvRect.left + srvRect.width * 0.395,
              ServerOption.standardGlass => srvRect.left + srvRect.width * 0.40,
              _ => srvRect.left + srvRect.width * 0.41,
            };
            final ServerLiquidProfile? glassProfile =
                server == ServerOption.clearGlass
                ? ServerLiquidProfile.clearGlassCutout(
                    srvRect,
                    spoutX: mouthX,
                    spoutY: srvRect.top + 8,
                    drawLabels: false,
                  )
                : (server == ServerOption.standardGlass
                      ? ServerLiquidProfile.standardGlassCutout(
                          srvRect,
                          spoutX: mouthX,
                          spoutY: srvRect.top + 8,
                          drawLabels: false,
                        )
                      : null);

            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                if (glassProfile != null)
                  CustomPaint(
                    painter: _PreviewAnimationPainter(
                      state: previewState,
                      phase: phase,
                      appearance: appearance,
                      glassProfile: glassProfile,
                      paintLiquid: true,
                      paintStream: false,
                      paintSteam: false,
                      ceramicGaugeRect: null,
                      steamCenter: Offset(mouthX, srvRect.top),
                    ),
                  ),
                Positioned.fromRect(
                  rect: srvRect,
                  child: Image.asset(
                    server.cutoutAsset,
                    key: const Key('gear-carafe-hero-image'),
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.high,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
                CustomPaint(
                  painter: _PreviewAnimationPainter(
                    state: previewState,
                    phase: phase,
                    appearance: appearance,
                    glassProfile: glassProfile,
                    paintLiquid: false,
                    paintStream: false,
                    paintSteam: true,
                    ceramicGaugeRect: glassProfile == null
                        ? Rect.fromLTWH(srvRect.left - 24, srvRect.top + 20, 10, srvRect.height - 32)
                        : null,
                    steamCenter: Offset(mouthX, srvRect.top + 10),
                  ),
                ),
              ],
            );
          }

          // Matched studio photographs (including the iconic default V60 WITH
          // its black metal stand!) render directly from the real studio photo
          // so the stand, walnut collar, and silicone Switch base are pristine!
          if (config.isStandardPair ||
              config.isClearSwitchPair ||
              config.isMatchedLampangPair) {
            final String sceneAsset = config.studioSceneAsset;
            final ServerLiquidProfile? studioProfile = config.isStandardPair
                ? ServerLiquidProfile.optionC()
                : (config.isClearSwitchPair
                      ? ServerLiquidProfile.clearSwitchStudio()
                      : null);
            final double steamY = config.isStandardPair
                ? 135.0
                : (config.isClearSwitchPair
                      ? 149.0
                      : (config.activeDripper == DripperOption.lampangBlack
                            ? 166.0
                            : 146.0));
            return Center(
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: 360.0,
                  height: 318.0,
                  child: ClipRect(
                    child: OverflowBox(
                      alignment: Alignment.topCenter,
                      minWidth: 360.0,
                      maxWidth: 360.0,
                      minHeight: 450.0,
                      maxHeight: 450.0,
                      child: Transform.translate(
                        offset: const Offset(0, -108.0),
                        child: Stack(
                          fit: StackFit.expand,
                          children: <Widget>[
                            Image.asset(
                              sceneAsset,
                              key: config.isClearSwitchPair
                                  ? const Key('gear-clear-dripper-hero-image')
                                  : null,
                              fit: BoxFit.fill,
                              filterQuality: FilterQuality.high,
                              gaplessPlayback: true,
                              errorBuilder: (_, _, _) => const SizedBox.shrink(),
                            ),
                            CustomPaint(
                              painter: _PreviewAnimationPainter(
                                state: previewState,
                                phase: phase,
                                appearance: appearance,
                                glassProfile: studioProfile,
                                paintLiquid: studioProfile != null,
                                paintStream: studioProfile != null,
                                paintSteam: true,
                                ceramicGaugeRect: studioProfile == null
                                    ? const Rect.fromLTWH(98.0, 266.0, 9.0, 94.0)
                                    : null,
                                steamCenter: Offset(180.0, steamY),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          // Full assembled Dripper + Server combo (side view) with live animation!
          final double sc = (h / 256.0).clamp(0.78, 1.0);
          final double floorY = h - 12.0;
          final Rect srvRect = switch (server) {
            ServerOption.clearGlass => Rect.fromLTWH(
              cx - 50 * sc,
              floorY - 101 * sc,
              126 * sc,
              102 * sc,
            ),
            ServerOption.standardGlass => Rect.fromLTWH(
              cx - 56 * sc,
              floorY - 108 * sc,
              128 * sc,
              110 * sc,
            ),
            _ => Rect.fromLTWH(
              cx - 56 * sc,
              floorY - 110 * sc,
              128 * sc,
              112 * sc,
            ),
          };
          final double mouthX = switch (server) {
            ServerOption.clearGlass => srvRect.left + srvRect.width * 0.395,
            ServerOption.standardGlass => srvRect.left + srvRect.width * 0.40,
            _ => srvRect.left + srvRect.width * 0.41,
          };
          final double mouthY = srvRect.top + srvRect.height * 0.125;

          final Rect collarRect = Rect.fromCenter(
            center: Offset(mouthX, mouthY + 1 * sc),
            width: 108 * sc,
            height: 27 * sc,
          );
          final Rect dripperRect = switch (dripper) {
            DripperOption.clearSwitch => Rect.fromLTWH(
              mouthX - 51 * sc,
              mouthY - 96 * sc,
              102 * sc,
              120 * sc,
            ),
            DripperOption.standardV60 => Rect.fromLTWH(
              mouthX - 52 * sc,
              mouthY - 90 * sc,
              104 * sc,
              92 * sc,
            ),
            _ => Rect.fromLTWH(
              mouthX - 54 * sc,
              mouthY - 72 * sc,
              122 * sc,
              79 * sc,
            ),
          };

          final double spoutY = switch (dripper) {
            DripperOption.clearSwitch => dripperRect.bottom - 1.5,
            DripperOption.standardV60 => dripperRect.bottom - 2.0,
            _ => mouthY + 6,
          };

          final ServerLiquidProfile? glassProfile =
              server == ServerOption.clearGlass
              ? ServerLiquidProfile.clearGlassCutout(
                  srvRect,
                  spoutX: mouthX,
                  spoutY: math.min(spoutY, mouthY + 18),
                  drawLabels: false,
                )
              : (server == ServerOption.standardGlass
                    ? ServerLiquidProfile.standardGlassCutout(
                        srvRect,
                        spoutX: mouthX,
                        spoutY: math.min(spoutY, mouthY + 16),
                        drawLabels: false,
                      )
                    : null);

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // Ground contact shadow.
              Positioned(
                left: mouthX - 58,
                top: floorY - 5,
                width: 116,
                height: 12,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      radius: 0.72,
                      colors: <Color>[Color(0xBB000000), Color(0x00000000)],
                    ),
                  ),
                ),
              ),
              if (glassProfile != null)
                CustomPaint(
                  painter: _PreviewAnimationPainter(
                    state: previewState,
                    phase: phase,
                    appearance: appearance,
                    glassProfile: glassProfile,
                    paintLiquid: true,
                    paintStream: false,
                    paintSteam: false,
                    ceramicGaugeRect: null,
                    steamCenter: Offset(mouthX, dripperRect.top + 8),
                  ),
                ),
              Positioned.fromRect(
                rect: srvRect,
                child: Image.asset(
                  server.cutoutAsset,
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.high,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
              CustomPaint(
                painter: _PreviewAnimationPainter(
                  state: previewState,
                  phase: phase,
                  appearance: appearance,
                  glassProfile: glassProfile,
                  paintLiquid: false,
                  paintStream: glassProfile != null,
                  paintSteam: false,
                  ceramicGaugeRect: glassProfile == null
                      ? Rect.fromLTWH(srvRect.left - 24, srvRect.top + 16, 9, srvRect.height - 26)
                      : null,
                  steamCenter: Offset(mouthX, dripperRect.top + 8),
                ),
              ),
              if (dripper.needsWalnutCollar)
                Positioned.fromRect(
                  rect: collarRect,
                  child: Image.asset(
                    kWalnutCollarAsset,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.high,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              Positioned.fromRect(
                rect: dripperRect,
                child: Image.asset(
                  dripper.sideAsset,
                  key: dripper == DripperOption.clearSwitch
                      ? const Key('gear-clear-dripper-hero-image')
                      : null,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
              CustomPaint(
                painter: _PreviewAnimationPainter(
                  state: previewState,
                  phase: phase,
                  appearance: appearance,
                  glassProfile: null,
                  paintLiquid: false,
                  paintStream: false,
                  paintSteam: true,
                  ceramicGaugeRect: null,
                  steamCenter: Offset(mouthX, dripperRect.top + 6),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PreviewAnimationPainter extends CustomPainter {
  _PreviewAnimationPainter({
    required this.state,
    required this.phase,
    required this.appearance,
    required this.glassProfile,
    required this.paintLiquid,
    required this.paintStream,
    required this.paintSteam,
    required this.ceramicGaugeRect,
    required this.steamCenter,
  }) : super(repaint: phase);

  final BrewViewState state;
  final Animation<double> phase;
  final BrewV3Appearance appearance;
  final ServerLiquidProfile? glassProfile;
  final bool paintLiquid;
  final bool paintStream;
  final bool paintSteam;
  final Rect? ceramicGaugeRect;
  final Offset steamCenter;

  @override
  void paint(Canvas canvas, Size size) {
    final double p = phase.value;
    final double phaseRad = p * 2.0 * math.pi;
    final BrewVisualState visual = BrewVisualState.fromState(
      state,
      wavePhase: p,
    );

    if (glassProfile != null) {
      if (paintLiquid) {
        StudioOverlayPainter.paintLiquidOnly(
          canvas,
          visual: visual,
          phaseRad: phaseRad,
          profile: glassProfile!,
        );
      }
      if (paintStream) {
        StudioOverlayPainter.paintStreamOnly(
          canvas,
          visual: visual,
          phaseRad: phaseRad,
          profile: glassProfile!,
        );
      }
    }
    if (ceramicGaugeRect != null) {
      StudioOverlayPainter.paintCeramicLevelGauge(
        canvas,
        state: state,
        visual: visual,
        phaseRad: phaseRad,
        appearance: appearance,
        rect: ceramicGaugeRect!,
        showLabels: true,
      );
    }
    if (paintSteam) {
      StudioOverlayPainter.paintSteamWisps(
        canvas,
        center: steamCenter,
        spreadWidth: 74.0,
        maxRise: 34.0,
        phaseRad: phaseRad,
        intensity: 0.92,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PreviewAnimationPainter oldDelegate) =>
      oldDelegate.glassProfile != glassProfile ||
      oldDelegate.paintLiquid != paintLiquid ||
      oldDelegate.paintStream != paintStream ||
      oldDelegate.paintSteam != paintSteam ||
      oldDelegate.ceramicGaugeRect != ceramicGaugeRect ||
      oldDelegate.steamCenter != steamCenter ||
      oldDelegate.appearance != appearance;
}

class _PairChip extends StatelessWidget {
  const _PairChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.appearance,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final BrewV3Appearance appearance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: active
              ? BrewV3Colors.accent.withValues(alpha: 0.18)
              : appearance.sheetButtonFill,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? BrewV3Colors.accent : appearance.chartBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              size: 12,
              color: active ? BrewV3Colors.accent : appearance.textSub,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: _gSans(
                size: 10.8,
                weight: FontWeight.w700,
                color: appearance.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpecialBadge extends StatelessWidget {
  const _SpecialBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: BrewV3Colors.accent,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: _gSans(
          size: 10,
          weight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _AngleChip extends StatelessWidget {
  const _AngleChip({
    required this.chipKey,
    required this.label,
    required this.selected,
    required this.appearance,
    required this.onTap,
  });

  final Key chipKey;
  final String label;
  final bool selected;
  final BrewV3Appearance appearance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: chipKey,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? BrewV3Colors.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: _gSans(
            size: 10.5,
            weight: FontWeight.w700,
            color: selected ? Colors.white : appearance.textSub,
          ),
        ),
      ),
    );
  }
}

class _SegmentTab extends StatelessWidget {
  const _SegmentTab({
    required this.tabKey,
    required this.label,
    required this.icon,
    required this.selected,
    required this.appearance,
    required this.onTap,
  });

  final Key tabKey;
  final String label;
  final IconData icon;
  final bool selected;
  final BrewV3Appearance appearance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      animationDuration: const Duration(milliseconds: 120),
      color: selected ? BrewV3Colors.accent : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        key: tabKey,
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                icon,
                size: 16,
                color: selected ? Colors.white : appearance.textSub,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _gSans(
                    size: 13,
                    weight: FontWeight.w700,
                    color: selected ? Colors.white : appearance.textSub,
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

class _GearOptionCard extends StatelessWidget {
  const _GearOptionCard({
    required this.cardKey,
    required this.assetPath,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.appearance,
    required this.onTap,
  });

  final Key cardKey;
  final String assetPath;
  final String title;
  final String subtitle;
  final bool selected;
  final BrewV3Appearance appearance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      animationDuration: const Duration(milliseconds: 120),
      color: selected
          ? BrewV3Colors.accent.withValues(alpha: 0.14)
          : appearance.chartCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? BrewV3Colors.accent : appearance.chartBorder,
          width: selected ? 1.8 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: cardKey,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
          child: Row(
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ColoredBox(
                  color: const Color(0xFF0A0A0D),
                  child: SizedBox(
                    width: 68,
                    height: 68,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Image.asset(
                        assetPath,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.medium,
                        gaplessPlayback: true,
                        errorBuilder: (_, _, _) => Icon(
                          Icons.coffee_rounded,
                          color: appearance.textSub,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: _gSans(
                        size: 13.8,
                        weight: FontWeight.w700,
                        color: appearance.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: _gSans(
                        size: 11.1,
                        color: appearance.textSub,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: selected ? BrewV3Colors.accent : appearance.textSub,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LampangColorwayTile extends StatelessWidget {
  const _LampangColorwayTile({
    required this.tileKey,
    required this.colorway,
    required this.selected,
    required this.angle,
    required this.isCarafeOnly,
    required this.appearance,
    required this.onTap,
  });

  final Key tileKey;
  final LampangRoosterColorway colorway;
  final bool selected;
  final GearPreviewAngle angle;
  final bool isCarafeOnly;
  final BrewV3Appearance appearance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String assetPath = isCarafeOnly
        ? colorway.serverAsset
        : (angle == GearPreviewAngle.top
              ? colorway.dripperTopAsset
              : colorway.coneSideAsset);

    return Material(
      animationDuration: const Duration(milliseconds: 120),
      color: selected
          ? BrewV3Colors.accent.withValues(alpha: 0.14)
          : appearance.sheetButtonFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? BrewV3Colors.accent : appearance.chartBorder,
          width: selected ? 1.8 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: tileKey,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
          child: Column(
            children: <Widget>[
              SizedBox(
                height: 62,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    assetPath,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, _, _) => Icon(
                      Icons.coffee_rounded,
                      color: colorway.accentColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: colorway.swatchColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: colorway.accentColor,
                        width: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      colorway.shortLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _gSans(
                        size: 10.5,
                        weight: FontWeight.w700,
                        color: appearance.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                isCarafeOnly ? 'คู่ดริปเปอร์เข้าชุด' : 'คู่เหยือกเข้าชุด',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _gSans(size: 9.2, color: appearance.textSub),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
