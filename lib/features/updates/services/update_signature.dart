import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/updates/models/app_release.dart';
import 'package:mangabaka_app/features/updates/services/release_downloader.dart';
import 'package:mangabaka_app/features/updates/services/update_exceptions.dart';
import 'package:mangabaka_app/features/updates/services/update_signing_key.dart';

/// Written and signed by release.yml: a `tag <tag>` line, then `sha256sum` lines.
class UpdateManifest {
  static const assetName = 'mangabaka-update-manifest.txt';
  static const signatureAssetName = '$assetName.sig';
  static const maxBytes = 64 * 1024;
  static const signatureBytes = 64;

  final String tag;
  final Map<String, String> sha256ByAsset;

  const UpdateManifest({required this.tag, required this.sha256ByAsset});

  static final _entry = RegExp(r'^([0-9a-f]{64}) [ *](.+)$');

  static UpdateManifest? parse(String text) {
    final lines = const LineSplitter().convert(text);
    if (lines.isEmpty || !lines.first.startsWith('tag ')) return null;
    final hashes = <String, String>{};
    for (final line in lines.skip(1)) {
      if (line.isEmpty) continue;
      final match = _entry.firstMatch(line);
      if (match == null) return null;
      hashes[match.group(2)!] = match.group(1)!;
    }
    return UpdateManifest(tag: lines.first.substring(4), sha256ByAsset: hashes);
  }
}

class UpdateSignatureVerifier {
  UpdateSignatureVerifier({
    this.publicKeyBase64 = UpdateSigningKey.publicKeyBase64,
  });

  static final _logger = LoggingService.logger;

  final String publicKeyBase64;

  Future<String> signedSha256(
    AppRelease release,
    ReleaseAsset asset,
    ReleaseDownloader downloader,
  ) async {
    ReleaseAsset? named(String name) =>
        release.assets.where((a) => a.name == name).firstOrNull;
    final manifestAsset = named(UpdateManifest.assetName);
    final signatureAsset = named(UpdateManifest.signatureAssetName);
    if (manifestAsset == null || signatureAsset == null) {
      _logger.warning(
        'Release ${release.tagName} has no signed update manifest',
      );
      throw UpdateIntegrityException.unsigned();
    }
    final manifest = await verify(
      manifest: await downloader.readSmall(
        manifestAsset,
        maxBytes: UpdateManifest.maxBytes,
      ),
      signature: await downloader.readSmall(
        signatureAsset,
        maxBytes: UpdateManifest.signatureBytes,
      ),
      tag: release.tagName,
    );
    final signed = manifest.sha256ByAsset[asset.name];
    if (signed == null) {
      _logger.warning('Signed manifest does not list ${asset.name}');
      throw UpdateIntegrityException.unsigned();
    }
    _logger.info('Update manifest signature verified for ${release.tagName}');
    return signed;
  }

  Future<UpdateManifest> verify({
    required List<int> manifest,
    required List<int> signature,
    required String tag,
  }) async {
    final key = _pinnedKey();
    if (signature.length != UpdateManifest.signatureBytes) {
      _logger.severe(
        'Update signature has ${signature.length} bytes; refusing',
      );
      throw UpdateIntegrityException.badSignature();
    }
    final valid = await Ed25519().verify(
      manifest,
      signature: Signature(signature, publicKey: key),
    );
    if (!valid) {
      _logger.severe('Update manifest signature is invalid; refusing');
      throw UpdateIntegrityException.badSignature();
    }

    final UpdateManifest? parsed;
    try {
      parsed = UpdateManifest.parse(utf8.decode(manifest));
    } on FormatException {
      throw UpdateIntegrityException.badSignature();
    }
    if (parsed == null || parsed.tag != tag) {
      _logger.severe(
        'Signed update manifest is for ${parsed?.tag ?? 'nothing'}, not $tag',
      );
      throw UpdateIntegrityException.badSignature();
    }
    return parsed;
  }

  SimplePublicKey _pinnedKey() {
    List<int>? bytes;
    try {
      bytes = base64.decode(publicKeyBase64);
    } on FormatException {
      bytes = null;
    }
    if (bytes == null || bytes.length != 32) {
      _logger.severe('No update signing key is pinned in this build; refusing');
      throw UpdateIntegrityException.noSigningKey();
    }
    return SimplePublicKey(bytes, type: KeyPairType.ed25519);
  }
}
