import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/features/updates/models/app_release.dart';
import 'package:mangabaka_app/features/updates/services/update_service.dart';

const _release = AppRelease(
  tagName: 'v9.9.9',
  name: 'v9.9.9',
  body: '',
  htmlUrl: '',
  draft: false,
  prerelease: false,
  assets: [],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late int downloads;
  final payload = List<int>.generate(4096, (i) => i % 251);
  final payloadSha = sha256.convert(payload).toString();

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('mb_update_test');
    downloads = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tempDir.path,
    );
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      null,
    );
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  UpdateService serviceServing(List<int> body) => UpdateService(
        requireSignature: false,
        client: MockClient((_) async {
          downloads++;
          return http.Response.bytes(body, 200);
        }),
      );

  ReleaseAsset asset({String? sha}) => ReleaseAsset(
        name: 'windows-mangabaka-app-v9.9.9-setup.exe',
        downloadUrl: 'https://github.com/Oazzies/MangaBaka-App/releases/download/v9.9.9/setup.exe',
        size: payload.length,
        sha256: sha,
      );

  test('refuses an asset without a published checksum before downloading',
      () async {
    final svc = serviceServing(payload);

    await expectLater(
      svc.downloadAsset(_release, asset()),
      throwsA(isA<UpdateIntegrityException>()
          .having((e) => e.code, 'code', 'CHECKSUM_MISSING')),
    );
    expect(downloads, 0);
    expect(tempDir.listSync(), isEmpty);
  });

  test('returns the file when its checksum matches', () async {
    final svc = serviceServing(payload);

    final file = await svc.downloadAsset(_release, asset(sha: payloadSha));

    expect(await file.readAsBytes(), payload);
  });

  test('deletes a file whose checksum does not match', () async {
    final tampered = [...payload]..[0] ^= 0xff;
    final svc = serviceServing(tampered);

    await expectLater(
      svc.downloadAsset(_release, asset(sha: payloadSha)),
      throwsA(isA<UpdateIntegrityException>()
          .having((e) => e.code, 'code', 'CHECKSUM_MISMATCH')),
    );
    expect(tempDir.listSync(), isEmpty);
  });

  test('never places the file outside the temp directory', () async {
    final svc = serviceServing(payload);
    final hostile = ReleaseAsset(
      name: '../../evil.exe',
      downloadUrl: 'https://github.com/Oazzies/MangaBaka-App/releases/download/v9.9.9/evil.exe',
      size: payload.length,
      sha256: payloadSha,
    );

    final file = await svc.downloadAsset(_release, hostile);

    expect(file.parent.parent.path, tempDir.path);
    expect(file.uri.pathSegments.last, 'evil.exe');
  });

  test('downloads into a fresh folder of its own', () async {
    final svc = serviceServing(payload);

    final first = await svc.downloadAsset(_release, asset(sha: payloadSha));
    final second = await svc.downloadAsset(_release, asset(sha: payloadSha));

    expect(first.parent.path, isNot(second.parent.path));
    expect(first.parent.parent.path, tempDir.path);
  });

  test('refuses a download URL outside the project releases', () async {
    final svc = serviceServing(payload);
    for (final url in [
      'http://github.com/Oazzies/MangaBaka-App/releases/download/v1/a.exe',
      'https://github.com/someone/else/releases/download/v1/a.exe',
      'https://example.test/a.exe',
    ]) {
      final untrusted = ReleaseAsset(
        name: 'a.exe',
        downloadUrl: url,
        size: payload.length,
        sha256: payloadSha,
      );
      await expectLater(svc.downloadAsset(_release, untrusted), throwsA(anything));
    }
    expect(downloads, 0);
  });

  test('follows a redirect to the asset host but not elsewhere', () async {
    UpdateService redirectingTo(String location) => UpdateService(
          requireSignature: false,
          client: MockClient((request) async {
            downloads++;
            if (request.url.host == 'github.com') {
              return http.Response('', 302, headers: {'location': location});
            }
            return http.Response.bytes(payload, 200);
          }),
        );

    final ok = await redirectingTo(
      'https://release-assets.githubusercontent.com/x/setup.exe',
    ).downloadAsset(_release, asset(sha: payloadSha));
    expect(await ok.readAsBytes(), payload);

    downloads = 0;
    await expectLater(
      redirectingTo('https://evil.example/setup.exe')
          .downloadAsset(_release, asset(sha: payloadSha)),
      throwsA(anything),
    );
    expect(downloads, 1);
  });
}
