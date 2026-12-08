import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/updates/models/app_release.dart';
import 'package:mangabaka_app/features/updates/models/release_asset_policy.dart';

class ReleaseDownloader {
  ReleaseDownloader(this._client);

  final http.Client _client;

  static const _maxRedirects = 5;
  static const stallTimeout = Duration(seconds: 30);

  /// Redirects are followed by hand so every hop is checked against the policy.
  Future<http.StreamedResponse> open(Uri url) async {
    var current = url;
    for (var hop = 0; hop <= _maxRedirects; hop++) {
      if (!ReleaseAssetPolicy.isTrustedDownload(current)) {
        throw NetworkException(message: 'Update download left GitHub');
      }
      final request = http.Request('GET', current)
        ..followRedirects = false
        ..headers['User-Agent'] = AppConstants.userAgent;
      final response = await _client
          .send(request)
          .timeout(Duration(seconds: AppConstants.networkTimeoutSeconds));
      final location = response.headers['location'];
      if (response.statusCode < 300 ||
          response.statusCode >= 400 ||
          location == null) {
        return response;
      }
      await response.stream.drain<void>();
      current = current.resolve(location);
    }
    throw NetworkException(message: 'Too many redirects for the update');
  }

  Future<Uint8List> readSmall(
    ReleaseAsset asset, {
    required int maxBytes,
  }) async {
    final url = Uri.tryParse(asset.downloadUrl);
    if (url == null) {
      throw NetworkException(message: 'Refused an untrusted update download');
    }
    final response = await open(url);
    if (response.statusCode != 200) {
      await response.stream.drain<void>();
      throw NetworkException(
        message:
            'Failed to download ${asset.name} (HTTP ${response.statusCode})',
      );
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.stream.timeout(stallTimeout)) {
      bytes.add(chunk);
      if (bytes.length > maxBytes) {
        throw NetworkException(
          message: '${asset.name} is larger than expected',
        );
      }
    }
    return bytes.takeBytes();
  }
}
