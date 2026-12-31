import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';

import 'package:dropa/ui_v3/brew_v3_tokens.dart';

/// Loads real system fonts for the headless render harness.
///
/// `flutter test` ships a placeholder font (Ahem) that draws every glyph as a
/// box, so pixel screenshots need real font files. These are Windows system
/// fonts (Tahoma has Thai + Latin, Consolas for the scale display) and are
/// ONLY used by tests; the app itself uses the platform fonts. The reference
/// HTML asks for "Noto Sans Thai"/system-ui, which is not bundled in the
/// project, so Latin/Thai glyph shapes differ slightly from the target image.
Future<void> loadBrewV3TestFonts() async {
  final bool sans = await _loadFirstExistingFamily(
    'BrewTestSans',
    const <List<String>>[
      // Windows system fonts (Thai + Latin)
      <String>[r'C:\Windows\Fonts\tahoma.ttf', r'C:\Windows\Fonts\tahomabd.ttf'],
      // macOS system fonts (Codemagic CI / local macOS)
      <String>[
        '/System/Library/Fonts/Supplemental/Tahoma.ttf',
        '/System/Library/Fonts/Supplemental/Tahoma Bold.ttf',
      ],
      <String>['/System/Library/Fonts/Supplemental/Arial Unicode.ttf'],
      <String>['/System/Library/Fonts/Helvetica.ttc'],
    ],
  );
  final bool mono = await _loadFirstExistingFamily(
    'BrewTestMono',
    const <List<String>>[
      <String>[
        r'C:\Windows\Fonts\consola.ttf',
        r'C:\Windows\Fonts\consolab.ttf',
      ],
      <String>['/System/Library/Fonts/Supplemental/Courier New.ttf'],
      <String>['/System/Library/Fonts/Menlo.ttc'],
    ],
  );
  // Material icons (BackButton, expand chevrons) use the `MaterialIcons`
  // family; `flutter test` does not load it automatically, so the connect
  // page screenshots would show placeholder boxes. Load the SDK font when it
  // exists on this machine (test-only).
  await _loadMaterialIcons();
  if (sans) {
    BrewV3Typography.fontFamily = 'BrewTestSans';
  }
  if (mono) {
    BrewV3Typography.monoFontFamily = 'BrewTestMono';
  }
  addTearDown(() {
    BrewV3Typography.fontFamily = null;
    BrewV3Typography.monoFontFamily = 'monospace';
  });
}

Future<void> _loadMaterialIcons() async {
  final List<String> roots = <String>[
    if (Platform.environment['FLUTTER_ROOT'] != null)
      Platform.environment['FLUTTER_ROOT']!,
    // flutter_tester.exe lives in
    // <flutter>/bin/cache/artifacts/engine/windows-x64/.
    File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.parent
        .path,
  ];
  for (final String root in roots) {
    final File font = File(
      <String>[
        root,
        'bin',
        'cache',
        'artifacts',
        'material_fonts',
        'materialicons-regular.otf',
      ].join(Platform.pathSeparator),
    );
    if (font.existsSync()) {
      await _loadFamily('MaterialIcons', <String>[font.path]);
      return;
    }
  }
}

Future<bool> _loadFirstExistingFamily(
  String family,
  List<List<String>> candidateGroups,
) async {
  for (final List<String> group in candidateGroups) {
    final List<String> existing = group
        .where((String p) => File(p).existsSync())
        .toList();
    if (existing.isEmpty) continue;
    try {
      if (await _loadFamily(family, existing)) return true;
    } catch (_) {
      // Try next system font candidate group.
    }
  }
  return false;
}

Future<bool> _loadFamily(String family, List<String> paths) async {
  final FontLoader loader = FontLoader(family);
  bool added = false;
  for (final String path in paths) {
    final File file = File(path);
    if (!file.existsSync()) {
      continue;
    }
    final Uint8List bytes = await file.readAsBytes();
    loader.addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
    added = true;
  }
  if (!added) {
    return false;
  }
  await loader.load();
  return true;
}
