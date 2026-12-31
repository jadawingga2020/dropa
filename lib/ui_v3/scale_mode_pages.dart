import 'package:material_ui/material_ui.dart';

import '../brew/scale_mode.dart';
import '../guided/guided_brew_engine.dart';
import '../guided/guided_log.dart';
import '../journal/brew_journal_models.dart';
import '../recipes/drip_recipe.dart';
import 'brew_journal_editor_sheet.dart';
import 'brew_v3_appearance.dart';
import 'brew_v3_themes.dart';
import 'brew_v3_tokens.dart';
import 'brew_v3_view.dart';

TextStyle _sans({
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

/// First-launch mode picker following `docs/DROPA_ONE_SCREEN_MODE.md`:
///  * two large cards: "ตาชั่งบลูทูธ" and "ตาชั่งธรรมดา";
///  * one small option below: "ไม่มีตาชั่ง (ตวงประมาณ)";
///  * painted over the user's selected theme.
class ScaleModePickerPage extends StatelessWidget {
  const ScaleModePickerPage({
    super.key,
    required this.onSelect,
    this.background = BrewBackgroundSelection.studioBlack,
  });

  final ValueChanged<ScaleMode> onSelect;
  final BrewBackgroundSelection background;

  @override
  Widget build(BuildContext context) {
    final BrewV3Appearance appearance = BrewV3Appearance.of(background);
    return Scaffold(
      key: const Key('scale-mode-picker-page'),
      backgroundColor: background.baseColor,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned.fill(child: BrewV3Background(selection: background)),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const Spacer(),
                      Text(
                        'DROPA',
                        textAlign: TextAlign.center,
                        style: _sans(
                          size: 13,
                          weight: FontWeight.w700,
                          color: appearance.accent,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'วันนี้ชงด้วยอะไร?',
                        key: const Key('mode-picker-title'),
                        textAlign: TextAlign.center,
                        style: _sans(
                          size: 26,
                          weight: FontWeight.w700,
                          color: appearance.textPrimary,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'เปลี่ยนได้ภายหลังจากป้ายมุมซ้ายบนของหน้าหลัก',
                        textAlign: TextAlign.center,
                        style: _sans(
                          size: 13,
                          color: appearance.textSub,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 28),
                      _LargeModeCard(
                        cardKey: const Key('mode-pick-bluetooth'),
                        icon: Icons.bluetooth_connected,
                        title: ScaleMode.bluetooth.label,
                        subtitle: ScaleMode.bluetooth.subtitle,
                        accentColor: BrewV3Colors.accent,
                        appearance: appearance,
                        onTap: () => onSelect(ScaleMode.bluetooth),
                      ),
                      const SizedBox(height: 14),
                      _LargeModeCard(
                        cardKey: const Key('mode-pick-plain'),
                        icon: Icons.scale,
                        title: ScaleMode.plainScale.label,
                        subtitle: ScaleMode.plainScale.subtitle,
                        accentColor: appearance.targetGreen,
                        appearance: appearance,
                        onTap: () => onSelect(ScaleMode.plainScale),
                      ),
                      const SizedBox(height: 18),
                      Center(
                        child: TextButton.icon(
                          key: const Key('mode-pick-noscale'),
                          onPressed: () => onSelect(ScaleMode.noScale),
                          icon: Icon(
                            Icons.local_cafe_outlined,
                            size: 18,
                            color: appearance.textSub,
                          ),
                          label: Text(
                            'ไม่มีตาชั่ง (ตวงประมาณ)',
                            style: _sans(
                              size: 13.5,
                              weight: FontWeight.w600,
                              color: appearance.textSub,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                      const Spacer(flex: 2),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LargeModeCard extends StatelessWidget {
  const _LargeModeCard({
    required this.cardKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.appearance,
    required this.onTap,
  });

  final Key cardKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final Color accentColor;
  final BrewV3Appearance appearance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: appearance.chartCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: appearance.chartBorder, width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: cardKey,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
          child: Row(
            children: <Widget>[
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: accentColor.withValues(alpha: 0.45),
                  ),
                ),
                child: Icon(icon, size: 28, color: accentColor),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: _sans(
                        size: 18,
                        weight: FontWeight.w700,
                        color: appearance.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: _sans(
                        size: 13,
                        color: appearance.textSub,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: appearance.textLabel,
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Actions returned from [ScaleModeSheet].
sealed class ScaleModeSheetResult {
  const ScaleModeSheetResult();
}

class ScaleModeSheetPicked extends ScaleModeSheetResult {
  const ScaleModeSheetPicked(this.mode);
  final ScaleMode mode;
}

class ScaleModeSheetOpenLogbook extends ScaleModeSheetResult {
  const ScaleModeSheetOpenLogbook();
}

class ScaleModeSheetOpenGear extends ScaleModeSheetResult {
  const ScaleModeSheetOpenGear();
}

class ScaleModeSheetOpenBluetooth extends ScaleModeSheetResult {
  const ScaleModeSheetOpenBluetooth();
}

class ScaleModeSheetOpenUpdates extends ScaleModeSheetResult {
  const ScaleModeSheetOpenUpdates();
}

class ScaleModeSheetSaveEstimates extends ScaleModeSheetResult {
  const ScaleModeSheetSaveEstimates({
    required this.gramsPerSpoon,
    required this.mlPerMark,
  });

  final double gramsPerSpoon;
  final double mlPerMark;
}

/// Bottom sheet opened from the top-left mode badge on the main Brew screen.
///
/// Houses mode switching, the on-device `สมุดบันทึก`, no-scale conversion
/// settings (`g/ช้อน`, `มล./ขีด`) and — when an update controller is wired in
/// — the manual "อัปเดตแอป" entry.
class ScaleModeSheet extends StatefulWidget {
  const ScaleModeSheet({
    super.key,
    required this.currentMode,
    required this.settings,
    required this.appearance,
    this.bluetoothStatusText,
    this.showUpdates = false,
    this.currentVersionLabel,
    this.activeGearSummary,
  });

  final ScaleMode currentMode;
  final GuidedSettings settings;
  final BrewV3Appearance appearance;
  final String? bluetoothStatusText;

  /// Shows the "อัปเดตแอป" entry when an [UpdateController] is available.
  final bool showUpdates;

  /// Installed version shown under the update entry, e.g. `1.0.0 · v1`.
  final String? currentVersionLabel;

  /// Optional short label of the active dripper + shower set.
  final String? activeGearSummary;

  @override
  State<ScaleModeSheet> createState() => _ScaleModeSheetState();
}

class _ScaleModeSheetState extends State<ScaleModeSheet> {
  late final TextEditingController _spoonCtrl;
  late final TextEditingController _mlCtrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _spoonCtrl = TextEditingController(
      text: formatDripGrams(widget.settings.gramsPerSpoon),
    );
    _mlCtrl = TextEditingController(
      text: formatDripGrams(widget.settings.mlPerMark),
    );
  }

  @override
  void dispose() {
    _spoonCtrl.dispose();
    _mlCtrl.dispose();
    super.dispose();
  }

  void _saveEstimates() {
    final double? gPerSpoon = double.tryParse(_spoonCtrl.text.trim());
    final double? mlPerMark = double.tryParse(_mlCtrl.text.trim());
    if (gPerSpoon == null || gPerSpoon < 1 || gPerSpoon > 50) {
      setState(() => _error = 'รับได้ 1–50 g ต่อช้อน');
      return;
    }
    if (mlPerMark == null || mlPerMark < 5 || mlPerMark > 500) {
      setState(() => _error = 'รับได้ 5–500 มล. ต่อขีด');
      return;
    }
    Navigator.of(context).pop(
      ScaleModeSheetSaveEstimates(
        gramsPerSpoon: gPerSpoon,
        mlPerMark: mlPerMark,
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
        key: const Key('scale-mode-sheet'),
        color: a.sheetSurface,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          side: BorderSide(color: a.sheetBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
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
                const SizedBox(height: 12),
                Text(
                  'เลือกโหมดตาชั่ง',
                  style: _sans(
                    size: 17,
                    weight: FontWeight.w700,
                    color: a.sheetText,
                  ),
                ),
                const SizedBox(height: 10),
                for (final ScaleMode mode in ScaleMode.values) ...<Widget>[
                  _SheetModeTile(
                    tileKey: Key('sheet-mode-${mode.code}'),
                    mode: mode,
                    selected: mode == widget.currentMode,
                    appearance: a,
                    onTap: () => Navigator.of(
                      context,
                    ).pop(ScaleModeSheetPicked(mode)),
                  ),
                  const SizedBox(height: 8),
                ],
                if (widget.currentMode == ScaleMode.bluetooth) ...<Widget>[
                  const SizedBox(height: 2),
                  OutlinedButton.icon(
                    key: const Key('sheet-open-bluetooth'),
                    onPressed: () => Navigator.of(
                      context,
                    ).pop(const ScaleModeSheetOpenBluetooth()),
                    icon: const Icon(Icons.bluetooth_searching, size: 18),
                    label: Text(
                      widget.bluetoothStatusText == null
                          ? 'หน้าเชื่อมต่อตาชั่ง Bluetooth'
                          : 'จัดการการเชื่อมต่อ (${widget.bluetoothStatusText})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _sans(
                        size: 13,
                        weight: FontWeight.w600,
                        color: a.sheetText,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: a.sheetText,
                      side: BorderSide(color: a.sheetBorder),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Divider(height: 1, color: a.sheetBorder),
                const SizedBox(height: 10),
                ListTile(
                  key: const Key('sheet-open-logbook'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  leading: Icon(Icons.menu_book_outlined, color: a.accent),
                  title: Text(
                    'สมุดบันทึกการชง',
                    style: _sans(
                      size: 14.5,
                      weight: FontWeight.w700,
                      color: a.sheetText,
                    ),
                  ),
                  subtitle: Text(
                    'ดูประวัติ ลบ หรือกดชงซ้ำ',
                    style: _sans(size: 11.5, color: a.sheetSubText),
                  ),
                  trailing: Icon(Icons.chevron_right, color: a.sheetSubText),
                  onTap: () => Navigator.of(
                    context,
                  ).pop(const ScaleModeSheetOpenLogbook()),
                ),
                Divider(height: 1, color: a.sheetBorder),
                ListTile(
                  key: const Key('sheet-open-gear'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  leading: Icon(Icons.coffee_maker_outlined, color: a.accent),
                  title: Text(
                    'ดริปเปอร์และเหยือกดริปกาแฟ',
                    style: _sans(
                      size: 14.5,
                      weight: FontWeight.w700,
                      color: a.sheetText,
                    ),
                  ),
                  subtitle: Text(
                    widget.activeGearSummary ??
                        'กาไก่ลำปาง · แบบใสสวิตช์ · จับคู่ดริปเปอร์และเหยือกได้อิสระ',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(size: 11.5, color: a.sheetSubText),
                  ),
                  trailing: Icon(Icons.chevron_right, color: a.sheetSubText),
                  onTap: () => Navigator.of(
                    context,
                  ).pop(const ScaleModeSheetOpenGear()),
                ),
                if (widget.showUpdates) ...<Widget>[
                  Divider(height: 1, color: a.sheetBorder),
                  ListTile(
                    key: const Key('sheet-check-updates'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                    leading: Icon(
                      Icons.system_update_alt_rounded,
                      color: a.accent,
                    ),
                    title: Text(
                      'อัปเดตแอป',
                      style: _sans(
                        size: 14.5,
                        weight: FontWeight.w700,
                        color: a.sheetText,
                      ),
                    ),
                    subtitle: Text(
                      widget.currentVersionLabel == null
                          ? 'ตรวจสอบเวอร์ชันใหม่จาก GitHub'
                          : 'ติดตั้งอยู่ ${widget.currentVersionLabel} · ตรวจสอบเวอร์ชันใหม่',
                      style: _sans(size: 11.5, color: a.sheetSubText),
                    ),
                    trailing: Icon(Icons.chevron_right, color: a.sheetSubText),
                    onTap: () => Navigator.of(
                      context,
                    ).pop(const ScaleModeSheetOpenUpdates()),
                  ),
                ],
                const SizedBox(height: 8),
                Divider(height: 1, color: a.sheetBorder),
                const SizedBox(height: 10),
                Text(
                  'ค่าประมาณสำหรับโหมดไม่มีตาชั่ง',
                  style: _sans(
                    size: 13,
                    weight: FontWeight.w700,
                    color: a.sheetText,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _EstimateInput(
                        fieldKey: const Key('sheet-grams-per-spoon'),
                        label: 'g ต่อช้อน (1–50)',
                        controller: _spoonCtrl,
                        appearance: a,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _EstimateInput(
                        fieldKey: const Key('sheet-ml-per-mark'),
                        label: 'มล. ต่อขีด (5–500)',
                        controller: _mlCtrl,
                        appearance: a,
                      ),
                    ),
                  ],
                ),
                if (_error != null) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    _error!,
                    key: const Key('sheet-estimate-error'),
                    style: _sans(
                      size: 12,
                      weight: FontWeight.w600,
                      color: BrewV3Colors.overTarget,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                ElevatedButton(
                  key: const Key('sheet-save-estimates'),
                  onPressed: _saveEstimates,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: a.sheetButtonFill,
                    foregroundColor: a.sheetText,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                      side: BorderSide(color: a.sheetBorder),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: Text(
                    'บันทึกค่าตวงประมาณ',
                    style: _sans(
                      size: 13.5,
                      weight: FontWeight.w700,
                      color: a.sheetText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }
}

class _SheetModeTile extends StatelessWidget {
  const _SheetModeTile({
    required this.tileKey,
    required this.mode,
    required this.selected,
    required this.appearance,
    required this.onTap,
  });

  final Key tileKey;
  final ScaleMode mode;
  final bool selected;
  final BrewV3Appearance appearance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final IconData icon = switch (mode) {
      ScaleMode.bluetooth => Icons.bluetooth_connected,
      ScaleMode.plainScale => Icons.scale,
      ScaleMode.noScale => Icons.local_cafe_outlined,
    };
    return Material(
      color: selected
          ? appearance.accent.withValues(alpha: 0.14)
          : appearance.sheetButtonFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? appearance.accent : appearance.sheetBorder,
          width: selected ? 1.4 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: tileKey,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: <Widget>[
              Icon(
                icon,
                size: 20,
                color: selected ? appearance.accent : appearance.sheetSubText,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      mode.label,
                      style: _sans(
                        size: 14,
                        weight: FontWeight.w700,
                        color: appearance.sheetText,
                      ),
                    ),
                    Text(
                      mode.subtitle,
                      style: _sans(size: 11.5, color: appearance.sheetSubText),
                    ),
                  ],
                ),
              ),
              if (selected)
                Icon(Icons.check_circle, size: 20, color: appearance.accent),
            ],
          ),
        ),
      ),
    );
  }
}

class _EstimateInput extends StatelessWidget {
  const _EstimateInput({
    required this.fieldKey,
    required this.label,
    required this.controller,
    required this.appearance,
  });

  final Key fieldKey;
  final String label;
  final TextEditingController controller;
  final BrewV3Appearance appearance;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          style: _sans(
            size: 11,
            weight: FontWeight.w600,
            color: appearance.sheetSubText,
          ),
        ),
        const SizedBox(height: 4),
        TextField(
          key: fieldKey,
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: _sans(size: 13.5, color: appearance.sheetText),
          decoration: InputDecoration(
            isDense: true,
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

/// Finish result returned by [GuidedFinishSheet].
class GuidedFinishSheetResult {
  const GuidedFinishSheetResult({
    required this.taste,
    required this.note,
    this.rating,
    this.brewMethodId,
    this.equipment,
    this.bean,
    this.flavor,
    this.shareAfterSave = false,
  });

  final GuidedTaste? taste;
  final String note;
  final int? rating;
  final String? brewMethodId;
  final BrewEquipment? equipment;
  final BrewBeanInfo? bean;
  final FlavorProfile? flavor;
  final bool shareAfterSave;
}

/// Bottom sheet displayed directly over the main Brew screen when a plain-scale
/// or no-scale brew finishes: taste rating, 1–10 score, optional rich details
/// (method icon / equipment / bean info / 5-axis flavor radar), single
/// adjustment advice, note, save to logbook and **JPG share**.
///
/// Per-step `น้อยไป/พอดี/เกิน` feedback is intentionally omitted per
/// `docs/DROPA_ONE_SCREEN_MODE.md`.
class GuidedFinishSheet extends StatefulWidget {
  const GuidedFinishSheet({
    super.key,
    required this.recipeName,
    required this.doseGrams,
    required this.totalWaterGrams,
    required this.elapsedSeconds,
    required this.noScale,
    required this.settings,
    required this.appearance,
    this.initialMethod,
  });

  final String recipeName;
  final double doseGrams;
  final int totalWaterGrams;
  final int elapsedSeconds;
  final bool noScale;
  final GuidedSettings settings;
  final BrewV3Appearance appearance;
  final BrewMethod? initialMethod;

  @override
  State<GuidedFinishSheet> createState() => _GuidedFinishSheetState();
}

class _GuidedFinishSheetState extends State<GuidedFinishSheet> {
  GuidedTaste? _taste;
  int? _rating;
  BrewMethod _method = BrewMethod.v60;
  BrewEquipment? _equipment;
  BrewBeanInfo? _bean;
  FlavorProfile _flavor = const FlavorProfile();
  final TextEditingController _noteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _method =
        widget.initialMethod ??
        (widget.settings.lastBrewMethodId != null
            ? BrewMethod.fromId(widget.settings.lastBrewMethodId)
            : BrewMethod.inferFromDripper(widget.recipeName));
    _equipment = widget.settings.lastEquipment;
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  bool get _hasExtras =>
      (_equipment != null && _equipment!.isNotEmpty) ||
      (_bean != null && _bean!.isNotEmpty) ||
      _flavor.hasAny;

  Future<void> _openRichEditor() async {
    final BrewJournalEditorResult? res =
        await showModalBottomSheet<BrewJournalEditorResult>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (BuildContext sheetContext) => BrewJournalEditorSheet(
            title: 'เพิ่มรายละเอียดการชง',
            subtitle:
                '${widget.recipeName} · ${formatDripGrams(widget.doseGrams)} g · '
                '${widget.totalWaterGrams} g · ${formatDripClock(widget.elapsedSeconds)}',
            appearance: widget.appearance,
            initialMethod: _method,
            initialRating: _rating,
            initialTaste: _taste,
            initialFlavor: _flavor,
            initialEquipment: _equipment,
            initialBean: _bean,
            initialNote: _noteCtrl.text,
          ),
        );
    if (!mounted || res == null) {
      return;
    }
    setState(() {
      _method = res.brewMethod;
      _rating = res.rating;
      _taste = res.taste;
      _flavor = res.flavor;
      _equipment = res.equipment.isNotEmpty ? res.equipment : null;
      _bean = res.bean.isNotEmpty ? res.bean : null;
      _noteCtrl.text = res.note;
    });
    if (res.shareAfterSave) {
      _popSave(share: true);
    }
  }

  void _popSave({required bool share}) {
    Navigator.of(context).pop(
      GuidedFinishSheetResult(
        taste: _taste,
        note: _noteCtrl.text.trim(),
        rating: _rating,
        brewMethodId: _method.id,
        equipment: _equipment,
        bean: _bean,
        flavor: _flavor.hasAny ? _flavor : null,
        shareAfterSave: share,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final BrewV3Appearance a = widget.appearance;
    final double bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final String summary = widget.noScale
        ? '${guidedSpoonsText(widget.doseGrams, widget.settings.gramsPerSpoon)} · '
              '${guidedMarksText(widget.totalWaterGrams.toDouble(), widget.settings.mlPerMark)} '
              '(ค่าประมาณ)'
        : '${formatDripGrams(widget.doseGrams)} g · ${widget.totalWaterGrams} g';
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        key: const Key('guided-finish-sheet'),
        decoration: BoxDecoration(
          color: a.sheetSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: Border.all(color: a.sheetBorder),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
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
                const SizedBox(height: 12),
                Text(
                  'ชงเสร็จแล้ว',
                  style: _sans(
                    size: 19,
                    weight: FontWeight.w700,
                    color: a.sheetText,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${widget.recipeName} · $summary · '
                  '${formatDripClock(widget.elapsedSeconds)}',
                  style: _sans(size: 12.5, color: a.sheetSubText),
                ),
                const SizedBox(height: 12),
                Text(
                  'คะแนนรวม (ไม่บังคับ)',
                  style: _sans(
                    size: 12.5,
                    weight: FontWeight.w700,
                    color: a.sheetText,
                  ),
                ),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      for (int score = 1; score <= 10; score++) ...<Widget>[
                        InkWell(
                          key: Key('finish-score-$score'),
                          borderRadius: BorderRadius.circular(9),
                          onTap: () => setState(
                            () => _rating = _rating == score ? null : score,
                          ),
                          child: Container(
                            width: 32,
                            height: 32,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _rating == score
                                  ? BrewV3Colors.accent
                                  : a.sheetButtonFill,
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: _rating == score
                                    ? BrewV3Colors.accent
                                    : a.sheetBorder,
                              ),
                            ),
                            child: Text(
                              '$score',
                              style: _sans(
                                size: 12.5,
                                weight: FontWeight.w700,
                                color: _rating == score
                                    ? Colors.white
                                    : a.sheetText,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'รสชาติเป็นอย่างไร?',
                  style: _sans(
                    size: 13.5,
                    weight: FontWeight.w700,
                    color: a.sheetText,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final GuidedTaste taste in GuidedTaste.values)
                      ChoiceChip(
                        key: Key('finish-taste-${taste.code}'),
                        label: Text(
                          taste.label,
                          style: _sans(
                            size: 12.5,
                            weight: FontWeight.w600,
                            color: _taste == taste
                                ? Colors.white
                                : a.sheetText,
                          ),
                        ),
                        selected: _taste == taste,
                        selectedColor: a.accent,
                        backgroundColor: a.sheetButtonFill,
                        onSelected: (bool picked) =>
                            setState(() => _taste = picked ? taste : null),
                      ),
                  ],
                ),
                if (_taste != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Container(
                    key: const Key('finish-sheet-advice'),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: a.targetGreen.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: a.targetGreen.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Text(
                      'คำแนะนำ: ${_taste!.advice}',
                      style: _sans(
                        size: 12.5,
                        weight: FontWeight.w600,
                        color: a.sheetText,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const Key('finish-sheet-more-details'),
                  onPressed: _openRichEditor,
                  icon: Icon(
                    _hasExtras ? Icons.check_circle_outline : Icons.tune_rounded,
                    size: 18,
                    color: a.accent,
                  ),
                  label: Text(
                    _hasExtras
                        ? 'แก้ไขเมล็ด / อุปกรณ์ / เรดาร์รส'
                        : 'เพิ่มเมล็ด / อุปกรณ์ / เรดาร์รส',
                    style: _sans(
                      size: 12.5,
                      weight: FontWeight.w700,
                      color: a.sheetText,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: a.sheetText,
                    side: BorderSide(color: a.sheetBorder),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('finish-sheet-note'),
                  controller: _noteCtrl,
                  maxLines: 2,
                  style: _sans(size: 13, color: a.sheetText),
                  decoration: InputDecoration(
                    hintText: 'โน้ตเพิ่มเติม (ไม่บังคับ)',
                    hintStyle: _sans(size: 12.5, color: a.sheetSubText),
                    filled: true,
                    fillColor: a.sheetButtonFill,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: a.sheetBorder),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('finish-sheet-discard'),
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: a.sheetText,
                          side: BorderSide(color: a.sheetBorder),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'ไม่บันทึก',
                          style: _sans(
                            size: 13,
                            weight: FontWeight.w600,
                            color: a.sheetText,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('finish-sheet-share-jpg'),
                        onPressed: () => _popSave(share: true),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: a.accent,
                          side: BorderSide(color: a.accent),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'แชร์ JPG',
                          style: _sans(
                            size: 13,
                            weight: FontWeight.w700,
                            color: a.accent,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        key: const Key('finish-sheet-save'),
                        onPressed: () => _popSave(share: false),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: BrewV3Colors.accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'บันทึกลงสมุด',
                          style: _sans(
                            size: 13.5,
                            weight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
