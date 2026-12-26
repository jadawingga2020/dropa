import 'package:material_ui/material_ui.dart';

import '../recipes/custom_profile_store.dart';
import '../recipes/drip_recipe.dart';
import 'brew_v3_appearance.dart';
import 'brew_v3_themes.dart';
import 'brew_v3_tokens.dart';
import 'brew_v3_view.dart';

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
    required String atSec,
    required String pourToG,
    required String action,
  }) : atCtrl = TextEditingController(text: atSec),
       targetCtrl = TextEditingController(text: pourToG),
       actionCtrl = TextEditingController(text: action);

  final TextEditingController atCtrl;
  final TextEditingController targetCtrl;
  final TextEditingController actionCtrl;

  void dispose() {
    atCtrl.dispose();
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
  late final TextEditingController _noteCtrl;
  late final List<_EditableStep> _steps;
  String? _error;

  @override
  void initState() {
    super.initState();
    final DripRecipe? initial = widget.initialProfile;
    _nameCtrl = TextEditingController(text: initial?.brewerName ?? '');
    _doseCtrl = TextEditingController(
      text: formatDripGrams(initial?.doseG ?? 15),
    );
    _waterCtrl = TextEditingController(
      text: formatDripGrams(initial?.waterG ?? 250),
    );
    _tempCtrl = TextEditingController(text: initial?.tempC ?? '92');
    _grindCtrl = TextEditingController(text: initial?.grind ?? 'ปานกลาง');
    _totalSecCtrl = TextEditingController(
      text: (initial?.totalSec ?? 160).toString(),
    );
    _noteCtrl = TextEditingController(text: initial?.noteTh ?? '');
    if (initial != null && initial.steps.isNotEmpty) {
      _steps = <_EditableStep>[
        for (final DripRecipeStep s in initial.steps)
          _EditableStep(
            atSec: s.atSec.toString(),
            pourToG: formatDripGrams(s.pourToG),
            action: s.action,
          ),
      ];
    } else {
      _steps = <_EditableStep>[
        _EditableStep(atSec: '0', pourToG: '50', action: 'บลูกาแฟ'),
        _EditableStep(atSec: '40', pourToG: '150', action: 'รินรอบที่ 2'),
        _EditableStep(atSec: '90', pourToG: '250', action: 'รินรอบสุดท้าย'),
      ];
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _doseCtrl.dispose();
    _waterCtrl.dispose();
    _tempCtrl.dispose();
    _grindCtrl.dispose();
    _totalSecCtrl.dispose();
    _noteCtrl.dispose();
    for (final _EditableStep step in _steps) {
      step.dispose();
    }
    super.dispose();
  }

  void _addStep() {
    final int nextAt = _steps.isEmpty
        ? 0
        : (int.tryParse(_steps.last.atCtrl.text.trim()) ?? 0) + 30;
    final double prevTarget = _steps.isEmpty
        ? 0
        : (double.tryParse(_steps.last.targetCtrl.text.trim()) ?? 0);
    final double water = double.tryParse(_waterCtrl.text.trim()) ?? prevTarget + 50;
    final double nextTarget = water > prevTarget ? water : prevTarget + 50;
    setState(() {
      _steps.add(
        _EditableStep(
          atSec: nextAt.toString(),
          pourToG: formatDripGrams(nextTarget),
          action: 'รินรอบที่ ${_steps.length + 1}',
        ),
      );
      _error = null;
    });
  }

  void _removeStep(int index) {
    if (_steps.length <= 1) {
      return;
    }
    setState(() {
      final _EditableStep removed = _steps.removeAt(index);
      removed.dispose();
      _error = null;
    });
  }

  DripRecipe? _buildCandidate() {
    final double? dose = double.tryParse(_doseCtrl.text.trim());
    final double? water = double.tryParse(_waterCtrl.text.trim());
    final int? totalSec = int.tryParse(_totalSecCtrl.text.trim());
    if (dose == null) {
      _error = 'ปริมาณผงกาแฟ (dose) ต้องเป็นตัวเลข';
      return null;
    }
    if (water == null) {
      _error = 'ปริมาณน้ำรวมต้องเป็นตัวเลข';
      return null;
    }
    if (totalSec == null) {
      _error = 'เวลารวมต้องเป็นจำนวนเต็ม (วินาที)';
      return null;
    }
    final List<DripRecipeStep> builtSteps = <DripRecipeStep>[];
    for (int i = 0; i < _steps.length; i++) {
      final int? atSec = int.tryParse(_steps[i].atCtrl.text.trim());
      final double? pourTo = double.tryParse(_steps[i].targetCtrl.text.trim());
      if (atSec == null) {
        _error = 'เวลาของขั้นที่ ${i + 1} ต้องเป็นตัวเลขจำนวนเต็ม (วินาที)';
        return null;
      }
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
                                      child: _LabeledField(
                                        fieldKey: const Key('profile-field-total'),
                                        label: 'เวลารวม (วินาที)',
                                        controller: _totalSecCtrl,
                                        keyboardType: TextInputType.number,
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
                                Text(
                                  'เวลา (วินาที) และเป้าสะสม (g) ต้องเพิ่มขึ้นตามลำดับ',
                                  style: BrewV3Typography.sans(
                                    fontSize: 11,
                                    color: appearance.textLabel,
                                  ),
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

class _StepEditorRow extends StatelessWidget {
  const _StepEditorRow({
    required this.index,
    required this.step,
    required this.canRemove,
    required this.onRemove,
    required this.appearance,
  });

  final int index;
  final _EditableStep step;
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
              child: _LabeledField(
                fieldKey: Key('profile-step-at-$index'),
                label: 'เวลา (วิ)',
                controller: step.atCtrl,
                keyboardType: TextInputType.number,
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
