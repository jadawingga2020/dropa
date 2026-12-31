import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../guided/guided_brew_engine.dart';
import '../guided/guided_log.dart';
import '../journal/brew_card_exporter.dart';
import '../journal/brew_journal_models.dart';
import '../recipes/drip_recipe.dart';
import 'brew_journal_editor_sheet.dart';
import 'brew_method_icons.dart';
import 'brew_share_card_page.dart';
import 'brew_v3_appearance.dart';
import 'brew_v3_themes.dart';
import 'flavor_radar_chart.dart';
import 'guided_widgets.dart';

enum _LogFilter {
  all('all', 'ทั้งหมด'),
  bluetooth('bluetooth', 'บลูทูธ'),
  scale('scale', 'มีตาชั่ง'),
  noScale('noscale', 'ค่าประมาณ'),
  topRated('top', '8+ ★');

  const _LogFilter(this.code, this.label);

  final String code;
  final String label;
}

/// Unified on-device coffee journal (guided, no-scale & real Bluetooth brews):
/// search/filter, handcrafted brewer icons, 1–10 ratings, bean & equipment
/// cards, 5-axis flavor radar chart, edit details, "ชงซ้ำ", delete and high-res
/// **JPG share card** export for friends.
class GuidedLogbookPage extends StatefulWidget {
  const GuidedLogbookPage({
    super.key,
    required this.background,
    required this.store,
    this.exportStore,
  });

  final BrewBackgroundSelection background;
  final GuidedStore store;
  final BrewCardExportStore? exportStore;

  @override
  State<GuidedLogbookPage> createState() => _GuidedLogbookPageState();
}

class _GuidedLogbookPageState extends State<GuidedLogbookPage> {
  bool _loading = true;
  bool _failed = false;
  List<GuidedBrewEntry> _entries = <GuidedBrewEntry>[];
  GuidedBrewEntry? _detail;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  _LogFilter _filter = _LogFilter.all;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final List<GuidedBrewEntry> entries = await widget.store.loadEntries();
      if (!mounted) {
        return;
      }
      setState(() {
        _entries = entries;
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

  void _back() {
    if (_detail != null) {
      setState(() => _detail = null);
      return;
    }
    final NavigatorState? navigator = Navigator.maybeOf(context);
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
    }
  }

  void _brewAgain(GuidedBrewEntry entry) {
    Navigator.of(context).pop(GuidedBrewAgainRequest.fromEntry(entry));
  }

  Future<void> _openShareCard(GuidedBrewEntry entry) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => BrewShareCardPage(
          entry: entry,
          background: widget.background,
          exportStore: widget.exportStore,
        ),
      ),
    );
  }

  Future<void> _editEntry(GuidedBrewEntry entry) async {
    final BrewV3Appearance appearance = BrewV3Appearance.of(widget.background);
    final BrewJournalEditorResult? res =
        await showModalBottomSheet<BrewJournalEditorResult>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (BuildContext sheetContext) =>
              BrewJournalEditorSheet.fromEntry(
                entry: entry,
                appearance: appearance,
              ),
        );
    if (!mounted || res == null) {
      return;
    }
    final GuidedBrewEntry updated = entry.copyWith(
      brewMethodId: res.brewMethod.id,
      rating: res.rating,
      clearRating: res.rating == null,
      taste: res.taste,
      clearTaste: res.taste == null,
      flavor: res.flavor.hasAny ? res.flavor : null,
      equipment: res.equipment.isNotEmpty ? res.equipment : null,
      bean: res.bean.isNotEmpty ? res.bean : null,
      note: res.note,
    );
    final List<GuidedBrewEntry> next = <GuidedBrewEntry>[
      for (final GuidedBrewEntry e in _entries)
        if (e.id == entry.id) updated else e,
    ];
    try {
      await widget.store.saveEntries(next);
      if (res.equipment.isNotEmpty) {
        final GuidedSettings settings = await widget.store.loadSettings();
        await widget.store.saveSettings(
          settings.copyWith(
            lastEquipment: res.equipment,
            lastBrewMethodId: res.brewMethod.id,
          ),
        );
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _entries = next;
        _detail = updated;
      });
      if (res.shareAfterSave) {
        await _openShareCard(updated);
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('บันทึกการแก้ไขไม่สำเร็จ ลองอีกครั้ง')),
      );
    }
  }

  Future<void> _confirmDelete(GuidedBrewEntry entry) async {
    final BrewV3Appearance appearance = BrewV3Appearance.of(widget.background);
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: appearance.sheetSurface,
        title: Text(
          'ลบรายการนี้?',
          style: guidedSans(
            size: 17,
            weight: FontWeight.w700,
            color: appearance.sheetText,
          ),
        ),
        content: Text(
          '${entry.dateLabel} · ${entry.recipeName} '
          '${formatDripGrams(entry.doseGrams)} g',
          style: guidedSans(size: 13, color: appearance.sheetSubText),
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('guided-log-delete-cancel'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'ยกเลิก',
              style: guidedSans(
                size: 13.5,
                weight: FontWeight.w600,
                color: appearance.sheetText,
              ),
            ),
          ),
          TextButton(
            key: const Key('guided-log-delete-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'ลบ',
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
    if (confirmed != true || !mounted) {
      return;
    }
    final List<GuidedBrewEntry> previous = _entries;
    final List<GuidedBrewEntry> next = previous
        .where((GuidedBrewEntry e) => e.id != entry.id)
        .toList();
    try {
      await widget.store.saveEntries(next);
      if (!mounted) {
        return;
      }
      setState(() {
        _entries = next;
        _detail = null;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _entries = previous;
        _detail = null;
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('ลบรายการไม่สำเร็จ ลองอีกครั้ง')),
      );
    }
  }

  List<GuidedBrewEntry> _filteredEntries() {
    final String q = _searchQuery.trim().toLowerCase();
    return _entries.reversed.where((GuidedBrewEntry e) {
      final bool modeOk = switch (_filter) {
        _LogFilter.all => true,
        _LogFilter.bluetooth => e.isBluetooth,
        _LogFilter.scale => !e.noScale && !e.isBluetooth,
        _LogFilter.noScale => e.noScale,
        _LogFilter.topRated => (e.rating ?? 0) >= 8,
      };
      if (!modeOk) {
        return false;
      }
      if (q.isEmpty) {
        return true;
      }
      return e.recipeName.toLowerCase().contains(q) ||
          e.note.toLowerCase().contains(q) ||
          e.tasteLabel.toLowerCase().contains(q) ||
          e.brewMethod.label.toLowerCase().contains(q) ||
          (e.bean?.name.toLowerCase().contains(q) ?? false) ||
          (e.bean?.roastery.toLowerCase().contains(q) ?? false) ||
          (e.bean?.origin.toLowerCase().contains(q) ?? false) ||
          (e.equipment?.grinder.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final BrewV3Appearance appearance = BrewV3Appearance.of(widget.background);
    final GuidedBrewEntry? detail = _detail;
    return GuidedPageFrame(
      key: const Key('guided-logbook-page'),
      background: widget.background,
      title: detail != null ? 'รายละเอียดบันทึก' : 'สมุดบันทึกการชง',
      titleKey: const Key('guided-logbook-title'),
      backKey: const Key('guided-logbook-back-button'),
      onBack: _back,
      trailing: detail == null
          ? null
          : IconButton(
              key: const Key('guided-log-detail-share-icon'),
              tooltip: 'แชร์การ์ด JPG',
              icon: Icon(Icons.ios_share_rounded, color: appearance.accent),
              onPressed: () => unawaited(_openShareCard(detail)),
            ),
      child: _buildBody(appearance, detail),
    );
  }

  Widget _buildBody(BrewV3Appearance appearance, GuidedBrewEntry? detail) {
    if (_loading) {
      return Center(
        key: const Key('guided-logbook-loading'),
        child: SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(
            strokeWidth: 2.6,
            color: appearance.accent,
          ),
        ),
      );
    }
    if (_failed) {
      return Center(
        key: const Key('guided-logbook-error'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'โหลดสมุดบันทึกไม่สำเร็จ',
              style: guidedSans(
                size: 15,
                weight: FontWeight.w700,
                color: appearance.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            GuidedButton(
              buttonKey: const Key('guided-logbook-retry'),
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
      );
    }
    if (detail != null) {
      return _buildDetail(appearance, detail);
    }
    return _buildList(appearance);
  }

  Widget _buildList(BrewV3Appearance appearance) {
    if (_entries.isEmpty) {
      return Center(
        key: const Key('guided-log-empty'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'ยังไม่มีบันทึก',
                style: guidedSans(
                  size: 16,
                  weight: FontWeight.w700,
                  color: appearance.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'ชงครบตามโหมดนำดริปแล้วบันทึก รายการจะเก็บไว้ในเครื่องนี้',
                textAlign: TextAlign.center,
                style: guidedSans(
                  size: 12,
                  color: appearance.textSub,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final List<GuidedBrewEntry> filtered = _filteredEntries();
    return ListView(
      key: const Key('guided-log-list'),
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 28),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
          child: Text(
            'บันทึกในเครื่องนี้ · ${_entries.length} รายการ · แตะเพื่อดูรายละเอียด / แชร์ JPG',
            style: guidedSans(
              size: 11.5,
              color: appearance.textSub,
              height: 1.35,
            ),
          ),
        ),
        TextField(
          key: const Key('guided-log-search'),
          controller: _searchCtrl,
          onChanged: (String v) => setState(() => _searchQuery = v),
          style: guidedSans(size: 13, color: appearance.textPrimary),
          decoration: InputDecoration(
            isDense: true,
            prefixIcon: Icon(
              Icons.search_rounded,
              size: 18,
              color: appearance.textSub,
            ),
            suffixIcon: _searchQuery.isEmpty
                ? null
                : IconButton(
                    key: const Key('guided-log-search-clear'),
                    tooltip: 'ล้างคำค้นหา',
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: appearance.textSub,
                    ),
                    onPressed: () => setState(() {
                      _searchCtrl.clear();
                      _searchQuery = '';
                    }),
                  ),
            hintText: 'ค้นหาสูตร เมล็ด โรงคั่ว เครื่องบด หรือโน้ต',
            hintStyle: guidedSans(
              size: 12,
              color: appearance.textSub.withValues(alpha: 0.78),
            ),
            filled: true,
            fillColor: appearance.chartCard,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: appearance.chartBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: appearance.chartBorder),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              for (final _LogFilter f in _LogFilter.values) ...<Widget>[
                ChoiceChip(
                  key: Key('guided-log-filter-${f.code}'),
                  label: Text(
                    f.label,
                    style: guidedSans(
                      size: 11.5,
                      weight: FontWeight.w600,
                      color: _filter == f
                          ? Colors.white
                          : appearance.textPrimary,
                    ),
                  ),
                  selected: _filter == f,
                  selectedColor: appearance.accent,
                  backgroundColor: appearance.chartCard,
                  side: BorderSide(
                    color: _filter == f
                        ? appearance.accent
                        : appearance.chartBorder,
                  ),
                  onSelected: (_) => setState(() => _filter = f),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'ไม่พบรายการที่ตรงกับคำค้นหา',
                  textAlign: TextAlign.center,
                  style: guidedSans(size: 13, color: appearance.textSub),
                ),
                const SizedBox(height: 8),
                TextButton(
                  key: const Key('guided-log-clear-filter'),
                  onPressed: () => setState(() {
                    _searchCtrl.clear();
                    _searchQuery = '';
                    _filter = _LogFilter.all;
                  }),
                  child: Text(
                    'ล้างตัวกรอง',
                    style: guidedSans(
                      size: 12.5,
                      weight: FontWeight.w700,
                      color: appearance.accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        for (int i = 0; i < filtered.length; i++)
          _JournalEntryCard(
            index: i,
            entry: filtered[i],
            appearance: appearance,
            onTap: () => setState(() => _detail = filtered[i]),
          ),
      ],
    );
  }

  Widget _buildDetail(BrewV3Appearance appearance, GuidedBrewEntry entry) {
    final Color ink = guidedActionInk(appearance);
    final BrewBeanInfo? bean = entry.bean;
    final BrewEquipment? eq = entry.equipment;
    final FlavorProfile? flavor = entry.flavor;
    return ListView(
      key: const Key('guided-log-detail'),
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 28),
      children: <Widget>[
        GuidedCard(
          appearance: appearance,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: appearance.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: appearance.accent.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Center(
                      child: BrewMethodIcon(
                        method: entry.brewMethod,
                        size: 32,
                        color: appearance.textPrimary,
                        accentColor: appearance.accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          entry.recipeName,
                          key: const Key('guided-log-detail-name'),
                          style: guidedSans(
                            size: 17,
                            weight: FontWeight.w700,
                            color: appearance.textPrimary,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${entry.brewMethod.label} · ${entry.dateLabel}',
                          style: guidedSans(
                            size: 11.5,
                            weight: FontWeight.w600,
                            color: appearance.textSub,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (entry.rating != null)
                    Container(
                      key: const Key('guided-log-detail-rating'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: appearance.accent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '★ ${entry.rating}/10',
                        style: guidedSans(
                          size: 11.5,
                          weight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    )
                  else if (entry.noScale)
                    GuidedBadge(
                      label: kGuidedApproxLabel,
                      appearance: appearance,
                      emphasized: true,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'ผง ${formatDripGrams(entry.doseGrams)} g → น้ำ '
                '${entry.totalWaterGrams} g · ใช้เวลา '
                '${formatDripClock(entry.elapsedSeconds)} · '
                '${entry.isBluetooth ? 'ตาชั่งบลูทูธ' : (entry.noScale ? 'โหมดตวงช้อน/ขีด ($kGuidedApproxLabel)' : 'โหมดมีตาชั่ง')}',
                key: const Key('guided-log-detail-summary'),
                style: guidedSans(
                  size: 12.5,
                  weight: FontWeight.w600,
                  color: appearance.textPrimary,
                  height: 1.4,
                ),
              ),
              if (entry.noScale) ...<Widget>[
                const SizedBox(height: 5),
                Text(
                  'ผง ${formatDripGrams(entry.doseGrams)} g '
                  '${guidedSpoonsText(entry.doseGrams, entry.gramsPerSpoon)} '
                  '(1 ช้อน = ${formatDripGrams(entry.gramsPerSpoon)} g) · '
                  'น้ำ ${entry.totalWaterGrams} g '
                  '${guidedMarksText(entry.totalWaterGrams.toDouble(), entry.mlPerMark)} '
                  '(1 ขีด = ${formatDripGrams(entry.mlPerMark)} มล.) · $kGuidedApproxLabel',
                  key: const Key('guided-log-detail-approx'),
                  style: guidedSans(
                    size: 11,
                    weight: FontWeight.w600,
                    color: ink,
                    height: 1.4,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (bean != null && bean.isNotEmpty)
          GuidedCard(
            key: const Key('guided-log-detail-bean-card'),
            appearance: appearance,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'ข้อมูลเมล็ดกาแฟ',
                  style: guidedSans(
                    size: 10.5,
                    weight: FontWeight.w700,
                    color: ink,
                  ),
                ),
                if (bean.name.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    bean.name,
                    style: guidedSans(
                      size: 15,
                      weight: FontWeight.w700,
                      color: appearance.textPrimary,
                    ),
                  ),
                ],
                if (bean.roastery.isNotEmpty)
                  Text(
                    bean.roastery,
                    style: guidedSans(size: 12, color: appearance.textSub),
                  ),
                if (bean.originSummary.isNotEmpty ||
                    bean.process.isNotEmpty ||
                    bean.roastLevel != null ||
                    bean.pricePerGramText != null) ...<Widget>[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: <Widget>[
                      if (bean.originSummary.isNotEmpty)
                        GuidedBadge(
                          label: bean.originSummary,
                          appearance: appearance,
                        ),
                      if (bean.process.isNotEmpty)
                        GuidedBadge(
                          label: bean.process,
                          appearance: appearance,
                        ),
                      if (bean.roastLevel != null)
                        GuidedBadge(
                          label: bean.roastLevel!.label,
                          appearance: appearance,
                        ),
                      if (bean.varietal.isNotEmpty)
                        GuidedBadge(
                          label: bean.varietal,
                          appearance: appearance,
                        ),
                      if (bean.pricePerGramText != null)
                        GuidedBadge(
                          label: bean.pricePerGramText!,
                          appearance: appearance,
                        ),
                    ],
                  ),
                ],
                if (bean.flavorNotes.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    'Taste notes: ${bean.flavorNotes}',
                    style: guidedSans(
                      size: 12,
                      weight: FontWeight.w600,
                      color: appearance.textPrimary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        if (eq != null && eq.isNotEmpty)
          GuidedCard(
            key: const Key('guided-log-detail-equipment-card'),
            appearance: appearance,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'อุปกรณ์ & เบอร์บด',
                  style: guidedSans(
                    size: 10.5,
                    weight: FontWeight.w700,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 4),
                if (eq.grinderSummary.isNotEmpty)
                  Text(
                    'เครื่องบด: ${eq.grinderSummary}',
                    style: guidedSans(
                      size: 12.5,
                      weight: FontWeight.w600,
                      color: appearance.textPrimary,
                    ),
                  ),
                if (eq.kettle.isNotEmpty)
                  Text(
                    'กาต้มน้ำ: ${eq.kettle}',
                    style: guidedSans(size: 12, color: appearance.textSub),
                  ),
                if (eq.filterPaper.isNotEmpty)
                  Text(
                    'กระดาษกรอง: ${eq.filterPaper}',
                    style: guidedSans(size: 12, color: appearance.textSub),
                  ),
              ],
            ),
          ),
        if (entry.brewGear != null)
          GuidedCard(
            key: const Key('guided-log-detail-gear-card'),
            appearance: appearance,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'ชุดดริปเปอร์และเหยือกดริปกาแฟ',
                  style: guidedSans(
                    size: 10.5,
                    weight: FontWeight.w700,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  entry.brewGear!.shortSummary,
                  style: guidedSans(
                    size: 13,
                    weight: FontWeight.w700,
                    color: appearance.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  entry.brewGear!.detailSummary,
                  style: guidedSans(
                    size: 11.5,
                    color: appearance.textSub,
                    height: 1.32,
                  ),
                ),
              ],
            ),
          ),
        GuidedCard(
          key: const Key('guided-log-detail-taste-card'),
          appearance: appearance,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (flavor != null && flavor.hasAny) ...<Widget>[
                Text(
                  'โปรไฟล์รสชาติ (เรดาร์ 5 แกน)',
                  style: guidedSans(
                    size: 10.5,
                    weight: FontWeight.w700,
                    color: ink,
                  ),
                ),
                Center(
                  child: FlavorRadarChart(
                    profile: flavor,
                    size: 196,
                    fillColor: appearance.accent.withValues(alpha: 0.28),
                    strokeColor: appearance.accent,
                    gridColor: appearance.textSub.withValues(alpha: 0.24),
                    labelColor: appearance.textPrimary,
                  ),
                ),
                Divider(height: 16, color: appearance.chartBorder),
              ],
              Text(
                'รสชาติ',
                style: guidedSans(
                  size: 10.5,
                  weight: FontWeight.w700,
                  color: appearance.textSub,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                entry.tasteLabel,
                key: const Key('guided-log-detail-taste'),
                style: guidedSans(
                  size: 15,
                  weight: FontWeight.w700,
                  color: appearance.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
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
                entry.adviceText,
                key: const Key('guided-log-detail-advice'),
                style: guidedSans(
                  size: 13,
                  weight: FontWeight.w600,
                  color: entry.taste != null ? ink : appearance.textSub,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'โน้ต',
                style: guidedSans(
                  size: 10.5,
                  weight: FontWeight.w700,
                  color: appearance.textSub,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                entry.note.isEmpty ? '—' : entry.note,
                key: const Key('guided-log-detail-note'),
                style: guidedSans(
                  size: 12.5,
                  color: appearance.textPrimary,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        if (entry.steps.isNotEmpty)
          GuidedCard(
            key: const Key('guided-log-detail-steps-card'),
            appearance: appearance,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'ผลแต่ละขั้น (เป้าสะสม)',
                  style: guidedSans(
                    size: 10.5,
                    weight: FontWeight.w700,
                    color: appearance.textSub,
                  ),
                ),
                const SizedBox(height: 6),
                for (final GuidedStepLog step in entry.steps)
                  Padding(
                    key: Key('guided-log-step-${step.index}'),
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        SizedBox(
                          width: 46,
                          child: Text(
                            'ขั้น ${step.index + 1}',
                            style: guidedSans(
                              size: 11,
                              weight: FontWeight.w700,
                              color: appearance.textSub,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 48,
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
                          step.outcome?.label ?? 'ไม่ได้ระบุ',
                          style: guidedSans(
                            size: 11,
                            weight: step.outcome != null
                                ? FontWeight.w700
                                : FontWeight.w400,
                            color: step.outcome != null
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
        GuidedButton(
          buttonKey: const Key('guided-log-share-jpg'),
          label: 'แชร์เป็นการ์ด JPG',
          appearance: appearance,
          primary: true,
          height: 52,
          onTap: () => unawaited(_openShareCard(entry)),
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Expanded(
              child: GuidedButton(
                buttonKey: const Key('guided-log-edit'),
                label: 'แก้ไขรายละเอียด',
                appearance: appearance,
                onTap: () => unawaited(_editEntry(entry)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: GuidedButton(
                buttonKey: const Key('guided-log-again'),
                label: 'ชงซ้ำ',
                appearance: appearance,
                onTap: () => _brewAgain(entry),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        GuidedButton(
          buttonKey: const Key('guided-log-delete'),
          label: 'ลบรายการนี้',
          appearance: appearance,
          onTap: () => unawaited(_confirmDelete(entry)),
        ),
      ],
    );
  }
}

class _JournalEntryCard extends StatelessWidget {
  const _JournalEntryCard({
    required this.index,
    required this.entry,
    required this.appearance,
    required this.onTap,
  });

  final int index;
  final GuidedBrewEntry entry;
  final BrewV3Appearance appearance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String badgeText = entry.isBluetooth
        ? 'บลูทูธ'
        : (entry.noScale ? kGuidedApproxLabel : 'มีตาชั่ง');
    return GuidedCard(
      key: Key('guided-log-entry-$index'),
      appearance: appearance,
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('guided-log-entry-tap-$index'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: appearance.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: appearance.accent.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Center(
                    child: BrewMethodIcon(
                      method: entry.brewMethod,
                      size: 28,
                      color: appearance.textPrimary,
                      accentColor: appearance.accent,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              entry.dateLabel,
                              style: guidedSans(
                                size: 11,
                                weight: FontWeight.w600,
                                color: appearance.textSub,
                              ),
                            ),
                          ),
                          if (entry.rating != null) ...<Widget>[
                            Text(
                              '★ ${entry.rating}/10',
                              style: guidedSans(
                                size: 11,
                                weight: FontWeight.w700,
                                color: appearance.accent,
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          if (entry.noScale)
                            GuidedBadge(
                              label: badgeText,
                              appearance: appearance,
                            )
                          else
                            Text(
                              badgeText,
                              style: guidedSans(
                                size: 10.5,
                                weight: FontWeight.w600,
                                color: entry.isBluetooth
                                    ? appearance.targetGreen
                                    : appearance.textSub,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${entry.recipeName} · '
                        '${formatDripGrams(entry.doseGrams)} g · '
                        '${entry.tasteLabel}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: guidedSans(
                          size: 13.8,
                          weight: FontWeight.w700,
                          color: appearance.textPrimary,
                          height: 1.28,
                        ),
                      ),
                      if (entry.bean?.name.isNotEmpty == true)
                        Text(
                          '${entry.bean!.name}'
                          '${entry.bean!.roastery.isNotEmpty ? ' · ${entry.bean!.roastery}' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: guidedSans(
                            size: 11.2,
                            weight: FontWeight.w600,
                            color: appearance.accent,
                          ),
                        ),
                      if (entry.brewGear != null)
                        Text(
                          'ชุดชง: ${entry.brewGear!.shortSummary}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: guidedSans(
                            size: 10.5,
                            weight: FontWeight.w600,
                            color: appearance.targetGreen,
                          ),
                        ),
                      const SizedBox(height: 2),
                      Text(
                        'น้ำ ${entry.totalWaterGrams} g · '
                        'ใช้เวลา ${formatDripClock(entry.elapsedSeconds)}'
                        '${entry.note.isEmpty ? '' : ' · ${entry.note}'}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: guidedSans(
                          size: 11.2,
                          color: appearance.textSub,
                          height: 1.32,
                        ),
                      ),
                    ],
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
