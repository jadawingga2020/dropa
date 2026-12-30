import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../gear/dripper_shower_models.dart';
import '../gear/dripper_shower_store.dart';
import 'brew_studio_painter.dart';
import 'brew_v3_appearance.dart';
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

/// Clean, focused "ดริปเปอร์และเหยือกดริปกาแฟ" selector page:
///  * Tab 1 (**"ดริปเปอร์"**): Special Edition กาไก่ลำปาง (3 colorways) + option
///    to return to the standard studio glass set (zero extra 10-dripper clutter).
///  * Tab 2 (**"เหยือกดริปกาแฟ"**): Choose from the 3 Special Edition matching
///    coffee server carafes (ขาวด้านลายจุด / ครีมเคลือบเงาขอบแดง / ดำด้านหางทอง).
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
    extends State<DripperShowerCustomizerPage> {
  late final BrewGearStore _store;
  late BrewGearConfig _draft;
  List<SavedGearPreset> _presets = const <SavedGearPreset>[];
  int _activeTab = 0; // 0 = ดริปเปอร์, 1 = เหยือกดริปกาแฟ
  GearPreviewAngle _angle = GearPreviewAngle.side;

  @override
  void initState() {
    super.initState();
    _store = widget.store ?? const SharedPreferencesBrewGearStore();
    _draft = widget.initialConfig.copyWith(showerEnabled: false);
    unawaited(_loadPresets());
  }

  Future<void> _loadPresets() async {
    final List<SavedGearPreset> loaded = await _store.loadPresets();
    if (!mounted) return;
    setState(() => _presets = loaded);
  }

  void _update(BrewGearConfig next) {
    setState(() => _draft = next.copyWith(showerEnabled: false));
  }

  void _reset() {
    _update(BrewGearConfig.defaults);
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
              hintText: 'ตั้งชื่อชุด เช่น กาไก่ดำยามเช้า',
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
                Expanded(
                  child: SingleChildScrollView(
                    key: const Key('gear-scroll-view'),
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 18),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            _buildPreviewCard(a),
                            const SizedBox(height: 12),
                            _buildTabs(a),
                            const SizedBox(height: 12),
                            if (_activeTab == 0)
                              _buildDripperTab(a)
                            else
                              _buildCarafeTab(a),
                            const SizedBox(height: 12),
                            _buildStandardOptionTile(a),
                            if (_presets.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 12),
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
                  'เลือกรุ่นพิเศษกาไก่ลำปาง แบบใส หรือชุดมาตรฐาน เก็บไว้ในเครื่องออฟไลน์',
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
    final bool isLampang = _draft.isLampangEdition;
    final bool isClearGlass = _draft.isClearGlassEdition;
    final bool isCarafeTab = _activeTab == 1;
    final bool showAngleToggle = (isLampang || isClearGlass) && !isCarafeTab;

    Widget previewBody;
    if (isClearGlass && isCarafeTab) {
      previewBody = Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const ColoredBox(color: Color(0xFF060606)),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Image.asset(
              kClearGlassServerAsset,
              key: const Key('gear-carafe-hero-image'),
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ],
      );
    } else if (isClearGlass) {
      previewBody = Stack(
        fit: StackFit.expand,
        children: <Widget>[
          ColoredBox(
            color: _angle == GearPreviewAngle.top
                ? const Color(0xFF060507)
                : const Color(0xFF080709),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            child: Image.asset(
              _angle == GearPreviewAngle.top
                  ? kClearSwitchDripperTopAsset
                  : kClearSwitchDripperSideAsset,
              key: const Key('gear-clear-dripper-hero-image'),
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ],
      );
    } else if (isCarafeTab && isLampang) {
      previewBody = Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, 0.08),
                radius: 0.78,
                colors: <Color>[
                  Color(0xFF281A10),
                  Color(0xFF0A0909),
                  Color(0xFF060608),
                ],
                stops: <double>[0.0, 0.56, 1.0],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 34, 28, 22),
            child: Image.asset(
              _draft.lampangColorway.serverAsset,
              key: const Key('gear-carafe-hero-image'),
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ],
      );
    } else if (isLampang) {
      previewBody = GearLivePreviewStage(
        config: _draft.copyWith(showerEnabled: false),
        angle: _angle,
        phase: 0.0,
        appearance: a,
        showShowerTab: false,
      );
    } else {
      previewBody = Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const ColoredBox(color: Color(0xFF060608)),
          Image.asset(
            kBrewStudioOptionCAsset,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ],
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
            height: 256,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                previewBody,
                if (isLampang)
                  const Positioned(
                    left: 10,
                    top: 10,
                    child: _SpecialBadge(label: 'รุ่นพิเศษ'),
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
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: a.chartBorder)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  isClearGlass
                      ? (isCarafeTab
                            ? 'เหยือกแก้วใส · ขีด 300/400/500 ml'
                            : 'ดริปเปอร์แก้วใส · แบบสวิตช์')
                      : (isLampang
                            ? (isCarafeTab
                                  ? 'เหยือกกาไก่ลำปาง · ${_draft.lampangColorway.label}'
                                  : 'กาไก่ลำปาง · ${_draft.lampangColorway.label}')
                            : 'ชุดแก้วมาตรฐาน (V60 สตูดิโอ)'),
                  style: _gSans(
                    size: 14,
                    weight: FontWeight.w700,
                    color: a.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isClearGlass
                      ? (isCarafeTab
                            ? 'แก้วบอโรซิลิเกตใส · ทรงคางหมูฐานกว้าง หูจับเหลี่ยมตรง'
                            : 'แก้วใสร่องเกลียว · ฐานซิลิโคนดำด้านพร้อมก้านสวิตช์ใส')
                      : (isLampang
                            ? 'เซรามิกพู่กันไทย · ห่วงรองไม้วอลนัท · ไร้โลโก้และชื่อร้าน'
                            : 'ดริปเปอร์แก้วใสพร้อมเหยือกแก้วและขาตั้งสตูดิโอดั้งเดิม'),
                  style: _gSans(size: 11.5, color: a.textSub),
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
    final bool isLampang = _draft.isLampangEdition;
    final bool isClear = _draft.isClearGlassEdition;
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
                'ทรงกรวยร่องเกลียวโค้ง วางแนบห่วงไม้วอลนัท ลายไก่วาดใหม่ไร้โลโก้ พร้อมเหยือกเข้าคู่',
                style: _gSans(size: 11.2, color: a.textSub, height: 1.3),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  for (int i = 0; i < LampangRoosterColorway.values.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _LampangColorwayTile(
                        tileKey: Key('gear-lampang-${LampangRoosterColorway.values[i].id}'),
                        colorway: LampangRoosterColorway.values[i],
                        selected:
                            isLampang &&
                            _draft.lampangColorway ==
                                LampangRoosterColorway.values[i],
                        angle: _angle,
                        isCarafeOnly: false,
                        appearance: a,
                        onTap: () => _update(
                          BrewGearConfig.lampang(LampangRoosterColorway.values[i]),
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
        _ClearGlassOptionCard(
          cardKey: const Key('gear-dripper-clear-glass'),
          assetPath: _angle == GearPreviewAngle.top
              ? kClearSwitchDripperTopAsset
              : kClearSwitchDripperSideAsset,
          title: 'แบบใส · แก้วใสสวิตช์',
          subtitle: 'แก้วบอโรซิลิเกตร่องเกลียว ฐานซิลิโคนดำพร้อมก้านสวิตช์ใส (คู่เหยือกแก้วใส)',
          selected: isClear,
          appearance: a,
          onTap: () => _update(BrewGearConfig.clearGlass),
        ),
      ],
    );
  }

  Widget _buildCarafeTab(BrewV3Appearance a) {
    final bool isLampang = _draft.isLampangEdition;
    final bool isClear = _draft.isClearGlassEdition;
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
                'เลือกเหยือกดริปกาแฟลายที่ชอบ ระบบจะสลับคู่สีดริปเปอร์และหน้าชงหลักให้เข้าชุดกันทันที',
                style: _gSans(size: 11.2, color: a.textSub, height: 1.3),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  for (int i = 0; i < LampangRoosterColorway.values.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _LampangColorwayTile(
                        tileKey: Key('gear-carafe-${LampangRoosterColorway.values[i].id}'),
                        colorway: LampangRoosterColorway.values[i],
                        selected:
                            isLampang &&
                            _draft.lampangColorway ==
                                LampangRoosterColorway.values[i],
                        angle: GearPreviewAngle.side,
                        isCarafeOnly: true,
                        appearance: a,
                        onTap: () => _update(
                          BrewGearConfig.lampang(LampangRoosterColorway.values[i]),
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
        _ClearGlassOptionCard(
          cardKey: const Key('gear-carafe-clear-glass'),
          assetPath: kClearGlassServerAsset,
          title: 'แบบใส · เหยือกแก้วใส',
          subtitle: 'แก้วบอโรซิลิเกตทรงคางหมูฐานกว้าง หูจับเหลี่ยมตรง ขีด 300/400/500 ml',
          selected: isClear,
          appearance: a,
          onTap: () => _update(BrewGearConfig.clearGlass),
        ),
      ],
    );
  }

  Widget _buildStandardOptionTile(BrewV3Appearance a) {
    final bool selected =
        !_draft.isLampangEdition && !_draft.isClearGlassEdition;
    return Material(
      animationDuration: const Duration(milliseconds: 120),
      color: selected
          ? BrewV3Colors.accent.withValues(alpha: 0.14)
          : a.chartCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? BrewV3Colors.accent : a.chartBorder,
          width: selected ? 1.6 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('gear-select-standard'),
        onTap: _reset,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: <Widget>[
              Icon(
                selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: selected ? BrewV3Colors.accent : a.textSub,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'ใช้ชุดแก้วมาตรฐาน (V60 สตูดิโอ)',
                      style: _gSans(
                        size: 13.5,
                        weight: FontWeight.w700,
                        color: a.textPrimary,
                      ),
                    ),
                    Text(
                      'กลับไปใช้ดริปเปอร์แก้วใสและเหยือกแก้วดั้งเดิม',
                      style: _gSans(size: 11, color: a.textSub),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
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
                onPressed: _reset,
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

class _ClearGlassOptionCard extends StatelessWidget {
  const _ClearGlassOptionCard({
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
                  color: const Color(0xFF000000),
                  child: SizedBox(
                    width: 68,
                    height: 68,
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
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: _gSans(
                        size: 14,
                        weight: FontWeight.w700,
                        color: appearance.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: _gSans(
                        size: 11.2,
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
              : colorway.assembledSideAsset);
    final bool darkFrame =
        !isCarafeOnly &&
        colorway == LampangRoosterColorway.blackGold &&
        angle != GearPreviewAngle.top;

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
                height: 76,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: ColoredBox(
                    color: darkFrame
                        ? const Color(0xFF060608)
                        : Colors.transparent,
                    child: Padding(
                      padding: EdgeInsets.all(darkFrame ? 2 : 0),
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
                isCarafeOnly ? 'เหยือกลายพิเศษ' : 'พร้อมเหยือก',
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
