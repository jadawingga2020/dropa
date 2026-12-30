import 'package:material_ui/material_ui.dart';

import '../guided/guided_brew_engine.dart';
import '../guided/guided_log.dart';
import '../journal/brew_journal_models.dart';
import '../recipes/drip_recipe.dart';
import 'brew_method_icons.dart';
import 'brew_v3_appearance.dart';
import 'brew_v3_tokens.dart';
import 'flavor_radar_chart.dart';
import 'guided_widgets.dart';

/// Result returned when saving the full coffee journal editor sheet.
class BrewJournalEditorResult {
  const BrewJournalEditorResult({
    required this.brewMethod,
    required this.rating,
    required this.taste,
    required this.flavor,
    required this.equipment,
    required this.bean,
    required this.note,
    required this.shareAfterSave,
  });

  final BrewMethod brewMethod;
  final int? rating;
  final GuidedTaste? taste;
  final FlavorProfile flavor;
  final BrewEquipment equipment;
  final BrewBeanInfo bean;
  final String note;
  final bool shareAfterSave;
}

/// Rich, cleanly sectioned editor for rating a brew, picking a brewer icon,
/// logging equipment/grind, coffee bean details, 5-axis flavor radar and note.
class BrewJournalEditorSheet extends StatefulWidget {
  const BrewJournalEditorSheet({
    super.key,
    required this.title,
    required this.subtitle,
    required this.appearance,
    required this.initialMethod,
    this.initialRating,
    this.initialTaste,
    this.initialFlavor,
    this.initialEquipment,
    this.initialBean,
    this.initialNote = '',
  });

  factory BrewJournalEditorSheet.fromEntry({
    Key? key,
    required GuidedBrewEntry entry,
    required BrewV3Appearance appearance,
  }) {
    return BrewJournalEditorSheet(
      key: key,
      title: 'แก้ไขบันทึกการชง',
      subtitle:
          '${entry.recipeName} · ${formatDripGrams(entry.doseGrams)} g · '
          '${entry.totalWaterGrams} g · ${formatDripClock(entry.elapsedSeconds)}',
      appearance: appearance,
      initialMethod: entry.brewMethod,
      initialRating: entry.rating,
      initialTaste: entry.taste,
      initialFlavor: entry.flavor,
      initialEquipment: entry.equipment,
      initialBean: entry.bean,
      initialNote: entry.note,
    );
  }

  final String title;
  final String subtitle;
  final BrewV3Appearance appearance;
  final BrewMethod initialMethod;
  final int? initialRating;
  final GuidedTaste? initialTaste;
  final FlavorProfile? initialFlavor;
  final BrewEquipment? initialEquipment;
  final BrewBeanInfo? initialBean;
  final String initialNote;

  @override
  State<BrewJournalEditorSheet> createState() => _BrewJournalEditorSheetState();
}

class _BrewJournalEditorSheetState extends State<BrewJournalEditorSheet> {
  late BrewMethod _method;
  int? _rating;
  GuidedTaste? _taste;
  late FlavorProfile _flavor;
  BrewRoastLevel? _roastLevel;

  late final TextEditingController _noteCtrl;
  late final TextEditingController _grinderCtrl;
  late final TextEditingController _grindSettingCtrl;
  late final TextEditingController _kettleCtrl;
  late final TextEditingController _filterCtrl;

  late final TextEditingController _beanNameCtrl;
  late final TextEditingController _roasteryCtrl;
  late final TextEditingController _originCtrl;
  late final TextEditingController _regionCtrl;
  late final TextEditingController _altitudeCtrl;
  late final TextEditingController _processCtrl;
  late final TextEditingController _varietalCtrl;
  late final TextEditingController _flavorNotesCtrl;
  late final TextEditingController _roastDateCtrl;
  late final TextEditingController _bagWeightCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _cuppingCtrl;

  @override
  void initState() {
    super.initState();
    _method = widget.initialMethod;
    _rating = widget.initialRating;
    _taste = widget.initialTaste;
    _flavor = widget.initialFlavor ?? const FlavorProfile();

    final BrewEquipment eq = widget.initialEquipment ?? const BrewEquipment();
    final BrewBeanInfo bean = widget.initialBean ?? const BrewBeanInfo();
    _roastLevel = bean.roastLevel;

    _noteCtrl = TextEditingController(text: widget.initialNote);
    _grinderCtrl = TextEditingController(text: eq.grinder);
    _grindSettingCtrl = TextEditingController(text: eq.grindSetting);
    _kettleCtrl = TextEditingController(text: eq.kettle);
    _filterCtrl = TextEditingController(text: eq.filterPaper);

    _beanNameCtrl = TextEditingController(text: bean.name);
    _roasteryCtrl = TextEditingController(text: bean.roastery);
    _originCtrl = TextEditingController(text: bean.origin);
    _regionCtrl = TextEditingController(text: bean.region);
    _altitudeCtrl = TextEditingController(text: bean.altitude);
    _processCtrl = TextEditingController(text: bean.process);
    _varietalCtrl = TextEditingController(text: bean.varietal);
    _flavorNotesCtrl = TextEditingController(text: bean.flavorNotes);
    _roastDateCtrl = TextEditingController(text: bean.roastDate);
    _bagWeightCtrl = TextEditingController(
      text: bean.bagWeightGrams == null
          ? ''
          : formatDripGrams(bean.bagWeightGrams!),
    );
    _priceCtrl = TextEditingController(
      text: bean.priceBaht == null ? '' : formatDripGrams(bean.priceBaht!),
    );
    _cuppingCtrl = TextEditingController(
      text: bean.cuppingScore == null
          ? ''
          : formatDripGrams(bean.cuppingScore!),
    );
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    _grinderCtrl.dispose();
    _grindSettingCtrl.dispose();
    _kettleCtrl.dispose();
    _filterCtrl.dispose();
    _beanNameCtrl.dispose();
    _roasteryCtrl.dispose();
    _originCtrl.dispose();
    _regionCtrl.dispose();
    _altitudeCtrl.dispose();
    _processCtrl.dispose();
    _varietalCtrl.dispose();
    _flavorNotesCtrl.dispose();
    _roastDateCtrl.dispose();
    _bagWeightCtrl.dispose();
    _priceCtrl.dispose();
    _cuppingCtrl.dispose();
    super.dispose();
  }

  double? _parsePositive(String text, {required double max}) {
    final double? v = double.tryParse(text.trim());
    if (v == null || !v.isFinite || v <= 0 || v > max) {
      return null;
    }
    return v;
  }

  Future<void> _pickMethod() async {
    final BrewMethod? picked = await showModalBottomSheet<BrewMethod>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) => BrewMethodPickerSheet(
        selected: _method,
        appearance: widget.appearance,
      ),
    );
    if (!mounted || picked == null) {
      return;
    }
    setState(() => _method = picked);
  }

  void _submit({required bool shareAfterSave}) {
    final BrewEquipment equipment = BrewEquipment(
      grinder: sanitizeJournalText(_grinderCtrl.text),
      grindSetting: sanitizeJournalText(_grindSettingCtrl.text),
      kettle: sanitizeJournalText(_kettleCtrl.text),
      filterPaper: sanitizeJournalText(_filterCtrl.text),
    );
    final BrewBeanInfo bean = BrewBeanInfo(
      name: sanitizeJournalText(_beanNameCtrl.text),
      roastery: sanitizeJournalText(_roasteryCtrl.text),
      origin: sanitizeJournalText(_originCtrl.text),
      region: sanitizeJournalText(_regionCtrl.text),
      altitude: sanitizeJournalText(_altitudeCtrl.text),
      process: sanitizeJournalText(_processCtrl.text),
      varietal: sanitizeJournalText(_varietalCtrl.text),
      roastLevel: _roastLevel,
      flavorNotes: sanitizeJournalText(_flavorNotesCtrl.text, maxLen: 160),
      roastDate: sanitizeJournalText(_roastDateCtrl.text, maxLen: 32),
      bagWeightGrams: _parsePositive(_bagWeightCtrl.text, max: 50000),
      priceBaht: _parsePositive(_priceCtrl.text, max: 1000000),
      cuppingScore: _parsePositive(_cuppingCtrl.text, max: 100),
    );
    Navigator.of(context).pop(
      BrewJournalEditorResult(
        brewMethod: _method,
        rating: _rating,
        taste: _taste,
        flavor: _flavor,
        equipment: equipment,
        bean: bean,
        note: sanitizeJournalText(_noteCtrl.text, maxLen: kJournalNoteMaxLen),
        shareAfterSave: shareAfterSave,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final BrewV3Appearance a = widget.appearance;
    final double bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Material(
        key: const Key('brew-journal-editor-sheet'),
        color: a.sheetSurface,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          side: BorderSide(color: a.sheetBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.9,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 12, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: a.sheetSubText.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  widget.title,
                                  style: guidedSans(
                                    size: 18,
                                    weight: FontWeight.w700,
                                    color: a.sheetText,
                                  ),
                                ),
                                Text(
                                  widget.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: guidedSans(
                                    size: 11.5,
                                    color: a.sheetSubText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.close, color: a.sheetSubText),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: a.sheetBorder),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        // Brewer method selector with vector icon.
                        Material(
                          color: a.sheetButtonFill,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(color: a.sheetBorder),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            key: const Key('journal-editor-method-button'),
                            onTap: _pickMethod,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: <Widget>[
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: a.accent.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Center(
                                      child: BrewMethodIcon(
                                        method: _method,
                                        size: 32,
                                        color: a.sheetText,
                                        accentColor: a.accent,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          'อุปกรณ์ชง',
                                          style: guidedSans(
                                            size: 10.5,
                                            color: a.sheetSubText,
                                          ),
                                        ),
                                        Text(
                                          _method.label,
                                          style: guidedSans(
                                            size: 15,
                                            weight: FontWeight.w700,
                                            color: a.sheetText,
                                          ),
                                        ),
                                        Text(
                                          _method.subtitle,
                                          style: guidedSans(
                                            size: 11,
                                            color: a.sheetSubText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right,
                                    color: a.sheetSubText,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        // 1–10 overall score.
                        _SectionHeader('คะแนนรวม (1–10)', a),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            for (int score = 1; score <= 10; score++)
                              _ScorePill(
                                pillKey: Key('journal-score-$score'),
                                score: score,
                                selected: _rating == score,
                                appearance: a,
                                onTap: () => setState(
                                  () => _rating = _rating == score
                                      ? null
                                      : score,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _SectionHeader('รสชาติ (เพื่อรับคำแนะนำปรับแก้วหน้า)', a),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            for (final GuidedTaste t in GuidedTaste.values)
                              ChoiceChip(
                                key: Key('journal-taste-${t.code}'),
                                label: Text(
                                  t.label,
                                  style: guidedSans(
                                    size: 12,
                                    weight: FontWeight.w600,
                                    color: _taste == t
                                        ? Colors.white
                                        : a.sheetText,
                                  ),
                                ),
                                selected: _taste == t,
                                selectedColor: a.accent,
                                backgroundColor: a.sheetButtonFill,
                                onSelected: (bool v) =>
                                    setState(() => _taste = v ? t : null),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _SectionHeader('โปรไฟล์รสชาติ (เรดาร์ 5 แกน)', a),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: a.sheetButtonFill,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: a.sheetBorder),
                          ),
                          child: FlavorRadarEditor(
                            profile: _flavor,
                            appearance: a,
                            onChanged: (FlavorProfile next) =>
                                setState(() => _flavor = next),
                          ),
                        ),
                        const SizedBox(height: 14),
                        _SectionHeader('อุปกรณ์ & เบอร์บด', a),
                        const SizedBox(height: 6),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _Field(
                                fieldKey: const Key('journal-grinder'),
                                label: 'เครื่องบด',
                                hint: 'เช่น Comandante C40',
                                controller: _grinderCtrl,
                                appearance: a,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _Field(
                                fieldKey: const Key('journal-grind-setting'),
                                label: 'เบอร์บด',
                                hint: 'เช่น 24 clicks',
                                controller: _grindSettingCtrl,
                                appearance: a,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _Field(
                                fieldKey: const Key('journal-kettle'),
                                label: 'กาต้มน้ำ',
                                hint: 'เช่น Stagg EKG',
                                controller: _kettleCtrl,
                                appearance: a,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _Field(
                                fieldKey: const Key('journal-filter'),
                                label: 'กระดาษกรอง',
                                hint: 'เช่น V60 ขาว',
                                controller: _filterCtrl,
                                appearance: a,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _SectionHeader('ข้อมูลเมล็ดกาแฟ (ไม่บังคับ)', a),
                        const SizedBox(height: 6),
                        _Field(
                          fieldKey: const Key('journal-bean-name'),
                          label: 'ชื่อเมล็ด / ล็อต',
                          hint: 'เช่น Ethiopia Yirgacheffe',
                          controller: _beanNameCtrl,
                          appearance: a,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _Field(
                                fieldKey: const Key('journal-bean-roastery'),
                                label: 'โรงคั่ว',
                                hint: 'ชื่อโรงคั่ว',
                                controller: _roasteryCtrl,
                                appearance: a,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _Field(
                                fieldKey: const Key('journal-bean-origin'),
                                label: 'ประเทศ / Origin',
                                hint: 'เช่น Ethiopia',
                                controller: _originCtrl,
                                appearance: a,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _Field(
                                fieldKey: const Key('journal-bean-region'),
                                label: 'ภูมิภาค / ฟาร์ม',
                                hint: 'เช่น Yirgacheffe',
                                controller: _regionCtrl,
                                appearance: a,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _Field(
                                fieldKey: const Key('journal-bean-altitude'),
                                label: 'ความสูง',
                                hint: 'เช่น 1,900 m',
                                controller: _altitudeCtrl,
                                appearance: a,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _Field(
                                fieldKey: const Key('journal-bean-process'),
                                label: 'Process',
                                hint: 'เช่น Washed',
                                controller: _processCtrl,
                                appearance: a,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _Field(
                                fieldKey: const Key('journal-bean-varietal'),
                                label: 'สายพันธุ์',
                                hint: 'เช่น Geisha',
                                controller: _varietalCtrl,
                                appearance: a,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: <Widget>[
                            for (final String p in kCommonCoffeeProcesses)
                              ActionChip(
                                label: Text(
                                  p,
                                  style: guidedSans(
                                    size: 11,
                                    color: a.sheetText,
                                  ),
                                ),
                                backgroundColor: a.sheetButtonFill,
                                side: BorderSide(color: a.sheetBorder),
                                onPressed: () =>
                                    setState(() => _processCtrl.text = p),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _SectionHeader('ระดับการคั่ว', a),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            for (final BrewRoastLevel level
                                in BrewRoastLevel.values)
                              ChoiceChip(
                                label: Text(
                                  level.label,
                                  style: guidedSans(
                                    size: 11.5,
                                    weight: FontWeight.w600,
                                    color: _roastLevel == level
                                        ? Colors.white
                                        : a.sheetText,
                                  ),
                                ),
                                selected: _roastLevel == level,
                                selectedColor: a.accent,
                                backgroundColor: a.sheetButtonFill,
                                onSelected: (bool v) => setState(
                                  () => _roastLevel = v ? level : null,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _Field(
                          fieldKey: const Key('journal-bean-notes'),
                          label: 'Flavor Notes บนถุง',
                          hint: 'เช่น Jasmine, Peach, Honey',
                          controller: _flavorNotesCtrl,
                          appearance: a,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _Field(
                                fieldKey: const Key('journal-bean-roast-date'),
                                label: 'วันที่คั่ว',
                                hint: 'เช่น 20/12/2569',
                                controller: _roastDateCtrl,
                                appearance: a,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _Field(
                                fieldKey: const Key('journal-bean-cupping'),
                                label: 'Cupping',
                                hint: 'เช่น 87.5',
                                controller: _cuppingCtrl,
                                appearance: a,
                                numeric: true,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _Field(
                                fieldKey: const Key('journal-bean-weight'),
                                label: 'น้ำหนักถุง (g)',
                                hint: '200',
                                controller: _bagWeightCtrl,
                                appearance: a,
                                numeric: true,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _Field(
                                fieldKey: const Key('journal-bean-price'),
                                label: 'ราคา (บาท)',
                                hint: '450',
                                controller: _priceCtrl,
                                appearance: a,
                                numeric: true,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _SectionHeader('โน้ตเพิ่มเติม', a),
                        const SizedBox(height: 6),
                        TextField(
                          key: const Key('journal-note'),
                          controller: _noteCtrl,
                          maxLines: 3,
                          maxLength: kJournalNoteMaxLen,
                          style: guidedSans(size: 13, color: a.sheetText),
                          decoration: InputDecoration(
                            hintText: 'บันทึกกลิ่น รส หรือสิ่งที่อยากปรับครั้งหน้า',
                            hintStyle: guidedSans(
                              size: 12,
                              color: a.sheetSubText,
                            ),
                            filled: true,
                            fillColor: a.sheetButtonFill,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: a.sheetBorder),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: a.sheetBorder),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Divider(height: 1, color: a.sheetBorder),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: GuidedButton(
                          buttonKey: const Key('journal-editor-save'),
                          label: 'บันทึก',
                          appearance: a,
                          onTap: () => _submit(shareAfterSave: false),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: GuidedButton(
                          buttonKey: const Key('journal-editor-save-share'),
                          label: 'บันทึก & แชร์ JPG',
                          appearance: a,
                          primary: true,
                          onTap: () => _submit(shareAfterSave: true),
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

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text, this.a);

  final String text;
  final BrewV3Appearance a;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: guidedSans(
        size: 12.5,
        weight: FontWeight.w700,
        color: a.sheetText,
      ),
    );
  }
}

class _ScorePill extends StatelessWidget {
  const _ScorePill({
    required this.pillKey,
    required this.score,
    required this.selected,
    required this.appearance,
    required this.onTap,
  });

  final Key pillKey;
  final int score;
  final bool selected;
  final BrewV3Appearance appearance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: pillKey,
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? BrewV3Colors.accent : appearance.sheetButtonFill,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? BrewV3Colors.accent : appearance.sheetBorder,
          ),
        ),
        child: Text(
          '$score',
          style: guidedSans(
            size: 13,
            weight: FontWeight.w700,
            color: selected ? Colors.white : appearance.sheetText,
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.fieldKey,
    required this.label,
    required this.hint,
    required this.controller,
    required this.appearance,
    this.numeric = false,
  });

  final Key fieldKey;
  final String label;
  final String hint;
  final TextEditingController controller;
  final BrewV3Appearance appearance;
  final bool numeric;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          style: guidedSans(
            size: 10.5,
            weight: FontWeight.w600,
            color: appearance.sheetSubText,
          ),
        ),
        const SizedBox(height: 3),
        TextField(
          key: fieldKey,
          controller: controller,
          keyboardType: numeric
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          style: guidedSans(size: 12.5, color: appearance.sheetText),
          decoration: InputDecoration(
            isDense: true,
            hintText: hint,
            hintStyle: guidedSans(
              size: 11.5,
              color: appearance.sheetSubText.withValues(alpha: 0.72),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 9,
            ),
            filled: true,
            fillColor: appearance.sheetButtonFill,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: appearance.sheetBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: appearance.sheetBorder),
            ),
          ),
        ),
      ],
    );
  }
}
