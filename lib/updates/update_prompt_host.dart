import 'package:material_ui/material_ui.dart';

import '../ui_v3/brew_v3_appearance.dart';
import 'update_controller.dart';
import 'update_dialog.dart';

/// Watches an [UpdateController] and presents [showUpdateDialog] when:
///
///  * an available update has not been dismissed for this version (automatic
///    startup check or manual "อัปเดตแอป" check), or
///  * a manual check finished up-to-date or with an error.
///
/// The host lives inside `MaterialApp.home` so its context sits under the app
/// Navigator and the dialog inherits the DROPA theme.
class UpdatePromptHost extends StatefulWidget {
  const UpdatePromptHost({
    super.key,
    required this.controller,
    required this.appearanceBuilder,
    required this.child,
  });

  final UpdateController controller;

  /// Returns the current appearance so the dialog matches the selected
  /// background theme at the moment it opens.
  final BrewV3Appearance Function() appearanceBuilder;

  final Widget child;

  @override
  State<UpdatePromptHost> createState() => _UpdatePromptHostState();
}

class _UpdatePromptHostState extends State<UpdatePromptHost> {
  bool _dialogOpen = false;
  bool _checkScheduled = false;

  /// Version label already prompted in this session. Reset whenever the
  /// automatic prompt condition clears (e.g. after "ไว้ทีหลัง") so a later
  /// manual check can surface the same version again.
  String? _promptedVersion;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    _scheduleCheck();
  }

  @override
  void didUpdateWidget(UpdatePromptHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _promptedVersion = null;
      _scheduleCheck();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    _scheduleCheck();
  }

  void _scheduleCheck() {
    if (_checkScheduled) return;
    _checkScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkScheduled = false;
      if (!mounted) return;
      _maybeShowDialog();
    });
    // The controller is not a widget, so nothing else would request a frame
    // while the app is idle; without this the post-frame check could wait
    // until the next unrelated redraw.
    WidgetsBinding.instance.scheduleFrame();
  }

  bool _shouldShow() {
    final UpdateController c = widget.controller;
    if (c.shouldAutoPrompt) {
      final String? label = c.availableUpdate?.versionLabel;
      if (label != _promptedVersion) return true;
    }
    return c.manualFeedbackPending;
  }

  Future<void> _maybeShowDialog() async {
    if (!mounted || _dialogOpen) return;
    final UpdateController c = widget.controller;
    if (!_shouldShow()) return;

    _dialogOpen = true;
    if (c.shouldAutoPrompt) {
      _promptedVersion = c.availableUpdate?.versionLabel;
    }
    c.acknowledgeManualFeedback();

    await showUpdateDialog(
      context,
      c,
      appearance: widget.appearanceBuilder(),
    );

    if (!mounted) return;
    _dialogOpen = false;
    if (!c.shouldAutoPrompt) {
      _promptedVersion = null;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
