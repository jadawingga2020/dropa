import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dropa/brew/scale_mode.dart';
import 'package:dropa/main.dart';
import 'package:dropa/ui_v3/brew_v3_view.dart';
import 'package:dropa/updates/app_update.dart';
import 'package:dropa/updates/update_controller.dart';
import 'package:dropa/updates/update_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ble/fake_ble_gateway.dart';

const String _v2Digest =
    'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

Map<String, dynamic> _releaseJson({
  String tag = 'v2',
  String name = 'DROPA v2 (1.1.0)',
  String assetName = 'Dropa-v2.apk',
  String digest = 'sha256:$_v2Digest',
}) {
  return <String, dynamic>{
    'tag_name': tag,
    'name': name,
    'html_url': 'https://github.com/jadawingga2020/dropa/releases/tag/$tag',
    'body': 'Release notes',
    'published_at': '2026-12-27T00:00:00Z',
    'assets': <Map<String, dynamic>>[
      <String, dynamic>{
        'name': assetName,
        'browser_download_url':
            'https://github.com/jadawingga2020/dropa/releases/download/$tag/$assetName',
        'size': 1024,
        'digest': digest,
      },
    ],
  };
}

UpdateInfo _info({int build = 2, String label = 'v2', String? digest}) {
  return UpdateInfo(
    versionLabel: label,
    title: 'DROPA $label',
    notes: 'Release notes',
    releaseUrl: 'https://github.com/jadawingga2020/dropa/releases/tag/$label',
    tagName: label,
    buildNumber: build,
    semanticVersion: const <int>[1, 1, 0],
    apkAsset: ReleaseAsset(
      name: 'Dropa-v2.apk',
      downloadUrl:
          'https://github.com/jadawingga2020/dropa/releases/download/v2/Dropa-v2.apk',
      sizeBytes: 1024,
      sha256: digest ?? _v2Digest,
    ),
  );
}

class _StubClient extends http.BaseClient {
  _StubClient(this.handler);

  final Future<http.StreamedResponse> Function(http.BaseRequest request)
  handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      handler(request);
}

class _FakePlatform implements UpdatePlatform {
  _FakePlatform({required this.isAndroid, this.isIOS = false});

  @override
  final bool isAndroid;

  @override
  final bool isIOS;

  final List<String> openedUrls = <String>[];
  final List<String> installedPaths = <String>[];
  bool openedPermissionSettings = false;
  ApkInstallResult installResult = ApkInstallResult.started;

  @override
  Future<void> openUrl(String url) async {
    openedUrls.add(url);
  }

  @override
  Future<ApkInstallResult> installApk(String path) async {
    installedPaths.add(path);
    return installResult;
  }

  @override
  Future<void> openInstallPermissionSettings() async {
    openedPermissionSettings = true;
  }
}

class _FakeService extends AppUpdateService {
  _FakeService({this.latest});

  UpdateInfo? latest;
  String downloadPath = '/cache/updates/Dropa-v2.apk';
  Object? fetchError;
  Object? downloadError;
  int fetchCount = 0;
  int downloadCount = 0;

  @override
  String get releasesPageUrl =>
      'https://github.com/jadawingga2020/dropa/releases/latest';

  @override
  Future<UpdateInfo?> fetchLatest({
    required String currentVersion,
    required int currentBuild,
  }) async {
    fetchCount++;
    if (fetchError != null) throw fetchError!;
    return latest;
  }

  @override
  Future<String> downloadApk(
    UpdateInfo info, {
    void Function(double progress)? onProgress,
  }) async {
    downloadCount++;
    onProgress?.call(0.5);
    if (downloadError != null) throw downloadError!;
    onProgress?.call(1.0);
    return downloadPath;
  }
}

Future<UpdateController> _createController(
  _FakePlatform platform,
  _FakeService service, {
  SharedPreferences? prefs,
}) async {
  final SharedPreferences resolvedPrefs =
      prefs ?? await SharedPreferences.getInstance();
  final UpdateController controller = UpdateController(
    service: service,
    platform: platform,
    currentVersion: '1.0.0',
    currentBuildNumber: 1,
    prefs: resolvedPrefs,
  );
  addTearDown(controller.dispose);
  return controller;
}

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('release parsing', () {
    test('parses tag, build, semantic version and APK digest', () {
      final UpdateInfo info = UpdateInfo.fromGitHub(_releaseJson())!;

      expect(info.versionLabel, 'v2');
      expect(info.buildNumber, 2);
      expect(info.semanticVersion, <int>[1, 1, 0]);
      expect(info.apkName, 'Dropa-v2.apk');
      expect(info.sha256, _v2Digest);
      expect(info.apkSize, 1024);
      expect(info.releaseUrl, contains('/tag/v2'));
    });

    test('prefers universal APK and ignores non-APK assets', () {
      final Map<String, dynamic> json = _releaseJson();
      json['assets'] = <Map<String, dynamic>>[
        <String, dynamic>{
          'name': 'Dropa-arm64.apk',
          'browser_download_url': 'https://example.com/arm64.apk',
          'size': 10,
          'digest': 'sha256:$_v2Digest',
        },
        <String, dynamic>{
          'name': 'Dropa-universal.apk',
          'browser_download_url': 'https://example.com/universal.apk',
          'size': 20,
          'digest': 'sha256:$_v2Digest',
        },
        <String, dynamic>{
          'name': 'release.zip',
          'browser_download_url': 'https://example.com/release.zip',
          'size': 30,
        },
      ];

      final UpdateInfo info = UpdateInfo.fromGitHub(json)!;
      expect(info.apkName, 'Dropa-universal.apk');
      expect(info.apkUrl, 'https://example.com/universal.apk');
    });

    test('falls back to the canonical DROPA releases URL', () {
      final Map<String, dynamic> json = _releaseJson()..remove('html_url');
      final UpdateInfo info = UpdateInfo.fromGitHub(json)!;
      expect(
        info.releaseUrl,
        'https://github.com/jadawingga2020/dropa/releases/latest',
      );
    });

    test('isTrustedUpdateUrl enforces HTTPS and GitHub hosts', () {
      expect(
        isTrustedUpdateUrl(
          'https://github.com/jadawingga2020/dropa/releases/download/v5/Dropa-v5.apk',
        ),
        isTrue,
      );
      expect(
        isTrustedUpdateUrl(
          'https://objects.githubusercontent.com/github-production-release-asset/123',
        ),
        isTrue,
      );
      expect(
        isTrustedUpdateUrl(
          'http://github.com/jadawingga2020/dropa/releases/download/v5/Dropa-v5.apk',
        ),
        isFalse,
      );
      expect(
        isTrustedUpdateUrl('https://evil.example/Dropa-v5.apk'),
        isFalse,
      );
      expect(
        isTrustedUpdateUrl(
          'https://objects.githubusercontent.com/file.apk',
          allowObjectHosts: false,
        ),
        isFalse,
      );
      expect(
        isTrustedUpdateUrl('https://fakegithub.com/Dropa-v5.apk'),
        isFalse,
      );
    });
  });

  group('version comparison', () {
    test('compares build numbers first', () {
      final UpdateInfo newer = UpdateInfo.fromGitHub(
        _releaseJson(tag: 'v2'),
      )!;
      final UpdateInfo same = UpdateInfo.fromGitHub(
        _releaseJson(tag: 'v1'),
      )!;
      final UpdateInfo older = UpdateInfo.fromGitHub(
        _releaseJson(tag: 'v0'),
      )!;

      expect(
        isNewerRelease(newer, currentVersion: '1.0.0', currentBuild: 1),
        isTrue,
      );
      expect(
        isNewerRelease(same, currentVersion: '1.0.0', currentBuild: 1),
        isFalse,
      );
      expect(
        isNewerRelease(older, currentVersion: '1.0.0', currentBuild: 1),
        isFalse,
      );
    });

    test('falls back to semantic versions when no build number exists', () {
      final UpdateInfo newer = UpdateInfo.fromGitHub(
        _releaseJson(
          tag: 'release-2027',
          name: 'DROPA 1.1.0',
          assetName: 'Dropa-release.apk',
        ),
      )!;
      final UpdateInfo older = UpdateInfo.fromGitHub(
        _releaseJson(
          tag: 'release-2026',
          name: 'DROPA 0.9.9',
          assetName: 'Dropa-release.apk',
        ),
      )!;

      expect(newer.buildNumber, isNull);
      expect(
        isNewerRelease(newer, currentVersion: '1.0.0', currentBuild: 1),
        isTrue,
      );
      expect(
        isNewerRelease(older, currentVersion: '1.0.0', currentBuild: 1),
        isFalse,
      );
    });
  });

  group('AppUpdateService', () {
    test('fetchLatest returns update info for a newer release', () async {
      final MockClient client = MockClient((http.Request request) async {
        expect(request.url.toString(), contains('/releases/latest'));
        expect(request.url.host, 'api.github.com');
        expect(
          request.url.path,
          '/repos/jadawingga2020/dropa/releases/latest',
        );
        expect(request.headers['User-Agent'], 'DROPA/1.0.0');
        return http.Response(jsonEncode(_releaseJson()), 200);
      });
      final AppUpdateService service = AppUpdateService(client: client);

      final UpdateInfo? info = await service.fetchLatest(
        currentVersion: '1.0.0',
        currentBuild: 1,
      );

      expect(info, isNotNull);
      expect(info!.versionLabel, 'v2');
      expect(info.apkName, 'Dropa-v2.apk');
      service.dispose();
    });

    test('fetchLatest returns null when already on the latest build', () async {
      final MockClient client = MockClient(
        (_) async => http.Response(jsonEncode(_releaseJson(tag: 'v1')), 200),
      );
      final AppUpdateService service = AppUpdateService(client: client);

      final UpdateInfo? info = await service.fetchLatest(
        currentVersion: '1.0.0',
        currentBuild: 1,
      );

      expect(info, isNull);
      service.dispose();
    });

    test('fetchLatest returns null for a 404 (no releases yet)', () async {
      final MockClient client = MockClient(
        (_) async => http.Response('{"message":"Not Found"}', 404),
      );
      final AppUpdateService service = AppUpdateService(client: client);

      expect(
        await service.fetchLatest(currentVersion: '1.0.0', currentBuild: 1),
        isNull,
      );
      service.dispose();
    });

    test('fetchLatest surfaces server errors', () async {
      final MockClient client = MockClient(
        (_) async => http.Response('nope', 500),
      );
      final AppUpdateService service = AppUpdateService(client: client);

      await expectLater(
        service.fetchLatest(currentVersion: '1.0.0', currentBuild: 1),
        throwsA(isA<UpdateException>()),
      );
      service.dispose();
    });

    test(
      'downloadApk writes the file, reports progress and verifies SHA-256',
      () async {
        final List<int> bytes = List<int>.generate(1024, (int i) => i % 251);
        final String digest = sha256.convert(bytes).toString();
        final List<List<int>> chunks = <List<int>>[
          bytes.sublist(0, 256),
          bytes.sublist(256, 512),
          bytes.sublist(512, 768),
          bytes.sublist(768),
        ];
        final Directory tempDir = await Directory.systemTemp.createTemp(
          'dropa_update_',
        );
        addTearDown(() async {
          if (await tempDir.exists()) await tempDir.delete(recursive: true);
        });

        final _StubClient client = _StubClient((http.BaseRequest request) async {
          expect(
            request.url.toString(),
            'https://github.com/jadawingga2020/dropa/releases/download/v2/Dropa-v2.apk',
          );
          expect(request.headers['User-Agent'], 'DROPA/v2');
          return http.StreamedResponse(
            Stream<List<int>>.fromIterable(chunks),
            200,
            contentLength: bytes.length,
          );
        });
        final AppUpdateService service = AppUpdateService(
          client: client,
          tempDirectoryProvider: () async => tempDir,
        );
        final UpdateInfo info = _info(digest: digest);
        final List<double> progress = <double>[];

        final String path = await service.downloadApk(
          info,
          onProgress: progress.add,
        );

        final File file = File(path);
        expect(await file.exists(), isTrue);
        expect(await file.readAsBytes(), bytes);
        expect(await File('$path.part').exists(), isFalse);
        expect(progress, isNotEmpty);
        expect(progress.last, 1.0);
        expect(progress.length, greaterThan(1));
      },
    );

    test(
      'downloadApk rejects a checksum mismatch and deletes the partial file',
      () async {
        final List<int> bytes = List<int>.filled(64, 7);
        final Directory tempDir = await Directory.systemTemp.createTemp(
          'dropa_update_',
        );
        addTearDown(() async {
          if (await tempDir.exists()) await tempDir.delete(recursive: true);
        });
        final _StubClient client = _StubClient((_) async {
          return http.StreamedResponse(
            Stream<List<int>>.value(bytes),
            200,
            contentLength: bytes.length,
          );
        });
        final AppUpdateService service = AppUpdateService(
          client: client,
          tempDirectoryProvider: () async => tempDir,
        );

        await expectLater(
          service.downloadApk(_info()),
          throwsA(
            isA<UpdateException>().having(
              (UpdateException e) => e.message,
              'message',
              contains('checksum'),
            ),
          ),
        );

        final Directory updatesDir = Directory('${tempDir.path}/updates');
        if (await updatesDir.exists()) {
          expect(await updatesDir.list().toList(), isEmpty);
        }
      },
    );

    test(
      'downloadApk blocks redirects to untrusted non-GitHub hosts',
      () async {
        final Directory tempDir = await Directory.systemTemp.createTemp(
          'dropa_update_',
        );
        addTearDown(() async {
          if (await tempDir.exists()) await tempDir.delete(recursive: true);
        });
        final _StubClient client = _StubClient((_) async {
          return http.StreamedResponse(
            const Stream<List<int>>.empty(),
            302,
            headers: <String, String>{
              'location': 'https://evil.example/fake.apk',
            },
          );
        });
        final AppUpdateService service = AppUpdateService(
          client: client,
          tempDirectoryProvider: () async => tempDir,
        );

        await expectLater(
          service.downloadApk(_info()),
          throwsA(
            isA<UpdateException>().having(
              (UpdateException e) => e.message,
              'message',
              contains('Untrusted'),
            ),
          ),
        );
      },
    );
  });

  group('UpdateController', () {
    test('Android downloads, installs and tracks progress', () async {
      final _FakePlatform platform = _FakePlatform(isAndroid: true);
      final _FakeService service = _FakeService(latest: _info());
      final UpdateController controller = await _createController(
        platform,
        service,
      );

      final List<UpdateStatus> statuses = <UpdateStatus>[];
      controller.addListener(() => statuses.add(controller.status));

      await controller.checkForUpdate();
      expect(controller.status, UpdateStatus.available);
      expect(controller.shouldAutoPrompt, isTrue);
      expect(controller.currentDisplayVersion, '1.0.0 · v1');

      await controller.downloadAndInstall();

      expect(service.downloadCount, 1);
      expect(platform.installedPaths, <String>['/cache/updates/Dropa-v2.apk']);
      expect(controller.downloadedPath, '/cache/updates/Dropa-v2.apk');
      expect(controller.progress, 1.0);
      expect(controller.status, UpdateStatus.installPrompted);
      expect(statuses, contains(UpdateStatus.downloading));
      expect(statuses, contains(UpdateStatus.readyToInstall));
    });

    test('requests install permission, then retries installation', () async {
      final _FakePlatform platform = _FakePlatform(isAndroid: true)
        ..installResult = ApkInstallResult.permissionRequired;
      final _FakeService service = _FakeService(latest: _info());
      final UpdateController controller = await _createController(
        platform,
        service,
      );

      await controller.checkForUpdate();
      await controller.downloadAndInstall();
      expect(controller.status, UpdateStatus.permissionRequired);

      await controller.openInstallPermissionSettings();
      expect(platform.openedPermissionSettings, isTrue);
      expect(controller.status, UpdateStatus.readyToInstall);

      platform.installResult = ApkInstallResult.started;
      await controller.installDownloaded();
      expect(controller.status, UpdateStatus.installPrompted);
      expect(platform.installedPaths.length, 2);
    });

    test('iOS opens the release page instead of installing an APK', () async {
      final _FakePlatform platform = _FakePlatform(
        isAndroid: false,
        isIOS: true,
      );
      final _FakeService service = _FakeService(latest: _info());
      final UpdateController controller = await _createController(
        platform,
        service,
      );

      await controller.checkForUpdate();
      await controller.downloadAndInstall();

      expect(service.downloadCount, 0);
      expect(platform.installedPaths, isEmpty);
      expect(platform.openedUrls, <String>[
        'https://github.com/jadawingga2020/dropa/releases/tag/v2',
      ]);
    });

    test('dismissing a version stops automatic prompts', () async {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final _FakePlatform platform = _FakePlatform(isAndroid: true);
      final _FakeService service = _FakeService(latest: _info());
      final UpdateController controller = await _createController(
        platform,
        service,
        prefs: prefs,
      );

      await controller.checkForUpdate();
      expect(controller.shouldAutoPrompt, isTrue);
      await controller.dismissPrompt();
      expect(controller.shouldAutoPrompt, isFalse);
      expect(
        prefs.getString(UpdateController.dismissedVersionKey),
        'v2',
      );
    });

    test('silent failures stay quiet while manual checks show an error', () async {
      final _FakePlatform platform = _FakePlatform(isAndroid: true);
      final _FakeService service = _FakeService()
        ..fetchError = const UpdateException('offline');
      final UpdateController controller = await _createController(
        platform,
        service,
      );

      await controller.checkForUpdate(silent: true);
      expect(controller.status, UpdateStatus.idle);
      expect(controller.shouldShowPrompt, isFalse);

      await controller.checkForUpdate();
      expect(controller.status, UpdateStatus.error);
      expect(controller.errorMessage, 'offline');
      expect(controller.manualFeedbackPending, isTrue);
      expect(controller.shouldShowPrompt, isTrue);
      controller.acknowledgeManualFeedback();
      expect(controller.shouldShowPrompt, isFalse);
    });

    test('silent checks are cached for an hour; manual checks bypass', () async {
      final _FakePlatform platform = _FakePlatform(isAndroid: true);
      final _FakeService service = _FakeService();
      final UpdateController controller = await _createController(
        platform,
        service,
      );

      await controller.checkForUpdate(silent: true);
      await controller.checkForUpdate(silent: true);
      expect(service.fetchCount, 1);
      expect(controller.status, UpdateStatus.upToDate);
      expect(controller.manualFeedbackPending, isFalse);

      await controller.checkForUpdate();
      expect(service.fetchCount, 2);
      expect(controller.status, UpdateStatus.upToDate);
      expect(controller.manualFeedbackPending, isTrue);
    });

    test('manual check clears a previous dismissal and prompts again', () async {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final _FakePlatform platform = _FakePlatform(isAndroid: true);
      final _FakeService service = _FakeService(latest: _info());
      final UpdateController controller = await _createController(
        platform,
        service,
        prefs: prefs,
      );

      await controller.checkForUpdate();
      await controller.dismissPrompt();
      expect(controller.shouldAutoPrompt, isFalse);

      await controller.checkForUpdate();
      expect(controller.status, UpdateStatus.available);
      expect(controller.shouldAutoPrompt, isTrue);
      expect(
        prefs.getString(UpdateController.dismissedVersionKey),
        isNull,
      );
    });

    test('download failures surface an error state', () async {
      final _FakePlatform platform = _FakePlatform(isAndroid: true);
      final _FakeService service = _FakeService(latest: _info())
        ..downloadError = const UpdateException('network dropped');
      final UpdateController controller = await _createController(
        platform,
        service,
      );

      await controller.checkForUpdate();
      await controller.downloadAndInstall();

      expect(controller.status, UpdateStatus.error);
      expect(controller.errorMessage, 'network dropped');
    });
  });

  group('update dialog', () {
    testWidgets('offers Later and persists the dismissal', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final _FakePlatform platform = _FakePlatform(isAndroid: true);
      final _FakeService service = _FakeService(latest: _info());
      final UpdateController controller = await _createController(
        platform,
        service,
        prefs: prefs,
      );
      await controller.checkForUpdate();

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (BuildContext context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showUpdateDialog(context, controller),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await _settle(tester);

      expect(find.byKey(const Key('update-dialog')), findsOneWidget);
      expect(find.text('มีอัปเดต · v2'), findsOneWidget);
      expect(find.byKey(const Key('update-dialog-progress')), findsNothing);

      await tester.tap(find.byKey(const Key('update-dialog-later')));
      await _settle(tester);

      expect(find.byKey(const Key('update-dialog')), findsNothing);
      expect(controller.shouldAutoPrompt, isFalse);
      expect(prefs.getString(UpdateController.dismissedVersionKey), 'v2');
    });

    testWidgets('Android primary action downloads and opens the installer', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final _FakePlatform platform = _FakePlatform(isAndroid: true);
      final _FakeService service = _FakeService(latest: _info());
      final UpdateController controller = await _createController(
        platform,
        service,
      );
      await controller.checkForUpdate();

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (BuildContext context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showUpdateDialog(context, controller),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await _settle(tester);

      expect(find.text('อัปเดตเป็น v2'), findsOneWidget);
      await tester.tap(find.byKey(const Key('update-dialog-primary')));
      await _settle(tester);

      expect(platform.installedPaths, <String>['/cache/updates/Dropa-v2.apk']);
      expect(
        find.text('ทำตามตัวติดตั้งของระบบเพื่ออัปเดตให้เสร็จ'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('update-dialog-close')));
      await _settle(tester);
      expect(find.byKey(const Key('update-dialog')), findsNothing);
    });

    testWidgets('iOS primary action opens the release page', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final _FakePlatform platform = _FakePlatform(
        isAndroid: false,
        isIOS: true,
      );
      final _FakeService service = _FakeService(latest: _info());
      final UpdateController controller = await _createController(
        platform,
        service,
      );
      await controller.checkForUpdate();

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (BuildContext context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showUpdateDialog(context, controller),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await _settle(tester);

      expect(find.text('เปิดหน้า Release'), findsOneWidget);
      await tester.tap(find.byKey(const Key('update-dialog-primary')));
      await _settle(tester);

      expect(find.byKey(const Key('update-dialog')), findsNothing);
      expect(platform.openedUrls, <String>[
        'https://github.com/jadawingga2020/dropa/releases/tag/v2',
      ]);
    });
  });

  group('DropaApp update integration', () {
    testWidgets(
      'available update auto-prompts over the Brew screen; Later dismisses it',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(430, 960));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final _FakePlatform platform = _FakePlatform(isAndroid: true);
        final _FakeService service = _FakeService(latest: _info());
        final UpdateController controller = await _createController(
          platform,
          service,
        );
        final FakeBleGateway gw = FakeBleGateway();
        addTearDown(gw.dispose);

        await tester.pumpWidget(
          DropaApp(
            bleGateway: gw,
            bleExportStore: FakeBleExportStore(),
            initialScaleMode: ScaleMode.plainScale,
            updateController: controller,
          ),
        );
        await _settle(tester);
        expect(find.byType(BrewV3View), findsOneWidget);
        expect(find.byKey(const Key('update-dialog')), findsNothing);

        // Same call main() makes silently at startup.
        await controller.checkForUpdate(silent: true);
        await _settle(tester);

        expect(find.byKey(const Key('update-dialog')), findsOneWidget);
        expect(find.text('มีอัปเดต · v2'), findsOneWidget);

        await tester.tap(find.byKey(const Key('update-dialog-later')));
        await _settle(tester);

        expect(find.byKey(const Key('update-dialog')), findsNothing);
        expect(controller.shouldAutoPrompt, isFalse);
        expect(find.byType(BrewV3View), findsOneWidget);
      },
    );

    testWidgets(
      'mode sheet has an "อัปเดตแอป" entry that checks and reports up-to-date '
      'or available outcomes',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(430, 1200));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final _FakePlatform platform = _FakePlatform(isAndroid: true);
        final _FakeService service = _FakeService();
        final UpdateController controller = await _createController(
          platform,
          service,
        );
        final FakeBleGateway gw = FakeBleGateway();
        addTearDown(gw.dispose);

        await tester.pumpWidget(
          DropaApp(
            bleGateway: gw,
            bleExportStore: FakeBleExportStore(),
            initialScaleMode: ScaleMode.plainScale,
            updateController: controller,
          ),
        );
        await _settle(tester);

        // Open the mode sheet from the top-left pill.
        await tester.tap(find.byKey(const Key('brew-connect-button')));
        await _settle(tester);
        expect(find.byKey(const Key('scale-mode-sheet')), findsOneWidget);
        expect(find.byKey(const Key('sheet-check-updates')), findsOneWidget);
        expect(
          find.textContaining('ติดตั้งอยู่ 1.0.0 · v1'),
          findsOneWidget,
        );

        // Manual check with no newer release reports up-to-date.
        await tester.ensureVisible(
          find.byKey(const Key('sheet-check-updates')),
        );
        await tester.tap(find.byKey(const Key('sheet-check-updates')));
        await _settle(tester);

        expect(service.fetchCount, 1);
        expect(controller.status, UpdateStatus.upToDate);
        expect(find.byKey(const Key('update-dialog')), findsOneWidget);
        expect(find.text('คุณใช้เวอร์ชันล่าสุดแล้ว'), findsOneWidget);

        await tester.tap(find.byKey(const Key('update-dialog-close')));
        await _settle(tester);
        expect(find.byKey(const Key('update-dialog')), findsNothing);

        // Now a newer release exists; the same entry surfaces it.
        service.latest = _info(build: 2, label: 'v2');
        await tester.tap(find.byKey(const Key('brew-connect-button')));
        await _settle(tester);
        await tester.ensureVisible(
          find.byKey(const Key('sheet-check-updates')),
        );
        await tester.tap(find.byKey(const Key('sheet-check-updates')));
        await _settle(tester);

        expect(service.fetchCount, 2);
        expect(controller.status, UpdateStatus.available);
        expect(find.byKey(const Key('update-dialog')), findsOneWidget);
        expect(find.text('มีอัปเดต · v2'), findsOneWidget);
        expect(find.text('อัปเดตเป็น v2'), findsOneWidget);
      },
    );

    testWidgets('without an update controller the update entry is hidden', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(430, 960));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final FakeBleGateway gw = FakeBleGateway();
      addTearDown(gw.dispose);

      await tester.pumpWidget(
        DropaApp(
          bleGateway: gw,
          bleExportStore: FakeBleExportStore(),
          initialScaleMode: ScaleMode.plainScale,
        ),
      );
      await _settle(tester);

      await tester.tap(find.byKey(const Key('brew-connect-button')));
      await _settle(tester);
      expect(find.byKey(const Key('scale-mode-sheet')), findsOneWidget);
      expect(find.byKey(const Key('sheet-check-updates')), findsNothing);
    });
  });
}
