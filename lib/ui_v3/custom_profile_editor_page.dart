import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, TextInputFormatter;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../recipes/custom_profile_store.dart';
import '../recipes/drip_recipe.dart';
import 'brew_v3_appearance.dart';
import 'brew_v3_themes.dart';
import 'brew_v3_tokens.dart';
import 'brew_v3_view.dart';

/// Input unit used for total time and pour-step times inside
/// [CustomProfileEditorPage]. Profiles are still stored as integer seconds.
enum ProfileTimeInputUnit { seconds, minutesSeconds }

const String _kTimeInputUnitPrefKey = 'dropa_profile_time_unit_v1';

/// Formats a seconds value into `(minutes, seconds)` strings for editing.
(String, String) _splitSeconds(int totalSeconds) {
  final int safe = totalSeconds < 0 ? 0 : totalSeconds;
  final int minutes = safe ~/ 60;
  final int seconds = safe % 60;
  return (minutes.toString(), seconds.toString().padLeft(2, '0'));
}

/// Parses minutes and seconds text fields into total integer seconds.
///
/// Returns `(seconds, errorMessage)` where `errorMessage` is non-null if both
/// fields are blank, unparseable, or seconds is outside `0..59`.
(int?, String?) _parseMinSec(
  String minRaw,
  String secRaw, {
  required String fieldLabel,
}) {
  final String mText = minRaw.trim();
  final String sText = secRaw.trim();
  if (mText.isEmpty && sText.isEmpty) {
    return (null, '$fieldLabel ต้องระบุอย่างน้อยนาทีหรือวินาที');
  }
  final int? mins = mText.isEmpty ? 0 : int.tryParse(mText);
  final int? secs = sText.isEmpty ? 0 : int.tryParse(sText);
  if (mins == null || mins < 0) {
    return (null, 'นาทีของ$fieldLabelต้องเป็นจำนวนเต็มตั้งแต่ 0 ขึ้นไป');
  }
  if (secs == null || secs < 0 || secs >= 60) {
    return (null, 'วินาทีของ$fieldLabelต้องอยู่ระหว่าง 0–59');
  }
  return (mins * 60 + secs, null);
}

/// Editor page for creating, editing or duplicating a custom drip profile.
///
/// Validates live that:
///  * name, dose, total water, temp, grind and total time are valid;
///  * pour step times strictly increase (`at_sec` starts at 0, `< total_sec`);
///  * cumulative targets strictly increase and end exactly at total water.
class CustomProfileEditorPage extends StatefulWidget {
  const CustomProfileEditorPage({
    super.key,
    this.initialProfile,
    this.title = 'สร้างโปรไฟล์',
    this.background = BrewBackgroundSelection.studioBlack,
    this.clock,
  });

  /// Existing profile to edit, or a copied draft; null creates a starter draft.
  final DripRecipe? initialProfile;
  final String title;
  final BrewBackgroundSelection background;
  final DateTime Function()? clock;

  @override
  State<CustomProfileEditorPage> createState() =>
      _CustomProfileEditorPageState();
}

class _EditableStep {
  _EditableStep({
    required int atSec,
    required String pourToG,
    required String action,
  }) : atCtrl = TextEditingController(text: atSec.toString()),
       atMinCtrl = TextEditingController(text: _splitSeconds(atSec).$1),
       atSecCtrl = TextEditingController(text: _splitSeconds(atSec).$2),
       targetCtrl = TextEditingController(text: pourToG),
       actionCtrl = TextEditingController(text: action);

  final TextEditingController atCtrl;
  final TextEditingController atMinCtrl;
  final TextEditingController atSecCtrl;
  final TextEditingController targetCtrl;
  final TextEditingController actionCtrl;

  /// Syncs controllers when switching between seconds and minutes:seconds.
  void syncToUnit(ProfileTimeInputUnit targetUnit) {
    if (targetUnit == ProfileTimeInputUnit.minutesSeconds) {
      final int? parsed = int.tryParse(atCtrl.text.trim());
      if (parsed != null && parsed >= 0) {
        final (String m, String s) = _splitSeconds(parsed);
        atMinCtrl.text = m;
        atSecCtrl.text = s;
      }
    } else {
      final (int? total, String? err) = _parseMinSec(
        atMinCtrl.text,
        atSecCtrl.text,
        fieldLabel: 'เวลา',
      );
      if (err == null && total != null) {
        atCtrl.text = total.toString();
      }
    }
  }

  /// Current integer seconds value according to [unit], or null if invalid.
  int? currentSeconds(ProfileTimeInputUnit unit) {
    if (unit == ProfileTimeInputUnit.seconds) {
      final int? parsed = int.tryParse(atCtrl.text.trim());
      return parsed != null && parsed >= 0 ? parsed : null;
    }
    final (int? total, String? err) = _parseMinSec(
      atMinCtrl.text,
      atSecCtrl.text,
      fieldLabel: 'เวลา',
    );
    return err == null ? total : null;
  }

  void dispose() {
    atCtrl.dispose();
    atMinCtrl.dispose();
    atSecCtrl.dispose();
    targetCtrl.dispose();
    actionCtrl.dispose();
  }
}

class _CustomProfileEditorPageState extends State<CustomProfileEditorPage> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _doseCtrl;
  late final TextEditingController _waterCtrl;
  late final TextEditingController _tempCtrl;
  late final TextEditingController _grindCtrl;
  late final TextEditingController _totalSecCtrl;
  late final TextEditingController _totalMinCtrl;
  late final TextEditingController _totalPartSecCtrl;
  late final TextEditingController _noteCtrl;
  late final List<_EditableStep> _steps;
  ProfileTimeInputUnit _timeUnit = ProfileTimeInputUnit.seconds;
  String? _error;

  @override
  void initState() {
    super.initState();
    final DripRecipe? initial = widget.initialProfile;
    final int initialTotalSec = initial?.totalSec ?? 160;
    final (String initTotalMin, String initTotalPartSec) =
        _splitSeconds(initialTotalSec);
    _nameCtrl = TextEditingController(text: initial?.brewerName ?? '');
    _doseCtrl = TextEditingController(
      text: formatDripGrams(initial?.doseG ?? 15),
    );
    _waterCtrl = TextEditingController(
      text: formatDripGrams(initial?.waterG ?? 250),
    );
    _tempCtrl = TextEditingController(text: initial?.tempC ?? '92');
    _grindCtrl = TextEditingController(text: initial?.grind ?? 'ปานกลาง');
    _totalSecCtrl = TextEditingController(text: initialTotalSec.toString());
    _totalMinCtrl = TextEditingController(text: initTotalMin);
    _totalPartSecCtrl = TextEditingController(text: initTotalPartSec);
    _noteCtrl = TextEditingController(text: initial?.noteTh ?? '');
    if (initial != null && initial.steps.isNotEmpty) {
      _steps = <_EditableStep>[
        for (final DripRecipeStep s in initial.steps)
          _EditableStep(
            atSec: s.atSec,
            pourToG: formatDripGrams(s.pourToG),
            action: s.action,
          ),
      ];
    } else {
      _steps = <_EditableStep>[
        _EditableStep(atSec: 0, pourToG: '50', action: 'บลูกาแฟ'),
        _EditableStep(atSec: 40, pourToG: '150', action: 'รินรอบที่ 2'),
        _EditableStep(atSec: 90, pourToG: '250', action: 'รินรอบสุดท้าย'),
      ];
    }
    _attachConversionListeners();
    _loadSavedTimeUnit();
  }

  void _attachConversionListeners() {
    _totalSecCtrl.addListener(_onTimeEdited);
    _totalMinCtrl.addListener(_onTimeEdited);
    _totalPartSecCtrl.addListener(_onTimeEdited);
    for (final _EditableStep step in _steps) {
      _attachStepListeners(step);
    }
  }

  void _attachStepListeners(_EditableStep step) {
    step.atCtrl.addListener(_onTimeEdited);
    step.atMinCtrl.addListener(_onTimeEdited);
    step.atSecCtrl.addListener(_onTimeEdited);
  }

  void _onTimeEdited() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _loadSavedTimeUnit() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? saved = prefs.getString(_kTimeInputUnitPrefKey);
      if (!mounted || saved == null) {
        return;
      }
      final ProfileTimeInputUnit? loaded = switch (saved) {
        'min_sec' => ProfileTimeInputUnit.minutesSeconds,
        'sec' => ProfileTimeInputUnit.seconds,
        _ => null,
      };
      if (loaded != null && loaded != _timeUnit) {
        _setTimeUnit(loaded, persist: false);
      }
    } catch (_) {
      // Best-effort preference restore; keep default seconds mode.
    }
  }

  Future<void> _persistTimeUnit(ProfileTimeInputUnit unit) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kTimeInputUnitPrefKey,
        unit == ProfileTimeInputUnit.minutesSeconds ? 'min_sec' : 'sec',
      );
    } catch (_) {
      // Best-effort persistence.
    }
  }

  void _setTimeUnit(ProfileTimeInputUnit next, {bool persist = true}) {
    if (_timeUnit == next) {
      return;
    }
    // Convert total time before flipping mode.
    if (next == ProfileTimeInputUnit.minutesSeconds) {
      final int? parsed = int.tryParse(_totalSecCtrl.text.trim());
      if (parsed != null && parsed >= 0) {
        final (String m, String s) = _splitSeconds(parsed);
        _totalMinCtrl.text = m;
        _totalPartSecCtrl.text = s;
      }
    } else {
      final (int? total, String? err) = _parseMinSec(
        _totalMinCtrl.text,
        _totalPartSecCtrl.text,
        fieldLabel: 'เวลารวม',
      );
      if (err == null && total != null) {
        _totalSecCtrl.text = total.toString();
      }
    }
    for (final _EditableStep step in _steps) {
      step.syncToUnit(next);
    }
    setState(() {
      _timeUnit = next;
      _error = null;
    });
    if (persist) {
      _persistTimeUnit(next);
    }
  }

  @override
  void dispose() {
    _totalSecCtrl.removeListener(_onTimeEdited);
    _totalMinCtrl.removeListener(_onTimeEdited);
    _totalPartSecCtrl.removeListener(_onTimeEdited);
    for (final _EditableStep step in _steps) {
      step.atCtrl.removeListener(_onTimeEdited);
      step.atMinCtrl.removeListener(_onTimeEdited);
      step.atSecCtrl.removeListener(_onTimeEdited);
    }
    _nameCtrl.dispose();
    _doseCtrl.dispose();
    _waterCtrl.dispose();
    _tempCtrl.dispose();
    _grindCtrl.dispose();
    _totalSecCtrl.dispose();
    _totalMinCtrl.dispose();
    _totalPartSecCtrl.dispose();
    _noteCtrl.dispose();
    for (final _EditableStep step in _steps) {
      step.dispose();
    }
    super.dispose();
  }

  void _addStep() {
    final int nextAt = _steps.isEmpty
        ? 0
        : (_steps.last.currentSeconds(_timeUnit) ?? 0) + 30;
    final double prevTarget = _steps.isEmpty
        ? 0
        : (double.tryParse(_steps.last.targetCtrl.text.trim()) ?? 0);
    final double water = double.tryParse(_waterCtrl.text.trim()) ?? prevTarget + 50;
    final double nextTarget = water > prevTarget ? water : prevTarget + 50;
    final _EditableStep created = _EditableStep(
      atSec: nextAt,
      pourToG: formatDripGrams(nextTarget),
      action: 'รินรอบที่ ${_steps.length + 1}',
    );
    _attachStepListeners(created);
    setState(() {
      _steps.add(created);
      _error = null;
    });
  }

  void _removeStep(int index) {
    if (_steps.length <= 1) {
      return;
    }
    setState(() {
      final _EditableStep removed = _steps.removeAt(index);
      removed.atCtrl.removeListener(_onTimeEdited);
      removed.atMinCtrl.removeListener(_onTimeEdited);
      removed.atSecCtrl.removeListener(_onTimeEdited);
      removed.dispose();
      _error = null;
    });
  }

  int? _currentTotalSeconds() {
    if (_timeUnit == ProfileTimeInputUnit.seconds) {
      final int? parsed = int.tryParse(_totalSecCtrl.text.trim());
      return parsed != null && parsed >= 0 ? parsed : null;
    }
    final (int? total, String? err) = _parseMinSec(
      _totalMinCtrl.text,
      _totalPartSecCtrl.text,
      fieldLabel: 'เวลารวม',
    );
    return err == null ? total : null;
  }

  DripRecipe? _buildCandidate() {
    final double? dose = double.tryParse(_doseCtrl.text.trim());
    final double? water = double.tryParse(_waterCtrl.text.trim());
    if (dose == null) {
      _error = 'ปริมาณผงกาแฟ (dose) ต้องเป็นตัวเลข';
      return null;
    }
    if (water == null) {
      _error = 'ปริมาณน้ำรวมต้องเป็นตัวเลข';
      return null;
    }
    final int? totalSec;
    if (_timeUnit == ProfileTimeInputUnit.seconds) {
      totalSec = int.tryParse(_totalSecCtrl.text.trim());
      if (totalSec == null) {
        _error = 'เวลารวมต้องเป็นจำนวนเต็ม (วินาที)';
        return null;
      }
    } else {
      final (int? parsedTotal, String? totalErr) = _parseMinSec(
        _totalMinCtrl.text,
        _totalPartSecCtrl.text,
        fieldLabel: 'เวลารวม',
      );
      if (totalErr != null || parsedTotal == null) {
        _error = totalErr ?? 'เวลารวมไม่ถูกต้อง';
        return null;
      }
      totalSec = parsedTotal;
    }
    final List<DripRecipeStep> builtSteps = <DripRecipeStep>[];
    for (int i = 0; i < _steps.length; i++) {
      final int? atSec;
      if (_timeUnit == ProfileTimeInputUnit.seconds) {
        atSec = int.tryParse(_steps[i].atCtrl.text.trim());
        if (atSec == null) {
          _error = 'เวลาของขั้นที่ ${i + 1} ต้องเป็นตัวเลขจำนวนเต็ม (วินาที)';
          return null;
        }
      } else {
        final (int? parsedAt, String? atErr) = _parseMinSec(
          _steps[i].atMinCtrl.text,
          _steps[i].atSecCtrl.text,
          fieldLabel: 'เวลาของขั้นที่ ${i + 1}',
        );
        if (atErr != null || parsedAt == null) {
          _error = atErr ?? 'เวลาของขั้นที่ ${i + 1} ไม่ถูกต้อง';
          return null;
        }
        atSec = parsedAt;
      }
      final double? pourTo = double.tryParse(_steps[i].targetCtrl.text.trim());
      if (pourTo == null) {
        _error = 'เป้าสะสมของขั้นที่ ${i + 1} ต้องเป็นตัวเลข (g)';
        return null;
      }
      builtSteps.add(
        DripRecipeStep(
          atSec: atSec,
          pourToG: pourTo,
          tempC: null,
          action: _steps[i].actionCtrl.text.trim(),
        ),
      );
    }

    final DateTime now = (widget.clock ?? DateTime.now)();
    final String id =
        widget.initialProfile?.isCustom == true
            ? widget.initialProfile!.id
            : newCustomProfileId(now);
    final DripRecipe candidate = DripRecipe(
      id: id,
      brewerName: _nameCtrl.text.trim(),
      event: 'โปรไฟล์ของฉัน',
      dripper: widget.initialProfile?.dripper ?? 'V60',
      doseG: dose,
      waterG: water,
      ratio: dose > 0 ? water / dose : 0,
      tempC: _tempCtrl.text.trim(),
      totalSec: totalSec,
      grind: _grindCtrl.text.trim(),
      timingEstimated: false,
      steps: List<DripRecipeStep>.unmodifiable(builtSteps),
      noteTh: _noteCtrl.text.trim(),
      sources: const <String>['โปรไฟล์ของผู้ใช้'],
      isCustom: true,
    );
    final String? validationError = validateCustomRecipe(candidate);
    if (validationError != null) {
      _error = validationError;
      return null;
    }
    _error = null;
    return candidate;
  }

  void _save() {
    final DripRecipe? candidate = _buildCandidate();
    if (candidate == null) {
      setState(() {});
      return;
    }
    Navigator.of(context).pop(candidate);
  }

  @override
  Widget build(BuildContext context) {
    final BrewV3Appearance appearance = BrewV3Appearance.of(widget.background);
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
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 4, 12, 6),
                      child: Row(
                        children: <Widget>[
                          SizedBox(
                            width: 48,
                            height: 48,
                            child: BackButton(
                              key: const Key('profile-editor-back'),
                              color: appearance.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              widget.title,
                              key: const Key('profile-editor-title'),
                              style: BrewV3Typography.sans(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                color: appearance.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        key: const Key('profile-editor-list'),
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                        children: <Widget>[
                          _SectionCard(
                            appearance: appearance,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                _LabeledField(
                                  fieldKey: const Key('profile-field-name'),
                                  label: 'ชื่อโปรไฟล์',
                                  controller: _nameCtrl,
                                  hint: 'เช่น Morning V60 15g',
                                  appearance: appearance,
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: _LabeledField(
                                        fieldKey: const Key('profile-field-dose'),
                                        label: 'ผงกาแฟ (g)',
                                        controller: _doseCtrl,
                                        keyboardType: const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                        appearance: appearance,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _LabeledField(
                                        fieldKey: const Key('profile-field-water'),
                                        label: 'น้ำรวม (g)',
                                        controller: _waterCtrl,
                                        keyboardType: const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                        appearance: appearance,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: _LabeledField(
                                        fieldKey: const Key('profile-field-temp'),
                                        label: 'อุณหภูมิ (°C)',
                                        controller: _tempCtrl,
                                        hint: '92',
                                        appearance: appearance,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _TimeField(
                                        unit: _timeUnit,
                                        secFieldKey: const Key(
                                          'profile-field-total',
                                        ),
                                        minFieldKey: const Key(
                                          'profile-field-total-min',
                                        ),
                                        partSecFieldKey: const Key(
                                          'profile-field-total-sec',
                                        ),
                                        labelSeconds: 'เวลารวม (วินาที)',
                                        labelMinSec: 'เวลารวม (นาที:วิ)',
                                        secCtrl: _totalSecCtrl,
                                        minCtrl: _totalMinCtrl,
                                        partSecCtrl: _totalPartSecCtrl,
                                        previewSeconds: _currentTotalSeconds(),
                                        appearance: appearance,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                _LabeledField(
                                  fieldKey: const Key('profile-field-grind'),
                                  label: 'เบอร์บด',
                                  controller: _grindCtrl,
                                  hint: 'เช่น กลางค่อนข้างหยาบ',
                                  appearance: appearance,
                                ),
                                const SizedBox(height: 10),
                                _LabeledField(
                                  fieldKey: const Key('profile-field-note'),
                                  label: 'หมายเหตุ (ไม่บังคับ)',
                                  controller: _noteCtrl,
                                  hint: 'บันทึกเพิ่มเติม',
                                  appearance: appearance,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          _SectionCard(
                            appearance: appearance,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        'ขั้นการริน (${_steps.length} ขั้น)',
                                        style: BrewV3Typography.sans(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: appearance.textPrimary,
                                        ),
                                      ),
                                    ),
                                    TextButton.icon(
                                      key: const Key('profile-add-step'),
                                      onPressed: _addStep,
                                      icon: const Icon(Icons.add, size: 18),
                                      label: Text(
                                        'เพิ่มขั้น',
                                        style: BrewV3Typography.sans(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: appearance.accent,
                                        ),
                                      ),
                                      style: TextButton.styleFrom(
                                        foregroundColor: appearance.accent,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  alignment: WrapAlignment.spaceBetween,
                                  children: <Widget>[
                                    Text(
                                      _timeUnit == ProfileTimeInputUnit.seconds
                                          ? 'เวลา (วินาที) และเป้าสะสม (g) ต้องเพิ่มขึ้นตามลำดับ'
                                          : 'เวลา (นาที:วิ) และเป้าสะสม (g) ต้องเพิ่มขึ้นตามลำดับ',
                                      style: BrewV3Typography.sans(
                                        fontSize: 11,
                                        color: appearance.textLabel,
                                      ),
                                    ),
                                    _TimeUnitToggle(
                                      unit: _timeUnit,
                                      appearance: appearance,
                                      onChanged: _setTimeUnit,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                for (int i = 0; i < _steps.length; i++) ...<Widget>[
                                  if (i > 0)
                                    Divider(
                                      height: 16,
                                      color: appearance.chartBorder,
                                    ),
                                  _StepEditorRow(
                                    index: i,
                                    step: _steps[i],
                                    unit: _timeUnit,
                                    canRemove: _steps.length > 1,
                                    onRemove: () => _removeStep(i),
                                    appearance: appearance,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (_error != null) ...<Widget>[
                            const SizedBox(height: 10),
                            Container(
                              key: const Key('profile-editor-error'),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: BrewV3Colors.overTarget.withValues(
                                  alpha: 0.14,
                                ),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: BrewV3Colors.overTarget.withValues(
                                    alpha: 0.65,
                                  ),
                                ),
                              ),
                              child: Text(
                                _error!,
                                style: BrewV3Typography.sans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: appearance.isLight
                                      ? const Color(0xFF9E1C28)
                                      : const Color(0xFFFF8F97),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                      child: SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          key: const Key('profile-save-button'),
                          onPressed: _save,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: BrewV3Colors.accent,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            'บันทึกโปรไฟล์',
                            style: BrewV3Typography.sans(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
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
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.appearance, required this.child});

  final BrewV3Appearance appearance;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: appearance.chartCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: appearance.chartBorder),
      ),
      child: child,
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({
    required this.fieldKey,
    required this.label,
    required this.controller,
    required this.appearance,
    this.hint,
    this.keyboardType,
  });

  final Key fieldKey;
  final String label;
  final TextEditingController controller;
  final BrewV3Appearance appearance;
  final String? hint;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          style: BrewV3Typography.sans(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: appearance.textLabel,
          ),
        ),
        const SizedBox(height: 4),
        TextField(
          key: fieldKey,
          controller: controller,
          keyboardType: keyboardType,
          style: BrewV3Typography.sans(
            fontSize: 13.5,
            color: appearance.textPrimary,
          ),
          decoration: InputDecoration(
            isDense: true,
            hintText: hint,
            hintStyle: BrewV3Typography.sans(
              fontSize: 12.5,
              color: appearance.textLabel.withValues(alpha: 0.6),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 10,
            ),
            filled: true,
            fillColor: appearance.sheetButtonFill,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: appearance.chartBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: appearance.chartBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: appearance.accent, width: 1.4),
            ),
          ),
        ),
      ],
    );
  }
}

class _TimeUnitToggle extends StatelessWidget {
  const _TimeUnitToggle({
    required this.unit,
    required this.appearance,
    required this.onChanged,
  });

  final ProfileTimeInputUnit unit;
  final BrewV3Appearance appearance;
  final ValueChanged<ProfileTimeInputUnit> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('profile-time-unit-toggle'),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: appearance.sheetButtonFill,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: appearance.chartBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _TimeUnitSegment(
            segmentKey: const Key('profile-time-unit-sec'),
            label: 'วินาที',
            selected: unit == ProfileTimeInputUnit.seconds,
            appearance: appearance,
            onTap: () => onChanged(ProfileTimeInputUnit.seconds),
          ),
          _TimeUnitSegment(
            segmentKey: const Key('profile-time-unit-minsec'),
            label: 'นาที:วิ',
            selected: unit == ProfileTimeInputUnit.minutesSeconds,
            appearance: appearance,
            onTap: () => onChanged(ProfileTimeInputUnit.minutesSeconds),
          ),
        ],
      ),
    );
  }
}

class _TimeUnitSegment extends StatelessWidget {
  const _TimeUnitSegment({
    required this.segmentKey,
    required this.label,
    required this.selected,
    required this.appearance,
    required this.onTap,
  });

  final Key segmentKey;
  final String label;
  final bool selected;
  final BrewV3Appearance appearance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: segmentKey,
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? appearance.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          style: BrewV3Typography.sans(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            color: selected ? Colors.white : appearance.textLabel,
          ),
        ),
      ),
    );
  }
}

class _TimeField extends StatelessWidget {
  const _TimeField({
    required this.unit,
    required this.secFieldKey,
    required this.minFieldKey,
    required this.partSecFieldKey,
    required this.labelSeconds,
    required this.labelMinSec,
    required this.secCtrl,
    required this.minCtrl,
    required this.partSecCtrl,
    required this.previewSeconds,
    required this.appearance,
  });

  final ProfileTimeInputUnit unit;
  final Key secFieldKey;
  final Key minFieldKey;
  final Key partSecFieldKey;
  final String labelSeconds;
  final String labelMinSec;
  final TextEditingController secCtrl;
  final TextEditingController minCtrl;
  final TextEditingController partSecCtrl;
  final int? previewSeconds;
  final BrewV3Appearance appearance;

  InputDecoration _decoration(String hint) {
    return InputDecoration(
      isDense: true,
      hintText: hint,
      hintStyle: BrewV3Typography.sans(
        fontSize: 12.5,
        color: appearance.textLabel.withValues(alpha: 0.55),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      filled: true,
      fillColor: appearance.sheetButtonFill,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: appearance.chartBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: appearance.chartBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: appearance.accent, width: 1.4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int? preview = previewSeconds;
    final String? hintBadge;
    if (preview == null) {
      hintBadge = null;
    } else if (unit == ProfileTimeInputUnit.seconds) {
      hintBadge = preview >= 60 ? formatDripClock(preview) : null;
    } else {
      hintBadge = '$preview วิ';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            Flexible(
              child: Text(
                unit == ProfileTimeInputUnit.seconds
                    ? labelSeconds
                    : labelMinSec,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: BrewV3Typography.sans(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: appearance.textLabel,
                ),
              ),
            ),
            if (hintBadge != null) ...<Widget>[
              const SizedBox(width: 4),
              Text(
                '($hintBadge)',
                style: BrewV3Typography.sans(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: appearance.accent.withValues(alpha: 0.92),
                ).copyWith(
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        if (unit == ProfileTimeInputUnit.seconds)
          TextField(
            key: secFieldKey,
            controller: secCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
            ],
            style: BrewV3Typography.sans(
              fontSize: 13.5,
              color: appearance.textPrimary,
            ),
            decoration: _decoration('0'),
          )
        else
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: minFieldKey,
                  controller: minCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  textAlign: TextAlign.center,
                  style: BrewV3Typography.sans(
                    fontSize: 13.5,
                    color: appearance.textPrimary,
                  ),
                  decoration: _decoration('0'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  ':',
                  style: BrewV3Typography.sans(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: appearance.textPrimary,
                  ),
                ),
              ),
              Expanded(
                child: TextField(
                  key: partSecFieldKey,
                  controller: partSecCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  textAlign: TextAlign.center,
                  style: BrewV3Typography.sans(
                    fontSize: 13.5,
                    color: appearance.textPrimary,
                  ),
                  decoration: _decoration('00'),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _StepEditorRow extends StatelessWidget {
  const _StepEditorRow({
    required this.index,
    required this.step,
    required this.unit,
    required this.canRemove,
    required this.onRemove,
    required this.appearance,
  });

  final int index;
  final _EditableStep step;
  final ProfileTimeInputUnit unit;
  final bool canRemove;
  final VoidCallback onRemove;
  final BrewV3Appearance appearance;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              'ขั้นที่ ${index + 1}',
              style: BrewV3Typography.sans(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: appearance.textPrimary,
              ),
            ),
            const Spacer(),
            if (canRemove)
              IconButton(
                key: Key('profile-remove-step-$index'),
                onPressed: onRemove,
                icon: Icon(
                  Icons.delete_outline,
                  size: 18,
                  color: appearance.textLabel,
                ),
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
              ),
          ],
        ),
        Row(
          children: <Widget>[
            Expanded(
              child: _TimeField(
                unit: unit,
                secFieldKey: Key('profile-step-at-$index'),
                minFieldKey: Key('profile-step-at-min-$index'),
                partSecFieldKey: Key('profile-step-at-sec-$index'),
                labelSeconds: 'เวลา (วิ)',
                labelMinSec: 'เวลา (นาที:วิ)',
                secCtrl: step.atCtrl,
                minCtrl: step.atMinCtrl,
                partSecCtrl: step.atSecCtrl,
                previewSeconds: step.currentSeconds(unit),
                appearance: appearance,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _LabeledField(
                fieldKey: Key('profile-step-target-$index'),
                label: 'เป้าสะสม (g)',
                controller: step.targetCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                appearance: appearance,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        _LabeledField(
          fieldKey: Key('profile-step-action-$index'),
          label: 'ข้อความแนะนำ',
          controller: step.actionCtrl,
          appearance: appearance,
        ),
      ],
    );
  }
}
