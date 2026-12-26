import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_update.dart';

enum UpdateStatus {
  idle,
  checking,
  upToDate,
  available,
  downloading,
  readyToInstall,
  permissionRequired,
  installPrompted,
  error,
}

/// Coordinates update checks, APK downloads, and the platform installer.
///
/// Automatic startup checks are silent: failures stay quiet and the result is
/// cached in [prefs] for [silentCheckInterval] so relaunching the app does not
/// hammer the unauthenticated GitHub API. Manual checks (from the mode sheet)
/// always hit the network, show errors, and re-open the update dialog even if
/// the user previously chose "ไว้ทีหลัง".
class UpdateController extends ChangeNotifier {
  UpdateController({
    required this.service,
    required this.platform,
    required this.currentVersion,
    required this.currentBuildNumber,
    this.prefs,
  });

  static const String dismissedVersionKey = 'dropa.update.dismissedVersion';
  static const String lastCheckKey = 'dropa.update.lastCheck';
  static const Duration silentCheckInterval = Duration(hours: 1);

  final AppUpdateService service;
  final UpdatePlatform platform;
  final SharedPreferences? prefs;

  final String currentVersion;
  final int currentBuildNumber;

  UpdateStatus _status = UpdateStatus.idle;
  UpdateInfo? _availableUpdate;
  double? _progress;
  String? _errorMessage;
  String? _downloadedPath;

  /// Set when a manual check ended without an available update (up to date or
  /// error) so the update dialog host can still show feedback to the user.
  bool _manualFeedbackPending = false;

  UpdateStatus get status => _status;
  UpdateInfo? get availableUpdate => _availableUpdate;
  double? get progress => _progress;
  String? get errorMessage => _errorMessage;
  String? get downloadedPath => _downloadedPath;

  /// True when a manual check finished up-to-date or with an error and the UI
  /// has not yet acknowledged it.
  bool get manualFeedbackPending => _manualFeedbackPending;

  bool get isAndroid => platform.isAndroid;
  bool get isIOS => platform.isIOS;
  bool get isBusy =>
      _status == UpdateStatus.checking || _status == UpdateStatus.downloading;

  String get releasesPageUrl => service.releasesPageUrl;

  String get currentDisplayVersion {
    if (currentBuildNumber > 0) {
      return '$currentVersion · v$currentBuildNumber';
    }
    return currentVersion;
  }

  bool get shouldAutoPrompt {
    final UpdateInfo? info = _availableUpdate;
    if (info == null || _status != UpdateStatus.available) return false;
    final String? dismissed = prefs?.getString(dismissedVersionKey);
    return dismissed != info.versionLabel;
  }

  bool get shouldShowPrompt =>
      shouldAutoPrompt || _manualFeedbackPending;

  /// Marks the pending manual feedback as shown. Automatic "update available"
  /// prompts remain governed by [shouldAutoPrompt] and the dismissed version.
  void acknowledgeManualFeedback() {
    if (!_manualFeedbackPending) return;
    _manualFeedbackPending = false;
  }

  Future<void> checkForUpdate({bool silent = false}) async {
    if (isBusy) return;
    if (silent && _recentlyChecked()) return;

    _status = UpdateStatus.checking;
    _errorMessage = null;
    _manualFeedbackPending = false;
    notifyListeners();

    try {
      final UpdateInfo? info = await service.fetchLatest(
        currentVersion: currentVersion,
        currentBuild: currentBuildNumber,
      );
      _availableUpdate = info;
      _status = info == null ? UpdateStatus.upToDate : UpdateStatus.available;
      await prefs?.setInt(
        lastCheckKey,
        DateTime.now().millisecondsSinceEpoch,
      );
      if (!silent) {
        if (info != null) {
          // A manual check should always surface the available update, even
          // when the user chose "ไว้ทีหลัง" for this version before.
          await prefs?.remove(dismissedVersionKey);
        } else {
          _manualFeedbackPending = true;
        }
      }
    } catch (error) {
      if (silent) {
        _status = UpdateStatus.idle;
      } else {
        _errorMessage = _messageOf(error);
        _status = UpdateStatus.error;
        _manualFeedbackPending = true;
      }
    }
    notifyListeners();
  }

  bool _recentlyChecked() {
    final int? last = prefs?.getInt(lastCheckKey);
    if (last == null) return false;
    final int elapsed = DateTime.now().millisecondsSinceEpoch - last;
    return elapsed >= 0 && elapsed < silentCheckInterval.inMilliseconds;
  }

  /// Downloads the new APK (Android) and opens the system installer.
  ///
  /// On iOS this opens the release page instead, because iOS does not allow
  /// an app to install an unsigned IPA on its own.
  Future<void> downloadAndInstall() async {
    if (_status == UpdateStatus.downloading) return;
    final UpdateInfo? info = _availableUpdate;
    if (info == null) {
      await checkForUpdate();
      return;
    }
    if (!platform.isAndroid || info.apkAsset == null) {
      await openReleasePage();
      return;
    }

    _errorMessage = null;
    _downloadedPath = null;
    _progress = 0;
    _status = UpdateStatus.downloading;
    notifyListeners();

    try {
      final String path = await service.downloadApk(info, onProgress: (double value) {
        _progress = value;
        notifyListeners();
      });
      _downloadedPath = path;
      _status = UpdateStatus.readyToInstall;
      notifyListeners();
      await installDownloaded();
    } catch (error) {
      _errorMessage = _messageOf(error);
      _status = UpdateStatus.error;
      notifyListeners();
    }
  }

  Future<void> installDownloaded() async {
    final String? path = _downloadedPath;
    if (path == null) {
      await downloadAndInstall();
      return;
    }
    if (!platform.isAndroid) {
      await openReleasePage();
      return;
    }

    try {
      final ApkInstallResult result = await platform.installApk(path);
      switch (result) {
        case ApkInstallResult.started:
          _status = UpdateStatus.installPrompted;
        case ApkInstallResult.permissionRequired:
          _status = UpdateStatus.permissionRequired;
        case ApkInstallResult.failed:
          _errorMessage = 'Could not open the Android installer.';
          _status = UpdateStatus.error;
      }
    } catch (error) {
      _errorMessage = _messageOf(error);
      _status = UpdateStatus.error;
    }
    notifyListeners();
  }

  Future<void> openInstallPermissionSettings() async {
    if (!platform.isAndroid) return;
    try {
      await platform.openInstallPermissionSettings();
      if (_status == UpdateStatus.permissionRequired) {
        _status = UpdateStatus.readyToInstall;
        notifyListeners();
      }
    } catch (error) {
      _errorMessage = _messageOf(error);
      _status = UpdateStatus.error;
      notifyListeners();
    }
  }

  Future<void> openReleasePage() async {
    final String url = _availableUpdate?.releaseUrl ?? releasesPageUrl;
    try {
      await platform.openUrl(url);
    } catch (error) {
      _errorMessage = _messageOf(error);
      _status = UpdateStatus.error;
      notifyListeners();
    }
  }

  Future<void> dismissPrompt() async {
    final String? label = _availableUpdate?.versionLabel;
    if (label != null) {
      await prefs?.setString(dismissedVersionKey, label);
    }
    _manualFeedbackPending = false;
    notifyListeners();
  }

  String _messageOf(Object error) {
    if (error is UpdateException) return error.message;
    return error.toString();
  }
}
