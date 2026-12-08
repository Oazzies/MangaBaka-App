import 'dart:async';

import 'package:http/http.dart' as http;

import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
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
}
