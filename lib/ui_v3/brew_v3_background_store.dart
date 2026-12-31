import 'dart:io';
import 'dart:ui' show Color;

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'brew_v3_themes.dart';

/// Persistence boundary for the v3 Brew screen: the chosen background
/// (one of the 10 themes, a gallery photo, or a custom colour) and the lamp
/// state (`docs/DROPA_THEMES.md`).
///
/// The production implementation ([DeviceBrewBackgroundStore]) uses
/// `image_picker`, `path_provider` and `shared_preferences`. Tests inject an
/// in-memory fake so no platform plugin is needed.
abstract class BrewBackgroundStore {
  /// Persisted lamp state, or null when nothing was saved yet.
  Future<bool?> loadLightOn();

  Future<void> saveLightOn(bool value);

  /// Restores the persisted background choice. Returns null when nothing was
  /// saved yet; a gallery photo whose copied file has disappeared falls back
  /// to the default theme ([BrewBackgroundSelection.studioBlack]).
  Future<BrewBackgroundSelection?> loadBackground();

  /// Persists [selection] as the current background. Switching away from a
  /// gallery photo deletes its copied file (best effort).
  Future<void> saveBackground(BrewBackgroundSelection selection);

  /// Opens the gallery, copies the chosen photo into app storage, remembers
  /// it as the selected background and returns the
  /// [BrewBackgroundSelection.image] with the copied file path. Returns null
  /// when the user cancels.
  Future<BrewBackgroundSelection?> pickAndSaveBackgroundImage();
}

/// Real device implementation (Android / iOS).
class DeviceBrewBackgroundStore implements BrewBackgroundStore {
  DeviceBrewBackgroundStore({
    ImagePicker? picker,
    Future<Directory> Function()? documentsDirectory,
  }) : _picker = picker ?? ImagePicker(),
       _docsDir = documentsDirectory ?? getApplicationDocumentsDirectory;

  static const String lightKey = 'brew_v3_light_on';
  static const String modeKey = 'brew_v3_background_mode';
  static const String themeKey = 'brew_v3_background_theme';
  static const String customColorKey = 'brew_v3_background_custom_color';
  static const String backgroundFileKey = 'brew_v3_background_file';

  static const String _modeTheme = 'theme';
  static const String _modeImage = 'image';
  static const String _modeCustom = 'custom';

  static const Set<String> _allowedExtensions = <String>{
    'jpg',
    'jpeg',
    'png',
    'webp',
    'heic',
  };

  final ImagePicker _picker;
  final Future<Directory> Function() _docsDir;

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  File _fileIn(Directory dir, String name) =>
      File('${dir.path}${Platform.pathSeparator}$name');

  @override
  Future<bool?> loadLightOn() async {
    return (await _prefs).getBool(lightKey);
  }

  @override
  Future<void> saveLightOn(bool value) async {
    await (await _prefs).setBool(lightKey, value);
  }

  @override
  Future<BrewBackgroundSelection?> loadBackground() async {
    final SharedPreferences prefs = await _prefs;
    final String? mode = prefs.getString(modeKey);

    if (mode == _modeCustom) {
      final int? argb = prefs.getInt(customColorKey);
      return argb == null
          ? BrewBackgroundSelection.studioBlack
          : BrewBackgroundSelection.custom(Color(argb));
    }

    if (mode == _modeTheme) {
      final int? id = prefs.getInt(themeKey);
      return BrewBackgroundSelection.theme(id ?? kBrewV3DefaultThemeId);
    }

    // Image mode, plus a migration path for photo-only preferences written
    // before the theme picker existed (`mode` absent, file key present).
    final String? name = prefs.getString(backgroundFileKey);
    final bool imageMode =
        mode == _modeImage ||
        (mode == null && name != null && name.isNotEmpty);
    if (imageMode) {
      final String? path = await _existingImagePath(name);
      if (path != null) {
        return BrewBackgroundSelection.image(path);
      }
      // The copied photo disappeared (e.g. restored preferences): forget the
      // image and fall back to the default theme, as documented.
      await prefs.remove(backgroundFileKey);
      await prefs.setString(modeKey, _modeTheme);
      await prefs.setInt(themeKey, kBrewV3DefaultThemeId);
      return BrewBackgroundSelection.studioBlack;
    }

    if (mode == null) {
      return null;
    }
    // Unknown/corrupt theme preference: stay on the default theme.
    return BrewBackgroundSelection.studioBlack;
  }

  @override
  Future<void> saveBackground(BrewBackgroundSelection selection) async {
    final SharedPreferences prefs = await _prefs;
    final String? previousName = prefs.getString(backgroundFileKey);

    switch (selection.mode) {
      case BrewBackgroundMode.theme:
        await prefs.setString(modeKey, _modeTheme);
        await prefs.setInt(themeKey, selection.themeId);
        await prefs.remove(backgroundFileKey);
        await _deletePreviousImage(previousName, keepName: null);
      case BrewBackgroundMode.custom:
        await prefs.setString(modeKey, _modeCustom);
        await prefs.setInt(customColorKey, selection.customColor.toARGB32());
        await prefs.remove(backgroundFileKey);
        await _deletePreviousImage(previousName, keepName: null);
      case BrewBackgroundMode.image:
        final String? path = selection.imagePath;
        if (path == null || path.isEmpty) {
          // Nothing to point at: treat as the default theme instead of
          // persisting a broken image selection.
          await prefs.setString(modeKey, _modeTheme);
          await prefs.setInt(themeKey, kBrewV3DefaultThemeId);
          await prefs.remove(backgroundFileKey);
          await _deletePreviousImage(previousName, keepName: null);
          return;
        }
        final String name = _baseName(path);
        if (!_isSafeSingleFileName(name)) {
          await prefs.setString(modeKey, _modeTheme);
          await prefs.setInt(themeKey, kBrewV3DefaultThemeId);
          await prefs.remove(backgroundFileKey);
          await _deletePreviousImage(previousName, keepName: null);
          return;
        }
        await prefs.setString(modeKey, _modeImage);
        await prefs.setString(backgroundFileKey, name);
        await _deletePreviousImage(previousName, keepName: name);
    }
  }

  @override
  Future<BrewBackgroundSelection?> pickAndSaveBackgroundImage() async {
    final XFile? picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 2160,
      imageQuality: 92,
    );
    if (picked == null) {
      return null;
    }

    final List<int> bytes = await picked.readAsBytes();
    const int maxBackgroundBytes = 25 * 1024 * 1024;
    if (bytes.isEmpty || bytes.length > maxBackgroundBytes) {
      return null;
    }
    final Directory dir = await _docsDir();
    final SharedPreferences prefs = await _prefs;
    final String? previousName = prefs.getString(backgroundFileKey);

    final String extension = _safeExtension(picked.name);
    final String name =
        'brew_background_${DateTime.now().millisecondsSinceEpoch}.$extension';
    final File file = _fileIn(dir, name);
    await file.writeAsBytes(bytes, flush: true);

    await prefs.setString(backgroundFileKey, name);
    await prefs.setString(modeKey, _modeImage);
    await _deletePreviousImage(previousName, keepName: name);
    return BrewBackgroundSelection.image(file.path);
  }

  static bool _isSafeSingleFileName(String name) {
    if (name.isEmpty || name == '.' || name == '..') {
      return false;
    }
    if (name.contains('/') || name.contains('\\') || name.contains('..')) {
      return false;
    }
    return true;
  }

  Future<String?> _existingImagePath(String? name) async {
    if (name == null || !_isSafeSingleFileName(name)) {
      return null;
    }
    final Directory dir = await _docsDir();
    final File file = _fileIn(dir, name);
    return await file.exists() ? file.path : null;
  }

  Future<void> _deletePreviousImage(
    String? previousName, {
    required String? keepName,
  }) async {
    if (previousName == null ||
        !_isSafeSingleFileName(previousName) ||
        previousName == keepName) {
      return;
    }
    await _deleteQuietly(_fileIn(await _docsDir(), previousName));
  }

  static String _baseName(String path) {
    final int slash = path.lastIndexOf(RegExp(r'[\\/]'));
    return slash < 0 ? path : path.substring(slash + 1);
  }

  static String _safeExtension(String fileName) {
    final int dot = fileName.lastIndexOf('.');
    if (dot < 0 || dot == fileName.length - 1) {
      return 'jpg';
    }
    final String ext = fileName.substring(dot + 1).toLowerCase();
    return _allowedExtensions.contains(ext) ? ext : 'jpg';
  }

  static Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Deleting an old copy is best-effort; never block changing themes.
    }
  }
}

/// Persists whether the Brew screen uses the photorealistic Option C studio
/// scene (`true`) or the classic vector scene (`false`). Kept separate from
/// [BrewBackgroundStore] so existing test fakes stay unchanged.
abstract class BrewSceneStyleStore {
  Future<bool?> loadUseStudioStyle();

  Future<void> saveUseStudioStyle(bool value);
}

class SharedPreferencesBrewSceneStyleStore implements BrewSceneStyleStore {
  const SharedPreferencesBrewSceneStyleStore();

  static const String studioStyleKey = 'brew_v3_studio_style';

  @override
  Future<bool?> loadUseStudioStyle() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getBool(studioStyleKey);
  }

  @override
  Future<void> saveUseStudioStyle(bool value) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(studioStyleKey, value);
  }
}
