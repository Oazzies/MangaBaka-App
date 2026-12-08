import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/features/updates/services/update_service.dart';
import 'package:mangabaka_app/features/updates/models/app_release.dart';
import 'package:mangabaka_app/features/updates/models/release_asset_policy.dart';

Map<String, dynamic> _releaseJson({
  String tag = 'v99.0.0',
  bool draft = false,
  bool prerelease = false,
  List<Map<String, dynamic>>? assets,
}) =>
    {
      'tag_name': tag,
      'name': 'Release $tag',
      'body': 'Changelog',
      'html_url': 'https://github.com/example/repo/releases/tag/$tag',
      'draft': draft,
      'prerelease': prerelease,
      'published_at': '2026-01-01T00:00:00Z',
      'assets': assets ?? [],
    };

/// Serves [body] as the release list; `/latest` answers like GitHub, with the
/// newest release that is neither a draft nor a pre-release, or 404.
http.Response _respond(int status, Object body, http.BaseRequest request) {
  if (request.url.path.endsWith('/latest') && body is List) {
    final stable = body.cast<Map<String, dynamic>>().where(
      (r) => r['draft'] != true && r['prerelease'] != true,
    );
    return stable.isEmpty
        ? http.Response(jsonEncode({'message': 'Not Found'}), 404)
        : http.Response(jsonEncode(stable.first), status);
  }
  final perPage = int.tryParse(request.url.queryParameters['per_page'] ?? '');
  final page = body is List && perPage != null ? body.take(perPage).toList() : body;
  return http.Response(jsonEncode(page), status,
      headers: {'content-type': 'application/json'});
}

http.Client _clientWith(int status, Object body) =>
    MockClient((request) async => _respond(status, body, request));

class _PubspecBundle extends CachingAssetBundle {
  final String pubspec;

  _PubspecBundle(this.pubspec);

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(utf8.encode(pubspec));
}

void main() {
  group('UpdateService.fetchLatestRelease', () {
    test('returns release on 200', () async {
      final client = _clientWith(200, [_releaseJson()]);
      final svc = UpdateService(client: client);
      final release = await svc.fetchLatestRelease();
      expect(release, isNotNull);
      expect(release!.tagName, 'v99.0.0');
      svc.dispose();
    });

    test('skips draft releases', () async {
      final client = _clientWith(200, [
        _releaseJson(tag: 'v99.0.0', draft: true),
        _releaseJson(tag: 'v98.0.0'),
      ]);
      final svc = UpdateService(client: client);
      final release = await svc.fetchLatestRelease();
      expect(release?.tagName, 'v98.0.0');
      svc.dispose();
    });

    test('returns null on non-200', () async {
      final client = _clientWith(500, {'error': 'server error'});
      final svc = UpdateService(client: client);
      final release = await svc.fetchLatestRelease();
      expect(release, isNull);
      svc.dispose();
    });

    test('returns null on network error', () async {
      final client = MockClient((_) async => throw const SocketException('no network'));
      final svc = UpdateService(client: client);
      final release = await svc.fetchLatestRelease();
      expect(release, isNull);
      svc.dispose();
    });

    test('returns null when list is empty', () async {
      final client = _clientWith(200, <dynamic>[]);
      final svc = UpdateService(client: client);
      final release = await svc.fetchLatestRelease();
      expect(release, isNull);
      svc.dispose();
    });
  });

  group('UpdateService.checkForUpdate', () {
    setUp(() => AppConstants.loadAppVersion(_PubspecBundle('version: 1.0.0+1')));

    test('returns release when newer than installed', () async {
      final client = _clientWith(200, [_releaseJson(tag: 'v99.0.0')]);
      final svc = UpdateService(client: client);
      final result = await svc.checkForUpdate();
      expect(result, isNotNull);
      svc.dispose();
    });

    test('returns null when same as installed', () async {
      final client = _clientWith(200, [_releaseJson(tag: 'v0.1.0')]);
      final svc = UpdateService(client: client);
      final result = await svc.checkForUpdate();
      expect(result, isNull);
      svc.dispose();
    });

    test('returns null while the installed version is unknown', () async {
      await AppConstants.loadAppVersion(_PubspecBundle('name: app'));
      final client = _clientWith(200, [_releaseJson(tag: 'v99.0.0')]);
      final svc = UpdateService(client: client);
      final result = await svc.checkForUpdate();
      expect(result, isNull);
      svc.dispose();
    });
  });

  group('UpdateService.shouldPrompt', () {
    test('returns true only once per instance', () {
      final client = MockClient((_) async => throw UnimplementedError());
      final svc = UpdateService(client: client);
      expect(svc.shouldPrompt(), isTrue);
      expect(svc.shouldPrompt(), isFalse);
      expect(svc.shouldPrompt(), isFalse);
      svc.dispose();
    });
  });

  group('UpdateService pre-releases', () {
    test('a stable build finds the newest stable release behind many '
        'pre-releases', () async {
      final requested = <Uri>[];
      final releases = [
        for (var i = 9; i > 0; i--)
          _releaseJson(tag: 'v99.1.0-beta.$i', prerelease: true),
        _releaseJson(tag: 'v99.0.0'),
      ];
      final svc = UpdateService(
        client: MockClient((request) async {
          requested.add(request.url);
          return _respond(200, releases, request);
        }),
      );
      expect((await svc.fetchLatestRelease())!.tagName, 'v99.0.0');
      expect(requested.single.path, endsWith('/releases/latest'));
      svc.dispose();
    });

    test('a stable build is not offered a pre-release', () async {
      final svc = UpdateService(
        client: _clientWith(200, [
          _releaseJson(tag: 'v99.1.0-beta.1', prerelease: true),
          _releaseJson(tag: 'v99.0.0'),
        ]),
      );
      expect((await svc.fetchLatestRelease())!.tagName, 'v99.0.0');
      expect(
        (await svc.fetchLatestRelease(includePrereleases: true))!.tagName,
        'v99.1.0-beta.1',
      );
      svc.dispose();
    });
  });

  group('ReleaseAssetPolicy.pickApk', () {
    ReleaseAsset apk(String name) =>
        ReleaseAsset(name: name, downloadUrl: '', size: 0);
    final apks = [
      apk('app-x86_64-release.apk'),
      apk('app-x86-release.apk'),
      apk('app-arm64-v8a-release.apk'),
      apk('app-release.apk'),
    ];

    test('matches whole ABI tokens', () {
      expect(ReleaseAssetPolicy.pickApk(apks, ['x86']).name,
          'app-x86-release.apk');
      expect(ReleaseAssetPolicy.pickApk(apks, ['arm64-v8a']).name,
          'app-arm64-v8a-release.apk');
    });

    test('an AppImage goes to the release page instead', () {
      expect(ReleaseAssetPolicy.opensReleasePage(apk('MangaBaka.AppImage')),
          isTrue);
      expect(ReleaseAssetPolicy.opensReleasePage(apk('mangabaka.deb')),
          isFalse);
    });

    test('falls back to the universal build', () {
      expect(ReleaseAssetPolicy.pickApk(apks, ['mips']).name,
          'app-release.apk');
    });
  });

  group('UpdateService.selectAssetForPlatform', () {
    AppRelease releaseWithAssets(List<Map<String, dynamic>> assets) =>
        AppRelease.fromJson(_releaseJson(tag: 'v1.0.0', assets: assets));

    test('returns null for empty asset list', () async {
      final client = MockClient((_) async => throw UnimplementedError());
      final svc = UpdateService(client: client);
      final release = releaseWithAssets([]);
      final asset = await svc.selectAssetForPlatform(release);
      expect(asset, isNull);
      svc.dispose();
    });

    if (Platform.isLinux) {
      test('selects AppImage on Linux when available', () async {
        final client = MockClient((_) async => throw UnimplementedError());
        final svc = UpdateService(client: client);
        final release = releaseWithAssets([
          {
            'name': 'linux-mangabaka-app-v1.0.0.tar.gz',
            'browser_download_url': 'https://example.com/app.tar.gz',
            'size': 100,
          },
          {
            'name': 'linux-mangabaka-app-v1.0.0.AppImage',
            'browser_download_url': 'https://example.com/app.AppImage',
            'size': 200,
          },
        ]);
        final asset = await svc.selectAssetForPlatform(release);
        expect(asset, isNotNull);
        expect(asset!.name, 'linux-mangabaka-app-v1.0.0.AppImage');
        svc.dispose();
      });

      test('falls back to deb/rpm on Linux if no AppImage', () async {
        final client = MockClient((_) async => throw UnimplementedError());
        final svc = UpdateService(client: client);
        final release = releaseWithAssets([
          {
            'name': 'linux-mangabaka-app-v1.0.0.deb',
            'browser_download_url': 'https://example.com/app.deb',
            'size': 150,
          },
        ]);
        final asset = await svc.selectAssetForPlatform(release);
        expect(asset, isNotNull);
        expect(asset!.name, 'linux-mangabaka-app-v1.0.0.deb');
        svc.dispose();
      });
    }
  });
}
