import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/features/updates/models/app_release.dart';
import 'package:mangabaka_app/features/updates/services/update_service.dart';
import 'package:mangabaka_app/features/updates/services/update_signature.dart';

const _installer = 'windows-mangabaka-app-v9.9.9.exe';
const _base =
    'https://github.com/Oazzies/MangaBaka-App/releases/download/v9.9.9';

ReleaseAsset _asset(String name, {String? sha}) =>
    ReleaseAsset(name: name, downloadUrl: '$_base/$name', size: 0, sha256: sha);

AppRelease _release(List<ReleaseAsset> assets) => AppRelease(
  tagName: 'v9.9.9',
  name: 'v9.9.9',
  body: '',
  htmlUrl: '',
  draft: false,
  prerelease: false,
  assets: assets,
);

Matcher _throwsCode(String code) => throwsA(
  isA<UpdateIntegrityException>().having((e) => e.code, 'code', code),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late List<String> fetched;
  late String publicKey;
  late SimpleKeyPair keyPair;
  final payload = List<int>.generate(4096, (i) => i % 251);
  final payloadSha = sha256.convert(payload).toString();

  setUpAll(() async {
    keyPair = await Ed25519().newKeyPair();
    publicKey = base64.encode((await keyPair.extractPublicKey()).bytes);
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('mb_signed_update_test');
    fetched = [];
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

  Future<List<int>> sign(List<int> manifest) async =>
      (await Ed25519().sign(manifest, keyPair: keyPair)).bytes;

  List<int> manifestListing(String sha, {String tag = 'v9.9.9'}) =>
      utf8.encode('tag $tag\n$sha  $_installer\n');

  UpdateService serving(Map<String, List<int>> files, {String? key}) =>
      UpdateService(
        requireSignature: true,
        verifier: UpdateSignatureVerifier(publicKeyBase64: key ?? publicKey),
        client: MockClient((request) async {
          final name = request.url.pathSegments.last;
          fetched.add(name);
          final body = files[name];
          return body == null
              ? http.Response('', 404)
              : http.Response.bytes(body, 200);
        }),
      );

  Future<Map<String, List<int>>> signedRelease(List<int> installer) async {
    final manifest = manifestListing(payloadSha);
    return {
      _installer: installer,
      UpdateManifest.assetName: manifest,
      UpdateManifest.signatureAssetName: await sign(manifest),
    };
  }

  final fullRelease = _release([
    _asset(_installer, sha: payloadSha),
    _asset(UpdateManifest.assetName),
    _asset(UpdateManifest.signatureAssetName),
  ]);

  test('installs a file listed in a validly signed manifest', () async {
    final svc = serving(await signedRelease(payload));

    final file = await svc.downloadAsset(fullRelease, fullRelease.assets.first);

    expect(await file.readAsBytes(), payload);
  });

  test('deletes a tampered file even when the manifest is valid', () async {
    final tampered = [...payload]..[0] ^= 0xff;
    final svc = serving(await signedRelease(tampered));

    await expectLater(
      svc.downloadAsset(fullRelease, fullRelease.assets.first),
      _throwsCode('CHECKSUM_MISMATCH'),
    );
    expect(tempDir.listSync(), isEmpty);
  });

  test(
    'refuses a replaced file whose GitHub digest was replaced too',
    () async {
      final tampered = [...payload]..[0] ^= 0xff;
      final tamperedSha = sha256.convert(tampered).toString();
      final release = _release([
        _asset(_installer, sha: tamperedSha),
        ...fullRelease.assets.skip(1),
      ]);
      final svc = serving(await signedRelease(tampered));

      await expectLater(
        svc.downloadAsset(release, release.assets.first),
        _throwsCode('SIGNATURE_INVALID'),
      );
      expect(fetched, isNot(contains(_installer)));
    },
  );

  test('refuses a release without a signature file', () async {
    final release = _release(fullRelease.assets.take(2).toList());
    final svc = serving(await signedRelease(payload));

    await expectLater(
      svc.downloadAsset(release, release.assets.first),
      _throwsCode('SIGNATURE_MISSING'),
    );
    expect(fetched, isEmpty);
  });

  test('refuses a manifest signed by another key', () async {
    final files = await signedRelease(payload);
    final other = await Ed25519().newKeyPair();
    files[UpdateManifest.signatureAssetName] = (await Ed25519().sign(
      files[UpdateManifest.assetName]!,
      keyPair: other,
    )).bytes;
    final svc = serving(files);

    await expectLater(
      svc.downloadAsset(fullRelease, fullRelease.assets.first),
      _throwsCode('SIGNATURE_INVALID'),
    );
    expect(fetched, isNot(contains(_installer)));
  });

  test('refuses an asset the signed manifest does not list', () async {
    const other = 'windows-mangabaka-app-v9.9.9-other.exe';
    final release = _release([
      _asset(other, sha: payloadSha),
      ...fullRelease.assets.skip(1),
    ]);
    final svc = serving({...await signedRelease(payload), other: payload});

    await expectLater(
      svc.downloadAsset(release, release.assets.first),
      _throwsCode('SIGNATURE_MISSING'),
    );
    expect(fetched, isNot(contains(other)));
  });

  test('fails closed while the pinned key is the placeholder', () async {
    final svc = serving(
      await signedRelease(payload),
      key: 'UNSET_UPDATE_SIGNING_PUBLIC_KEY',
    );

    await expectLater(
      svc.downloadAsset(fullRelease, fullRelease.assets.first),
      _throwsCode('SIGNING_KEY_UNSET'),
    );
    expect(fetched, isNot(contains(_installer)));
    expect(tempDir.listSync(), isEmpty);
  });
}
