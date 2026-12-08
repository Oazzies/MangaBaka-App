import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/updates/services/update_exceptions.dart';
import 'package:mangabaka_app/features/updates/services/update_signature.dart';

// Made by release.yml's signing step with a throwaway key, so the app reads exactly what OpenSSL writes.
const _opensslPublicKey = '5s6Gc02mvyp+Q22MkLGctZCF2M0DK/CxlQEMtYS5ux4=';
const _opensslSignature =
    'uHBAe1mc2iXK7sR0xxwe7vUDKxYh39+aPF1IatdI1ZZBDGgbxJohqCFz3KdvUWDsrTRHuO/azt6Txr13XY87DQ==';
const _opensslManifest =
    'tag v9.9.9\n'
    '205c9a7ca9cdb75bd98262966e8bad0133bd73e5928bb4a40fe27e3aa1513c4b'
    '  windows-mangabaka-app-v9.9.9.exe\n';

Matcher _throwsCode(String code) => throwsA(
  isA<UpdateIntegrityException>().having((e) => e.code, 'code', code),
);

void main() {
  final verifier = UpdateSignatureVerifier(publicKeyBase64: _opensslPublicKey);
  final signature = base64.decode(_opensslSignature);

  Future<UpdateManifest> verify(String manifest, {String tag = 'v9.9.9'}) =>
      verifier.verify(
        manifest: utf8.encode(manifest),
        signature: signature,
        tag: tag,
      );

  test('accepts a manifest signed by openssl pkeyutl', () async {
    final manifest = await verify(_opensslManifest);

    expect(manifest.tag, 'v9.9.9');
    expect(manifest.sha256ByAsset, {
      'windows-mangabaka-app-v9.9.9.exe':
          '205c9a7ca9cdb75bd98262966e8bad0133bd73e5928bb4a40fe27e3aa1513c4b',
    });
  });

  test('refuses a manifest changed after signing', () async {
    final tampered = _opensslManifest.replaceFirst('205c', '305c');

    await expectLater(verify(tampered), _throwsCode('SIGNATURE_INVALID'));
  });

  test('refuses a validly signed manifest from another release', () async {
    await expectLater(
      verify(_opensslManifest, tag: 'v9.9.10'),
      _throwsCode('SIGNATURE_INVALID'),
    );
  });

  test('refuses a signature of the wrong length', () async {
    await expectLater(
      verifier.verify(
        manifest: utf8.encode(_opensslManifest),
        signature: signature.sublist(0, 63),
        tag: 'v9.9.9',
      ),
      _throwsCode('SIGNATURE_INVALID'),
    );
  });

  test('refuses everything while no real key is pinned', () async {
    for (final key in [
      'UNSET_UPDATE_SIGNING_PUBLIC_KEY',
      '',
      base64.encode(List.filled(31, 1)),
    ]) {
      await expectLater(
        UpdateSignatureVerifier(publicKeyBase64: key).verify(
          manifest: utf8.encode(_opensslManifest),
          signature: signature,
          tag: 'v9.9.9',
        ),
        _throwsCode('SIGNING_KEY_UNSET'),
      );
    }
  });

  test('parses sha256sum lines in text and binary mode', () {
    final manifest = UpdateManifest.parse(
      'tag v1.0.0\n'
      '${'a' * 64}  a.exe\n'
      '${'b' * 64} *b.deb\n',
    );

    expect(manifest?.sha256ByAsset, {'a.exe': 'a' * 64, 'b.deb': 'b' * 64});
    expect(UpdateManifest.parse('${'a' * 64}  a.exe\n'), isNull);
    expect(UpdateManifest.parse('tag v1\nnot a hash line\n'), isNull);
  });
}
