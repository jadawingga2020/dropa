import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../guided/guided_brew_engine.dart';
import '../guided/guided_log.dart';
import '../journal/brew_card_exporter.dart';
import '../journal/brew_journal_models.dart';
import '../recipes/drip_recipe.dart';
import 'brew_method_icons.dart';
import 'brew_v3_appearance.dart';
import 'brew_v3_themes.dart';
import 'brew_v3_tokens.dart';
import 'flavor_radar_chart.dart';
import 'guided_widgets.dart';

/// Visual card themes for exported JPG brew cards.
enum BrewShareCardTheme {
  studioDark('dark', 'สตูดิโอดำ'),
  warmCream('cream', 'กระดาษครีม'),
  cleanLight('light', 'มินิมอลขาว');

  const BrewShareCardTheme(this.code, this.label);

  final String code;
  final String label;
}

class _CardPalette {
  const _CardPalette({
    required this.bg,
    required this.surface,
    required this.border,
    required this.ink,
    required this.subInk,
    required this.accent,
    required this.radarFill,
    required this.radarGrid,
    required this.watermark,
  });

  final Color bg;
  final Color surface;
  final Color border;
  final Color ink;
  final Color subInk;
  final Color accent;
  final Color radarFill;
  final Color radarGrid;
  final Color watermark;

  static _CardPalette of(BrewShareCardTheme theme) => switch (theme) {
    BrewShareCardTheme.studioDark => const _CardPalette(
      bg: Color(0xFF0E0E11),
      surface: Color(0xFF17171C),
      border: Color(0xFF2B2B33),
      ink: Color(0xFFF6F2EC),
      subInk: Color(0xFFAFAFB8),
      accent: Color(0xFFFF6A33),
      radarFill: Color(0x4DFF6A33),
      radarGrid: Color(0x2EFFFFFF),
      watermark: Color(0x0BFFFFFF),
    ),
    BrewShareCardTheme.warmCream => const _CardPalette(
      bg: Color(0xFFF7F1E7),
      surface: Color(0xFFFFFCF7),
      border: Color(0xFFE1D5C3),
      ink: Color(0xFF2A1D14),
      subInk: Color(0xFF6B594B),
      accent: Color(0xFFB5512A),
      radarFill: Color(0x4AB5512A),
      radarGrid: Color(0x282A1D14),
      watermark: Color(0x082A1D14),
    ),
    BrewShareCardTheme.cleanLight => const _CardPalette(
      bg: Color(0xFFFFFFFF),
      surface: Color(0xFFF6F6F7),
      border: Color(0xFFE2E2E6),
      ink: Color(0xFF1A1A1E),
      subInk: Color(0xFF62626C),
      accent: Color(0xFFC85227),
      radarFill: Color(0x42C85227),
      radarGrid: Color(0x221A1A1E),
      watermark: Color(0x071A1A1E),
    ),
  };
}

/// Interactive preview & JPG export page for sharing a brew with friends.
class BrewShareCardPage extends StatefulWidget {
  const BrewShareCardPage({
    super.key,
    required this.entry,
    required this.background,
    this.exportStore,
  });

  final GuidedBrewEntry entry;
  final BrewBackgroundSelection background;
  final BrewCardExportStore? exportStore;

  @override
  State<BrewShareCardPage> createState() => _BrewShareCardPageState();
}

class _BrewShareCardPageState extends State<BrewShareCardPage> {
  final GlobalKey _cardKey = GlobalKey();
  late final BrewCardExportStore _exportStore;

  BrewShareCardTheme _cardTheme = BrewShareCardTheme.warmCream;
  bool _showOptions = false;
  bool _showBean = true;
  bool _showEquipment = true;
  bool _showSteps = true;
  bool _showRadar = true;
  bool _showNotes = true;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _exportStore = widget.exportStore ?? const DeviceBrewCardExportStore();
    _cardTheme = widget.background.isLight
        ? BrewShareCardTheme.warmCream
        : BrewShareCardTheme.studioDark;
  }

  Future<void> _exportJpeg({required bool share}) async {
    if (_exporting) {
      return;
    }
    setState(() => _exporting = true);
    try {
      // Wait for any layout/filter toggle frame to finish painting first.
      await WidgetsBinding.instance.endOfFrame;
      final _CardPalette palette = _CardPalette.of(_cardTheme);
      final Uint8List jpeg = await captureBoundaryAsJpeg(
        _cardKey,
        pixelRatio: 3.0,
        quality: 92,
        backgroundColor: palette.bg,
      );
      final String title = widget.entry.bean?.name.isNotEmpty == true
          ? widget.entry.bean!.name
          : widget.entry.recipeName;
      final BrewCardExportResult result = await _exportStore.saveJpeg(
        jpegBytes: jpeg,
        baseName: title,
        subject: 'สูตรดริป DROPA — $title',
        share: share,
      );
      if (!mounted) {
        return;
      }
      final String kb = (result.bytesLength / 1024).toStringAsFixed(0);
      final String msg = share
          ? (result.shareError == null
                ? 'สร้างการ์ด JPG แล้ว ($kb KB)'
                : 'บันทึกไฟล์ JPG แล้ว แต่เปิดหน้าแชร์ไม่ได้')
          : 'บันทึกไฟล์ JPG แล้ว ($kb KB)';
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(msg)),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('สร้างรูป JPG ไม่สำเร็จ ลองอีกครั้ง')),
      );
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final BrewV3Appearance a = BrewV3Appearance.of(widget.background);
    final GuidedBrewEntry entry = widget.entry;
    return GuidedPageFrame(
      key: const Key('brew-share-card-page'),
      background: widget.background,
      title: 'แชร์การ์ดสูตรชง (JPG)',
      titleKey: const Key('brew-share-card-title'),
      backKey: const Key('brew-share-card-back'),
      trailing: IconButton(
        key: const Key('brew-share-options-toggle'),
        tooltip: 'ปรับแต่งการ์ด',
        icon: Icon(
          Icons.tune_rounded,
          color: _showOptions ? a.accent : a.textPrimary,
        ),
        onPressed: () => setState(() => _showOptions = !_showOptions),
      ),
      child: Column(
        children: <Widget>[
          if (_showOptions)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: GuidedCard(
                key: const Key('brew-share-options-panel'),
                appearance: a,
                margin: EdgeInsets.zero,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'สไตล์การ์ด',
                      style: guidedSans(
                        size: 11,
                        weight: FontWeight.w700,
                        color: a.textSub,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        for (final BrewShareCardTheme t
                            in BrewShareCardTheme.values) ...<Widget>[
                          Expanded(
                            child: GuidedChoiceChip(
                              chipKey: Key('share-theme-${t.code}'),
                              label: t.label,
                              selected: _cardTheme == t,
                              appearance: a,
                              onTap: () => setState(() => _cardTheme = t),
                            ),
                          ),
                          if (t != BrewShareCardTheme.values.last)
                            const SizedBox(width: 6),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'แสดงข้อมูลบนการ์ด',
                      style: guidedSans(
                        size: 11,
                        weight: FontWeight.w700,
                        color: a.textSub,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        _OptionChip(
                          chipKey: const Key('share-toggle-bean'),
                          label: 'เมล็ด',
                          selected: _showBean,
                          appearance: a,
                          onTap: () => setState(() => _showBean = !_showBean),
                        ),
                        _OptionChip(
                          chipKey: const Key('share-toggle-equipment'),
                          label: 'อุปกรณ์',
                          selected: _showEquipment,
                          appearance: a,
                          onTap: () =>
                              setState(() => _showEquipment = !_showEquipment),
                        ),
                        _OptionChip(
                          chipKey: const Key('share-toggle-steps'),
                          label: 'ขั้นตอนริน',
                          selected: _showSteps,
                          appearance: a,
                          onTap: () => setState(() => _showSteps = !_showSteps),
                        ),
                        _OptionChip(
                          chipKey: const Key('share-toggle-radar'),
                          label: 'เรดาร์รส',
                          selected: _showRadar,
                          appearance: a,
                          onTap: () => setState(() => _showRadar = !_showRadar),
                        ),
                        _OptionChip(
                          chipKey: const Key('share-toggle-notes'),
                          label: 'โน้ต',
                          selected: _showNotes,
                          appearance: a,
                          onTap: () => setState(() => _showNotes = !_showNotes),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: RepaintBoundary(
                    key: _cardKey,
                    child: BrewShareCardWidget(
                      entry: entry,
                      theme: _cardTheme,
                      showBean: _showBean,
                      showEquipment: _showEquipment,
                      showSteps: _showSteps,
                      showRadar: _showRadar,
                      showNotes: _showNotes,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: GuidedButton(
                      buttonKey: const Key('brew-share-save-jpg'),
                      label: 'บันทึก JPG',
                      appearance: a,
                      onTap: _exporting
                          ? null
                          : () => unawaited(_exportJpeg(share: false)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: GuidedButton(
                      buttonKey: const Key('brew-share-send-jpg'),
                      label: _exporting ? 'กำลังสร้างรูป…' : 'แชร์เป็นไฟล์ JPG',
                      appearance: a,
                      primary: true,
                      onTap: _exporting
                          ? null
                          : () => unawaited(_exportJpeg(share: true)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionChip extends StatelessWidget {
  const _OptionChip({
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
    return FilterChip(
      key: chipKey,
      label: Text(
        label,
        style: guidedSans(
          size: 11.5,
          weight: FontWeight.w600,
          color: selected ? Colors.white : appearance.textPrimary,
        ),
      ),
      selected: selected,
      selectedColor: appearance.accent,
      backgroundColor: appearance.buttonFill,
      checkmarkColor: Colors.white,
      side: BorderSide(
        color: selected ? appearance.accent : appearance.buttonBorder,
      ),
      onSelected: (_) => onTap(),
    );
  }
}

/// Shareable print/social-ready coffee recipe card (rendered to JPEG).
class BrewShareCardWidget extends StatelessWidget {
  const BrewShareCardWidget({
    super.key,
    required this.entry,
    this.theme = BrewShareCardTheme.warmCream,
    this.showBean = true,
    this.showEquipment = true,
    this.showSteps = true,
    this.showRadar = true,
    this.showNotes = true,
  });

  final GuidedBrewEntry entry;
  final BrewShareCardTheme theme;
  final bool showBean;
  final bool showEquipment;
  final bool showSteps;
  final bool showRadar;
  final bool showNotes;

  @override
  Widget build(BuildContext context) {
    final _CardPalette p = _CardPalette.of(theme);
    final BrewMethod method = entry.brewMethod;
    final BrewBeanInfo? bean = entry.bean;
    final BrewEquipment? eq = entry.equipment;
    final FlavorProfile? flavor = entry.flavor;
    final bool hasBean = showBean && bean != null && bean.isNotEmpty;
    final bool hasEq = showEquipment && eq != null && eq.isNotEmpty;
    final bool hasSteps = showSteps && entry.steps.isNotEmpty;
    final bool hasRadar = showRadar && flavor != null && flavor.hasAny;
    final bool hasNotes =
        showNotes && (entry.note.isNotEmpty || entry.taste != null);

    return Container(
      key: const Key('brew-share-card-surface'),
      width: 360,
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.border, width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: <Widget>[
          // Subtle oversized brewer watermark in the background corner.
          Positioned(
            right: -30,
            top: 8,
            child: IgnorePointer(
              child: BrewMethodIcon(
                method: method,
                size: 138,
                color: p.watermark,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                // Top brand + date bar.
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: p.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: p.accent.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Text(
                        'DROPA',
                        style: BrewV3Typography.sans(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          color: p.accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      entry.isBluetooth
                          ? 'ตาชั่งบลูทูธ'
                          : (entry.noScale ? 'ค่าประมาณ' : 'ตาชั่งธรรมดา'),
                      style: BrewV3Typography.sans(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: p.subInk,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      entry.dateLabel,
                      style: BrewV3Typography.sans(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: p.subInk,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // Header: brewer icon + method/recipe name + 1–10 score badge.
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: p.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.border, width: 1.2),
                      ),
                      child: Center(
                        child: BrewMethodIcon(
                          method: method,
                          size: 38,
                          color: p.ink,
                          accentColor: p.accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            method.label,
                            style: BrewV3Typography.sans(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: p.ink,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            entry.recipeName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: BrewV3Typography.sans(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: p.subInk,
                              height: 1.25,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (entry.rating != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: p.accent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(
                              Icons.star_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              '${entry.rating}/10',
                              style: BrewV3Typography.sans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                // Brew specs grid.
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          _StatCell(
                            icon: Icons.grain_rounded,
                            label: 'ผงกาแฟ',
                            value: entry.noScale
                                ? '${formatDripGrams(entry.doseGrams)} g (${guidedSpoonsText(entry.doseGrams, entry.gramsPerSpoon)})'
                                : '${formatDripGrams(entry.doseGrams)} g',
                            p: p,
                          ),
                          _StatCell(
                            icon: Icons.water_drop_outlined,
                            label: 'น้ำรวม',
                            value: entry.noScale
                                ? '${entry.totalWaterGrams} g (${guidedMarksText(entry.totalWaterGrams.toDouble(), entry.mlPerMark)})'
                                : '${entry.totalWaterGrams} g',
                            p: p,
                          ),
                          _StatCell(
                            icon: Icons.thermostat_rounded,
                            label: 'อุณหภูมิ',
                            value: (entry.tempC != null && entry.tempC!.isNotEmpty)
                                ? (entry.tempC!.contains('°')
                                      ? entry.tempC!
                                      : '${entry.tempC} °C')
                                : '—',
                            p: p,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          _StatCell(
                            icon: Icons.timer_outlined,
                            label: 'เวลาชง',
                            value: formatDripClock(entry.elapsedSeconds),
                            p: p,
                          ),
                          _StatCell(
                            icon: Icons.percent_rounded,
                            label: 'อัตราส่วน',
                            value: entry.ratioText,
                            p: p,
                          ),
                          _StatCell(
                            icon: Icons.local_cafe_outlined,
                            label: entry.finalWeightGrams != null
                                ? 'สกัดได้'
                                : 'ความเร็ว',
                            value: entry.finalWeightGrams != null
                                ? '${formatDripGrams(entry.finalWeightGrams!)} g'
                                : (entry.elapsedSeconds > 0
                                      ? '${(entry.totalWaterGrams / entry.elapsedSeconds).toStringAsFixed(1)} g/s'
                                      : '—'),
                            p: p,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Bean info card.
                if (hasBean) ...<Widget>[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: p.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'เมล็ดกาแฟ',
                          style: BrewV3Typography.sans(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                            color: p.accent,
                          ),
                        ),
                        if (bean.name.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 2),
                          Text(
                            bean.name,
                            style: BrewV3Typography.sans(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: p.ink,
                            ),
                          ),
                        ],
                        if (bean.roastery.isNotEmpty)
                          Text(
                            bean.roastery,
                            style: BrewV3Typography.sans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: p.subInk,
                            ),
                          ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: <Widget>[
                            if (bean.originSummary.isNotEmpty)
                              _CardTag(bean.originSummary, p),
                            if (bean.process.isNotEmpty)
                              _CardTag(bean.process, p),
                            if (bean.roastLevel != null)
                              _CardTag(bean.roastLevel!.label, p),
                            if (bean.varietal.isNotEmpty)
                              _CardTag(bean.varietal, p),
                            if (bean.roastDate.isNotEmpty)
                              _CardTag('คั่ว ${bean.roastDate}', p),
                            if (bean.pricePerGramText != null)
                              _CardTag(bean.pricePerGramText!, p),
                            if (bean.cuppingScore != null)
                              _CardTag(
                                'Cup ${formatDripGrams(bean.cuppingScore!)}',
                                p,
                              ),
                          ],
                        ),
                        if (bean.flavorNotes.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 6),
                          Text(
                            'Taste notes: ${bean.flavorNotes}',
                            style: BrewV3Typography.sans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: p.ink,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                // Equipment & grind setting.
                if (hasEq) ...<Widget>[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: p.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'อุปกรณ์ & เบอร์บด',
                          style: BrewV3Typography.sans(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                            color: p.accent,
                          ),
                        ),
                        const SizedBox(height: 4),
                        if (eq.grinderSummary.isNotEmpty)
                          _InfoLine(
                            Icons.settings_rounded,
                            eq.grinderSummary,
                            p,
                          ),
                        if (eq.kettle.isNotEmpty)
                          _InfoLine(Icons.coffee_maker_outlined, eq.kettle, p),
                        if (eq.filterPaper.isNotEmpty)
                          _InfoLine(
                            Icons.filter_alt_outlined,
                            'กระดาษกรอง: ${eq.filterPaper}',
                            p,
                          ),
                      ],
                    ),
                  ),
                ],
                // Pour steps timeline (actionable recipe for friends).
                if (hasSteps) ...<Widget>[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: p.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'ขั้นตอนการริน (${entry.steps.length} ขั้น)',
                          style: BrewV3Typography.sans(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                            color: p.accent,
                          ),
                        ),
                        const SizedBox(height: 6),
                        for (final GuidedStepLog step in entry.steps)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                SizedBox(
                                  width: 40,
                                  child: Text(
                                    step.atSec != null
                                        ? formatDripClock(step.atSec!)
                                        : '#${step.index + 1}',
                                    style: BrewV3Typography.mono(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: p.accent,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 46,
                                  child: Text(
                                    '${step.targetGrams} g',
                                    style: BrewV3Typography.sans(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: p.ink,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    step.action,
                                    style: BrewV3Typography.sans(
                                      fontSize: 10.5,
                                      color: p.subInk,
                                      height: 1.25,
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
                // Flavor profile radar + tasting notes side-by-side / stacked.
                if (hasRadar || hasNotes) ...<Widget>[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: p.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        if (hasRadar) ...<Widget>[
                          Text(
                            'โปรไฟล์รสชาติ',
                            style: BrewV3Typography.sans(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: p.accent,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Center(
                            child: FlavorRadarChart(
                              profile: flavor,
                              size: 186,
                              fillColor: p.radarFill,
                              strokeColor: p.accent,
                              gridColor: p.radarGrid,
                              labelColor: p.ink,
                            ),
                          ),
                        ],
                        if (hasNotes) ...<Widget>[
                          if (hasRadar) Divider(height: 14, color: p.border),
                          if (entry.taste != null)
                            Text(
                              'สรุปรส: ${entry.tasteLabel}',
                              style: BrewV3Typography.sans(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: p.ink,
                              ),
                            ),
                          if (entry.note.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 3),
                            Text(
                              entry.note,
                              style: BrewV3Typography.sans(
                                fontSize: 11,
                                color: p.subInk,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'ชงด้วย DROPA · Smart Drip Companion',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: BrewV3Typography.sans(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: p.subInk.withValues(alpha: 0.78),
                        ),
                      ),
                    ),
                    if (entry.noScale) ...<Widget>[
                      const SizedBox(width: 8),
                      Text(
                        kGuidedApproxLabel,
                        maxLines: 1,
                        style: BrewV3Typography.sans(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: p.accent,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({
    required this.icon,
    required this.label,
    required this.value,
    required this.p,
  });

  final IconData icon;
  final String label;
  final String value;
  final _CardPalette p;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(right: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, size: 13, color: p.accent),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    maxLines: 1,
                    style: BrewV3Typography.sans(
                      fontSize: 9.2,
                      color: p.subInk,
                      height: 1.1,
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: BrewV3Typography.sans(
                      fontSize: 11.2,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardTag extends StatelessWidget {
  const _CardTag(this.text, this.p);

  final String text;
  final _CardPalette p;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.border),
      ),
      child: Text(
        text,
        style: BrewV3Typography.sans(
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
          color: p.subInk,
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine(this.icon, this.text, this.p);

  final IconData icon;
  final String text;
  final _CardPalette p;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 12.5, color: p.subInk),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: BrewV3Typography.sans(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: p.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
