import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../gear/dripper_shower_models.dart';
import '../gear/dripper_shower_store.dart';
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

/// Full-screen "ปรับแต่งดริปเปอร์และชาวเวอร์" page styled with DROPA's theme
/// tokens (`#050506` dark surface, `#FF5A1F` accent orange, `#3DDC97` numeric
/// green, rounded cards, Thai copy, and full light-theme support).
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
  late final AnimationController _animCtrl;
  late BrewGearConfig _draft;
  List<SavedGearPreset> _presets = const <SavedGearPreset>[];
  int _activeTab = 0; // 0 = ดริปเปอร์, 1 = ชาวเวอร์
  GearPreviewAngle _angle = GearPreviewAngle.side;

  @override
  void initState() {
    super.initState();
    _store = widget.store ?? const SharedPreferencesBrewGearStore();
    _draft = widget.initialConfig;
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
    unawaited(_loadPresets());
  }

  Future<void> _loadPresets() async {
    final List<SavedGearPreset> loaded = await _store.loadPresets();
    if (!mounted) return;
    setState(() => _presets = loaded);
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  void _update(BrewGearConfig next) {
    setState(() => _draft = next);
  }

  void _reset() {
    _update(BrewGearConfig.defaults);
  }

  Future<void> _savePreset() async {
    final BrewV3Appearance a = BrewV3Appearance.of(widget.background);
    final TextEditingController nameCtrl = TextEditingController(
      text: _draft.presetName ?? _draft.activeDripperName,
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
              hintText: 'ตั้งชื่อชุด เช่น กาไก่เช้าวันหยุด',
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
                  trimmed.isEmpty ? _draft.activeDripperName : trimmed,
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
      config: _draft.copyWith(presetName: entered),
      createdAt: DateTime.now().toUtc().toIso8601String(),
    );
    final List<SavedGearPreset> next = <SavedGearPreset>[preset, ..._presets];
    await _store.savePresets(next);
    if (!mounted) return;
    setState(() {
      _presets = next.take(kMaxSavedGearPresets).toList();
      _draft = _draft.copyWith(presetName: entered);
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
    await _store.saveActive(_draft);
    if (!mounted) return;
    Navigator.of(context).pop(_draft);
  }

  @override
  Widget build(BuildContext context) {
    final BrewV3Appearance a = BrewV3Appearance.of(widget.background);
    final SimulatedFlowEstimate flow = _draft.estimateSimulatedFlow();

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
                            _buildPreviewCard(a, flow),
                            const SizedBox(height: 12),
                            _buildTabs(a),
                            const SizedBox(height: 12),
                            if (_activeTab == 0)
                              ..._buildDripperTab(a)
                            else
                              ..._buildShowerTab(a),
                            if (_presets.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 14),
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
                  'ปรับแต่งดริปเปอร์และชาวเวอร์',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _gSans(
                    size: 16.5,
                    weight: FontWeight.w700,
                    color: a.textPrimary,
                  ),
                ),
                Text(
                  'เลือกชุดที่ชอบ พรีวิวเปลี่ยนทันที เก็บไว้ในเครื่องออฟไลน์',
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

  Widget _buildPreviewCard(BrewV3Appearance a, SimulatedFlowEstimate flow) {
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
            height: 244,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                AnimatedBuilder(
                  animation: _animCtrl,
                  builder: (BuildContext context, Widget? child) {
                    return GearLivePreviewStage(
                      config: _draft,
                      angle: _angle,
                      phase: _animCtrl.value,
                      appearance: a,
                      showShowerTab: _activeTab == 1,
                    );
                  },
                ),
                // Side / Top toggle pill.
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
                // Special Edition badge overlay when Lampang Rooster is active.
                if (_draft.isLampangEdition)
                  Positioned(
                    left: 10,
                    top: 10,
                    child: _SpecialBadge(label: 'รุ่นพิเศษ'),
                  ),
              ],
            ),
          ),
          // Simulated flow readout row (green numbers + clear disclaimer).
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: a.chartBorder)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            _draft.activeDripperName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _gSans(
                              size: 13.5,
                              weight: FontWeight.w700,
                              color: a.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            _draft.detailSummary,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: _gSans(size: 10.5, color: a.textSub),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Text(
                          flow.flowText,
                          key: const Key('gear-simulated-flow-value'),
                          style: BrewV3Typography.mono(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: BrewV3Colors.targetGreen,
                          ),
                        ),
                        Text(
                          '${flow.drainLabel} · ${flow.coverageLabel}',
                          style: _gSans(
                            size: 10.5,
                            weight: FontWeight.w600,
                            color: a.targetGreen,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: flow.normalizedSpeed,
                    minHeight: 5,
                    backgroundColor: a.arcTrack,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      BrewV3Colors.targetGreen,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.info_outline_rounded,
                      size: 13,
                      color: BrewV3Colors.accent,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      kSimulatedFlowDisclaimer,
                      key: const Key('gear-simulated-disclaimer'),
                      style: _gSans(
                        size: 11,
                        weight: FontWeight.w600,
                        color: BrewV3Colors.accent,
                      ),
                    ),
                  ],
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
              tabKey: const Key('gear-tab-shower'),
              label: 'ชาวเวอร์',
              icon: Icons.shower_outlined,
              selected: _activeTab == 1,
              appearance: a,
              onTap: () => setState(() => _activeTab = 1),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildDripperTab(BrewV3Appearance a) {
    return <Widget>[
      _buildLampangSpecialCard(a),
      const SizedBox(height: 12),
      _SectionTitle(
        title: 'ดริปเปอร์ 10 แบบ',
        subtitle: 'ออกแบบใหม่ทั้งหมด เลื่อนเลือกได้ทันที',
        appearance: a,
      ),
      const SizedBox(height: 8),
      SizedBox(
        height: 132,
        child: ListView.separated(
          key: const Key('gear-dripper-list'),
          scrollDirection: Axis.horizontal,
          itemCount: DripperStyle.values.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (BuildContext context, int i) {
            final DripperStyle style = DripperStyle.values[i];
            final bool selected =
                !_draft.isLampangEdition && _draft.dripperStyle == style;
            final BrewGearConfig cardCfg = _draft.copyWith(
              isLampangEdition: false,
              dripperStyle: style,
              ribStyle: style.defaultRib,
              holeType: style.defaultHole,
            );
            return _GearPreviewCard(
              cardKey: Key('gear-dripper-card-${style.id}'),
              selected: selected,
              appearance: a,
              title: '${style.indexNumber}. ${style.shortLabel}',
              subtitle: style.description,
              preview: DripperThumbnailWidget(
                config: cardCfg,
                angle: _angle,
                size: 56,
                appearance: a,
              ),
              onTap: () => _update(
                _draft.copyWith(
                  isLampangEdition: false,
                  dripperStyle: style,
                  ribStyle: style.defaultRib,
                  holeType: style.defaultHole,
                  clearPresetName: true,
                ),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 14),
      _buildDripperCustomizationCard(a),
    ];
  }

  Widget _buildLampangSpecialCard(BrewV3Appearance a) {
    return Container(
      key: const Key('gear-lampang-card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: a.chartCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _draft.isLampangEdition
              ? BrewV3Colors.accent
              : BrewV3Colors.accent.withValues(alpha: 0.48),
          width: _draft.isLampangEdition ? 1.8 : 1.1,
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
            'ทรงกรวยร่องเกลียวโค้ง ฐานจานกลม หูจับขวา ลายไก่วาดใหม่ไร้โลโก้ พร้อมเหยือกเข้าคู่',
            style: _gSans(size: 11.2, color: a.textSub, height: 1.3),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              for (int i = 0; i < LampangRoosterColorway.values.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _LampangColorwayTile(
                    colorway: LampangRoosterColorway.values[i],
                    selected:
                        _draft.isLampangEdition &&
                        _draft.lampangColorway ==
                            LampangRoosterColorway.values[i],
                    angle: _angle,
                    appearance: a,
                    onTap: () => _update(
                      BrewGearConfig.lampang(
                        LampangRoosterColorway.values[i],
                        showerEnabled: _draft.showerEnabled,
                        showerStyle: _draft.showerStyle,
                        showerHoleCount: _draft.showerHoleCount,
                        showerHoleSizeMm: _draft.showerHoleSizeMm,
                        showerHeightMm: _draft.showerHeightMm,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDripperCustomizationCard(BrewV3Appearance a) {
    final bool lockedLampang = _draft.isLampangEdition;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: a.chartCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: a.chartBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'ปรับแต่งรายละเอียดดริปเปอร์',
                  style: _gSans(
                    size: 14,
                    weight: FontWeight.w700,
                    color: a.textPrimary,
                  ),
                ),
              ),
              if (lockedLampang)
                Text(
                  'ล็อกทรงรุ่นพิเศษ',
                  style: _gSans(
                    size: 10.5,
                    weight: FontWeight.w600,
                    color: BrewV3Colors.accent,
                  ),
                ),
            ],
          ),
          if (lockedLampang) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              'รุ่นพิเศษกาไก่ลำปางใช้ผิวเคลือบและลายเฉพาะตัว — เลือกดริปเปอร์ 1–10 ด้านบนหากต้องการปรับวัสดุ สี ขนาด ร่อง และรูก้นเอง',
              style: _gSans(size: 11, color: a.textSub, height: 1.3),
            ),
          ] else ...<Widget>[
            const SizedBox(height: 12),
            _SubLabel(label: 'วัสดุ', appearance: a),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: DripperMaterial.values
                  .map(
                    (DripperMaterial m) => _ChoiceChip(
                      label: m.label,
                      selected: _draft.material == m,
                      appearance: a,
                      onTap: () => _update(_draft.copyWith(material: m)),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            _SubLabel(label: 'สี', appearance: a),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: kDripperColorSwatches
                  .map(
                    (Color c) => GestureDetector(
                      onTap: () =>
                          _update(_draft.copyWith(colorValue: c.toARGB32())),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _draft.colorValue == c.toARGB32()
                                ? BrewV3Colors.accent
                                : a.chartBorder,
                            width: _draft.colorValue == c.toARGB32() ? 2.6 : 1.2,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            _SubLabel(label: 'ขนาด', appearance: a),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: DripperSize.values
                  .map(
                    (DripperSize s) => _ChoiceChip(
                      label: '${s.code} · ${s.label}',
                      selected: _draft.size == s,
                      appearance: a,
                      onTap: () => _update(_draft.copyWith(size: s)),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            _SubLabel(label: 'ร่องด้านใน', appearance: a),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: DripperRibStyle.values
                  .map(
                    (DripperRibStyle r) => _ChoiceChip(
                      label: r.label,
                      selected: _draft.ribStyle == r,
                      appearance: a,
                      onTap: () => _update(_draft.copyWith(ribStyle: r)),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            _SubLabel(label: 'รูก้นดริปเปอร์', appearance: a),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: DripperHoleType.values
                  .map(
                    (DripperHoleType h) => _ChoiceChip(
                      label: h.label,
                      selected: _draft.holeType == h,
                      appearance: a,
                      onTap: () => _update(_draft.copyWith(holeType: h)),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildShowerTab(BrewV3Appearance a) {
    return <Widget>[
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: a.chartCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: a.chartBorder),
        ),
        child: Row(
          children: <Widget>[
            Icon(Icons.shower_outlined, color: BrewV3Colors.accent, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'แสดงชาวเวอร์บนหน้าชงหลัก',
                    style: _gSans(
                      size: 13.5,
                      weight: FontWeight.w700,
                      color: a.textPrimary,
                    ),
                  ),
                  Text(
                    'เปิดเพื่อซ้อนหัวชาวเวอร์เหนือดริปเปอร์ตอนชง',
                    style: _gSans(size: 11, color: a.textSub),
                  ),
                ],
              ),
            ),
            Switch(
              key: const Key('gear-shower-enabled-switch'),
              value: _draft.showerEnabled,
              activeThumbColor: BrewV3Colors.accent,
              onChanged: (bool v) => _update(_draft.copyWith(showerEnabled: v)),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      _SectionTitle(
        title: 'ชาวเวอร์ 10 รูปแบบ',
        subtitle: 'แตะการ์ดเพื่อเปลี่ยนรูปแบบรูน้ำทันที',
        appearance: a,
      ),
      const SizedBox(height: 8),
      SizedBox(
        height: 132,
        child: ListView.separated(
          key: const Key('gear-shower-list'),
          scrollDirection: Axis.horizontal,
          itemCount: ShowerStyle.values.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (BuildContext context, int i) {
            final ShowerStyle style = ShowerStyle.values[i];
            final bool selected = _draft.showerStyle == style;
            return _GearPreviewCard(
              cardKey: Key('gear-shower-card-${style.id}'),
              selected: selected,
              appearance: a,
              title: '${style.indexNumber}. ${style.shortLabel}',
              subtitle: style.description,
              preview: AnimatedBuilder(
                animation: _animCtrl,
                builder: (BuildContext context, Widget? child) {
                  return ShowerThumbnailWidget(
                    config: _draft.copyWith(
                      showerStyle: style,
                      showerHoleCount: style.defaultHoleCount,
                    ),
                    angle: GearPreviewAngle.top,
                    size: 54,
                    phase: _animCtrl.value,
                    appearance: a,
                  );
                },
              ),
              onTap: () => _update(
                _draft.copyWith(
                  showerEnabled: true,
                  showerStyle: style,
                  showerHoleCount: style.defaultHoleCount,
                  clearPresetName: true,
                ),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: a.chartCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: a.chartBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'ปรับละเอียดหัวชาวเวอร์',
              style: _gSans(
                size: 14,
                weight: FontWeight.w700,
                color: a.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            _SliderRow(
              sliderKey: const Key('gear-shower-holes-slider'),
              label: 'จำนวนรู',
              valueLabel: '${_draft.showerHoleCount} รู',
              value: _draft.showerHoleCount.toDouble(),
              min: 1,
              max: 40,
              divisions: 39,
              appearance: a,
              onChanged: (double v) => _update(
                _draft.copyWith(
                  showerEnabled: true,
                  showerHoleCount: v.round(),
                ),
              ),
            ),
            _SliderRow(
              sliderKey: const Key('gear-shower-size-slider'),
              label: 'ขนาดรู',
              valueLabel: '${_draft.showerHoleSizeMm.toStringAsFixed(1)} มม.',
              value: _draft.showerHoleSizeMm,
              min: 0.6,
              max: 3.5,
              divisions: 29,
              appearance: a,
              onChanged: (double v) => _update(
                _draft.copyWith(showerEnabled: true, showerHoleSizeMm: v),
              ),
            ),
            _SliderRow(
              sliderKey: const Key('gear-shower-height-slider'),
              label: 'ความสูงเหนือดริปเปอร์',
              valueLabel: '${_draft.showerHeightMm.round()} มม.',
              value: _draft.showerHeightMm,
              min: 15,
              max: 85,
              divisions: 70,
              appearance: a,
              onChanged: (double v) => _update(
                _draft.copyWith(showerEnabled: true, showerHeightMm: v),
              ),
            ),
          ],
        ),
      ),
    ];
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
              Text(
                label,
                style: _gSans(
                  size: 13.5,
                  weight: FontWeight.w700,
                  color: selected ? Colors.white : appearance.textSub,
                ),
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
    required this.colorway,
    required this.selected,
    required this.angle,
    required this.appearance,
    required this.onTap,
  });

  final LampangRoosterColorway colorway;
  final bool selected;
  final GearPreviewAngle angle;
  final BrewV3Appearance appearance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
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
        key: Key('gear-lampang-${colorway.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
          child: Column(
            children: <Widget>[
              SizedBox(
                height: 70,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: ColoredBox(
                    color: colorway == LampangRoosterColorway.blackGold &&
                            angle != GearPreviewAngle.top
                        ? const Color(0xFF060608)
                        : Colors.transparent,
                    child: Padding(
                      padding: EdgeInsets.all(
                        colorway == LampangRoosterColorway.blackGold &&
                                angle != GearPreviewAngle.top
                            ? 2
                            : 0,
                      ),
                      child: Image.asset(
                        angle == GearPreviewAngle.top
                            ? colorway.dripperTopAsset
                            : colorway.assembledSideAsset,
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
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: colorway.swatchColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: colorway.accentColor, width: 1.2),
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
                colorway.hasCups ? '+ ถ้วยเล็ก 2 ใบ' : 'พร้อมเหยือก',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _gSans(
                  size: 9.2,
                  color: colorway.hasCups
                      ? BrewV3Colors.targetGreen
                      : appearance.textSub,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GearPreviewCard extends StatelessWidget {
  const _GearPreviewCard({
    required this.cardKey,
    required this.selected,
    required this.appearance,
    required this.title,
    required this.subtitle,
    required this.preview,
    required this.onTap,
  });

  final Key cardKey;
  final bool selected;
  final BrewV3Appearance appearance;
  final String title;
  final String subtitle;
  final Widget preview;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 112,
      child: Material(
        color: selected
            ? BrewV3Colors.accent.withValues(alpha: 0.14)
            : appearance.chartCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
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
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 7),
            child: Column(
              children: <Widget>[
                SizedBox(height: 56, child: Center(child: preview)),
                const SizedBox(height: 5),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: _gSans(
                    size: 11,
                    weight: FontWeight.w700,
                    color: appearance.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: _gSans(
                    size: 9.2,
                    color: appearance.textSub,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.subtitle,
    required this.appearance,
  });

  final String title;
  final String subtitle;
  final BrewV3Appearance appearance;

  @override
  Widget build(BuildContext context) {
    return Column(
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
        Text(
          subtitle,
          style: _gSans(size: 11, color: appearance.textSub),
        ),
      ],
    );
  }
}

class _SubLabel extends StatelessWidget {
  const _SubLabel({required this.label, required this.appearance});

  final String label;
  final BrewV3Appearance appearance;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: _gSans(
        size: 12,
        weight: FontWeight.w600,
        color: appearance.textSub,
      ),
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.label,
    required this.selected,
    required this.appearance,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final BrewV3Appearance appearance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? BrewV3Colors.accent.withValues(alpha: 0.18)
              : appearance.sheetButtonFill,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? BrewV3Colors.accent : appearance.chartBorder,
          ),
        ),
        child: Text(
          label,
          style: _gSans(
            size: 12,
            weight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? BrewV3Colors.accent : appearance.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.sliderKey,
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.appearance,
    required this.onChanged,
  });

  final Key sliderKey;
  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final BrewV3Appearance appearance;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              label,
              style: _gSans(
                size: 12.5,
                weight: FontWeight.w600,
                color: appearance.textPrimary,
              ),
            ),
            const Spacer(),
            Text(
              valueLabel,
              style: _gSans(
                size: 12.5,
                weight: FontWeight.w700,
                color: BrewV3Colors.targetGreen,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: BrewV3Colors.accent,
            inactiveTrackColor: appearance.arcTrack,
            thumbColor: BrewV3Colors.accent,
            overlayColor: BrewV3Colors.accent.withValues(alpha: 0.16),
          ),
          child: Slider(
            key: sliderKey,
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
