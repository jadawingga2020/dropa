import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../guided/guided_brew_engine.dart';
import '../guided/guided_log.dart';
import '../recipes/drip_recipe.dart';
import 'brew_v3_appearance.dart';
import 'brew_v3_themes.dart';
import 'guided_widgets.dart';

/// On-device logbook for guided brews: list saved entries, view the detail
/// (taste, one-at-a-time advice, note, per-step results), delete an entry and
/// "ชงซ้ำ" (returns the recipe id + dose + mode to the guided home so the same
/// setup is pre-filled and ready to start).
class GuidedLogbookPage extends StatefulWidget {
  const GuidedLogbookPage({
    super.key,
    required this.background,
    required this.store,
  });

  final BrewBackgroundSelection background;
  final GuidedStore store;

  @override
  State<GuidedLogbookPage> createState() => _GuidedLogbookPageState();
}

class _GuidedLogbookPageState extends State<GuidedLogbookPage> {
  bool _loading = true;
  bool _failed = false;
  List<GuidedBrewEntry> _entries = <GuidedBrewEntry>[];
  GuidedBrewEntry? _detail;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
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

  @override
  Widget build(BuildContext context) {
    final BrewV3Appearance appearance = BrewV3Appearance.of(widget.background);
    final GuidedBrewEntry? detail = _detail;
    return GuidedPageFrame(
      key: const Key('guided-logbook-page'),
      background: widget.background,
      title: detail != null ? 'รายละเอียดบันทึก' : 'สมุดบันทึก',
      titleKey: const Key('guided-logbook-title'),
      backKey: const Key('guided-logbook-back-button'),
      onBack: _back,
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
    final List<GuidedBrewEntry> newestFirst = _entries.reversed.toList();
    if (newestFirst.isEmpty) {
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
    return ListView(
      key: const Key('guided-log-list'),
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 28),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
          child: Text(
            'บันทึกในเครื่องนี้ · ${newestFirst.length} รายการ · แตะเพื่อดูรายละเอียด',
            style: guidedSans(
              size: 11.5,
              color: appearance.textSub,
              height: 1.35,
            ),
          ),
        ),
        for (int i = 0; i < newestFirst.length; i++)
          GuidedCard(
            key: Key('guided-log-entry-$i'),
            appearance: appearance,
            padding: const EdgeInsets.all(0),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: Key('guided-log-entry-tap-$i'),
                onTap: () => setState(() => _detail = newestFirst[i]),
                child: Padding(
                  padding: const EdgeInsets.all(13),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              newestFirst[i].dateLabel,
                              style: guidedSans(
                                size: 11,
                                weight: FontWeight.w600,
                                color: appearance.textSub,
                              ),
                            ),
                          ),
                          if (newestFirst[i].noScale)
                            GuidedBadge(
                              label: kGuidedApproxLabel,
                              appearance: appearance,
                            )
                          else
                            Text(
                              'มีตาชั่ง',
                              style: guidedSans(
                                size: 10.5,
                                weight: FontWeight.w600,
                                color: appearance.textSub,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${newestFirst[i].recipeName} · '
                        '${formatDripGrams(newestFirst[i].doseGrams)} g · '
                        '${newestFirst[i].tasteLabel}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: guidedSans(
                          size: 14,
                          weight: FontWeight.w700,
                          color: appearance.textPrimary,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'น้ำ ${newestFirst[i].totalWaterGrams} g · '
                        'ใช้เวลา ${formatDripClock(newestFirst[i].elapsedSeconds)}'
                        '${newestFirst[i].note.isEmpty ? '' : ' · ${newestFirst[i].note}'}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: guidedSans(
                          size: 11.5,
                          color: appearance.textSub,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildDetail(BrewV3Appearance appearance, GuidedBrewEntry entry) {
    final Color ink = guidedActionInk(appearance);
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
                  Expanded(
                    child: Text(
                      entry.recipeName,
                      key: const Key('guided-log-detail-name'),
                      style: guidedSans(
                        size: 17,
                        weight: FontWeight.w700,
                        color: appearance.textPrimary,
                        height: 1.25,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (entry.noScale)
                    GuidedBadge(
                      label: kGuidedApproxLabel,
                      appearance: appearance,
                      emphasized: true,
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                entry.dateLabel,
                style: guidedSans(
                  size: 11.5,
                  weight: FontWeight.w600,
                  color: appearance.textSub,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'ผง ${formatDripGrams(entry.doseGrams)} g → น้ำ '
                '${entry.totalWaterGrams} g · ใช้เวลา '
                '${formatDripClock(entry.elapsedSeconds)} · '
                '${entry.noScale ? 'โหมดตวงช้อน/ขีด ($kGuidedApproxLabel)' : 'โหมดมีตาชั่ง'}',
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
        GuidedCard(
          key: const Key('guided-log-detail-taste-card'),
          appearance: appearance,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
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
          buttonKey: const Key('guided-log-again'),
          label: 'ชงซ้ำ',
          appearance: appearance,
          primary: true,
          height: 52,
          onTap: () => _brewAgain(entry),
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
