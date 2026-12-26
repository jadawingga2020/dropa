import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ble/ble_connect_controller.dart';
import 'ble/ble_device_store.dart';
import 'ble/ble_export.dart';
import 'ble/ble_gateway.dart';
import 'ble/universal_ble_gateway.dart';
import 'brew/brew_history_store.dart';
import 'brew/scale_mode.dart';
import 'guided/guided_services.dart';
import 'recipes/custom_profile_store.dart';
import 'ui_v3/brew_v3_appearance.dart';
import 'ui_v3/brew_v3_background_store.dart';
import 'ui_v3/brew_v3_screen.dart';
import 'ui_v3/brew_v3_themes.dart';
import 'ui_v3/brew_v3_tokens.dart';
import 'ui_v3/scale_mode_pages.dart';
import 'updates/app_update.dart';
import 'updates/update_controller.dart';
import 'updates/update_prompt_host.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } catch (_) {
    // Update caching/dismissal is optional; updates still work without prefs.
  }

  // Version shown to the update checker. Falls back to the pubspec version
  // when platform info is unavailable (e.g. headless test harnesses).
  String currentVersion = '1.0.0';
  int currentBuild = 1;
  try {
    final PackageInfo info = await PackageInfo.fromPlatform();
    if (info.version.isNotEmpty) currentVersion = info.version;
    currentBuild = int.tryParse(info.buildNumber) ?? currentBuild;
  } catch (_) {
    // Keep the pubspec fallback.
  }

  final UpdateController updates = UpdateController(
    service: AppUpdateService(),
    platform: MethodChannelUpdatePlatform(),
    currentVersion: currentVersion,
    currentBuildNumber: currentBuild,
    prefs: prefs,
  );

  runApp(DropaApp(updateController: updates));
  unawaited(updates.checkForUpdate(silent: true));
}

/// DROPA application shell.
///
/// Phase 1 currently exposes the UI v3 Brew screen
/// (`docs/ui_v3/DROPA_UI_V3_SPEC.md`). Real Scale Mode is the default and
/// stays honest/offline until the Brewing Engine exists; Demo Mode is opt-in
/// and clearly labelled.
///
/// The single app-level [BleConnectController] is created here and lives for
/// the whole app session. The connect page only observes it, so leaving that
/// page never drops the scale connection; only an explicit user disconnect
/// (or closing the app) ends it.
class DropaApp extends StatefulWidget {
  const DropaApp({
    super.key,
    this.bleGateway,
    this.bleExportStore,
    this.bleRememberedDeviceStore,
    this.customProfileStore,
    this.brewHistoryStore,
    this.voiceSpeaker,
    this.scaleModeStore,
    this.initialScaleMode,
    this.wakeLock,
    this.updateController,
  });

  /// Injectable BLE boundary for tests; defaults to the universal_ble gateway.
  final BleGateway? bleGateway;

  /// Injectable export boundary for tests; defaults to the device + share sheet.
  final BleExportStore? bleExportStore;

  /// Injectable remembered-device store for tests; defaults to shared_preferences.
  final BleRememberedDeviceStore? bleRememberedDeviceStore;

  /// Injectable custom profile store for tests.
  final CustomProfileStore? customProfileStore;

  /// Injectable brew history store for tests.
  final BrewHistoryStore? brewHistoryStore;

  /// Injectable TTS speaker for tests.
  final GuidedSpeaker? voiceSpeaker;

  /// Injectable scale-mode store; null defaults to SharedPreferences.
  final ScaleModeStore? scaleModeStore;

  /// When set, skips the first-launch picker and opens directly in this mode.
  final ScaleMode? initialScaleMode;

  /// Injectable screen wake-lock boundary; defaults to `wakelock_plus`.
  final GuidedWakeLock? wakeLock;

  /// In-app update controller created by [main] and owned for the app's
  /// lifetime. When null (most existing widget tests / standalone harnesses)
  /// the automatic update prompt and the "อัปเดตแอป" menu entry are disabled.
  final UpdateController? updateController;

  @override
  State<DropaApp> createState() => _DropaAppState();
}

class _DropaAppState extends State<DropaApp> with WidgetsBindingObserver {
  late final BleConnectController _bleController;
  late final ScaleModeStore _modeStore;
  late final GuidedWakeLock _wakeLock;
  ScaleMode? _selectedMode;
  bool _modeLoaded = false;
  BrewBackgroundSelection _pickerBg = BrewBackgroundSelection.studioBlack;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _wakeLock = widget.wakeLock ?? WakelockPlusGuidedWakeLock();
    _modeStore =
        widget.scaleModeStore ?? const SharedPreferencesScaleModeStore();
    _selectedMode = widget.initialScaleMode;
    _modeLoaded = widget.initialScaleMode != null;
    _bleController = BleConnectController(
      gateway: widget.bleGateway ?? UniversalBleGateway(),
      exportStore: widget.bleExportStore ?? const DeviceBleExportStore(),
      rememberedDeviceStore: widget.bleRememberedDeviceStore,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(_setWakeLock(true));
      if (_modeLoaded) {
        if (_selectedMode == ScaleMode.bluetooth) {
          unawaited(_bleController.autoConnectIfRemembered());
        }
      } else {
        unawaited(_loadInitialMode());
      }
    });
  }

  Future<void> _setWakeLock(bool enabled) async {
    try {
      if (enabled) {
        await _wakeLock.enable();
      } else {
        await _wakeLock.disable();
      }
    } catch (_) {
      // Keeping the screen on is best-effort (e.g. headless widget tests).
    }
  }

  Future<void> _loadInitialMode() async {
    ScaleMode? loaded;
    try {
      loaded = await _modeStore.loadMode();
    } catch (_) {
      loaded = null;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _selectedMode = loaded;
      _modeLoaded = true;
    });
    if (loaded == ScaleMode.bluetooth) {
      unawaited(_bleController.autoConnectIfRemembered());
    }
    // Load theme background separately so a slow/missing plugin never delays
    // showing the first-launch mode picker.
    unawaited(() async {
      try {
        final BrewBackgroundSelection? bg = await DeviceBrewBackgroundStore()
            .loadBackground();
        if (mounted && bg != null) {
          setState(() => _pickerBg = bg);
        }
      } catch (_) {
        // Keep default studio black backdrop.
      }
    }());
  }

  void _onModePicked(ScaleMode mode) {
    setState(() {
      _selectedMode = mode;
      _modeLoaded = true;
    });
    unawaited(_modeStore.saveMode(mode));
    if (mode == ScaleMode.bluetooth) {
      unawaited(_bleController.autoConnectIfRemembered());
    } else {
      _bleController.pauseAutoSearch();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      unawaited(_setWakeLock(true));
      if (_selectedMode == ScaleMode.bluetooth) {
        unawaited(_bleController.autoConnectIfRemembered());
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      // Release wake lock only when actually leaving the foreground so
      // transient system shades/overlays do not flicker the flag.
      if (state != AppLifecycleState.inactive) {
        unawaited(_setWakeLock(false));
      }
      // Stop periodic scans while backgrounded; resume restarts them.
      _bleController.pauseAutoSearch();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_setWakeLock(false));
    _bleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget home = !_modeLoaded
        ? Scaffold(
            backgroundColor: _pickerBg.baseColor,
            body: const Center(
              child: CircularProgressIndicator(color: BrewV3Colors.accent),
            ),
          )
        : (_selectedMode == null
              ? ScaleModePickerPage(
                  background: _pickerBg,
                  onSelect: _onModePicked,
                )
              : BrewV3Screen(
                  bleController: _bleController,
                  scaleModeStore: _modeStore,
                  initialScaleMode: _selectedMode,
                  onScaleModeChanged: (ScaleMode m) {
                    if (mounted) {
                      setState(() => _selectedMode = m);
                    }
                  },
                  customProfileStore: widget.customProfileStore,
                  brewHistoryStore: widget.brewHistoryStore,
                  voiceSpeaker: widget.voiceSpeaker,
                  updateController: widget.updateController,
                  onBackgroundChanged: (BrewBackgroundSelection selection) {
                    // Keep the update dialog themed like the Brew screen.
                    _pickerBg = selection;
                  },
                ));
    final UpdateController? updates = widget.updateController;
    return MaterialApp(
      title: 'DROPA',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        scaffoldBackgroundColor: BrewV3Colors.bg,
        colorScheme: const ColorScheme.dark(
          primary: BrewV3Colors.accent,
          surface: BrewV3Colors.bg,
        ),
      ),
      home: updates == null
          ? home
          : UpdatePromptHost(
              controller: updates,
              appearanceBuilder: () => BrewV3Appearance.of(_pickerBg),
              child: home,
            ),
    );
  }
}
