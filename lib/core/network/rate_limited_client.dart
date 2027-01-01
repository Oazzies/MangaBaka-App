import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/network/api_rate_limiter.dart';
import 'package:mangabaka_app/core/network/rate_limit_policy.dart';

/// Sends through [ApiRateLimiter.shared], read per request so tests can swap it.
/// Each verb goes to the same verb of the inner client, so a fake that only implements `get` works.
class RateLimitedClient implements http.Client {
  RateLimitedClient(this._inner);

  final http.Client _inner;

  @override
  Future<http.Response> head(Uri url, {Map<String, String>? headers}) =>
      _paced(url, headers, () => _inner.head(url, headers: headers));

  @override
  Future<http.Response> get(Uri url, {Map<String, String>? headers}) =>
      _paced(url, headers, () => _inner.get(url, headers: headers));

  @override
  Future<http.Response> post(
    Uri url, {
    Map<String, String>? headers,
    Object? body,
    Encoding? encoding,
  }) => _paced(
    url,
    headers,
    () => _inner.post(url, headers: headers, body: body, encoding: encoding),
  );

  @override
  Future<http.Response> put(
    Uri url, {
    Map<String, String>? headers,
    Object? body,
    Encoding? encoding,
  }) => _paced(
    url,
    headers,
    () => _inner.put(url, headers: headers, body: body, encoding: encoding),
  );

  @override
  Future<http.Response> patch(
    Uri url, {
    Map<String, String>? headers,
    Object? body,
    Encoding? encoding,
  }) => _paced(
    url,
    headers,
    () => _inner.patch(url, headers: headers, body: body, encoding: encoding),
  );

  @override
  Future<http.Response> delete(
    Uri url, {
    Map<String, String>? headers,
    Object? body,
    Encoding? encoding,
  }) => _paced(
    url,
    headers,
    () => _inner.delete(url, headers: headers, body: body, encoding: encoding),
  );

  @override
  Future<String> read(Uri url, {Map<String, String>? headers}) async {
    await ApiRateLimiter.shared.acquire(url);
    return _inner.read(url, headers: headers);
  }

  @override
  Future<Uint8List> readBytes(Uri url, {Map<String, String>? headers}) async {
    await ApiRateLimiter.shared.acquire(url);
    return _inner.readBytes(url, headers: headers);
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      _paced(request.url, request.headers, () => _inner.send(request));

  @override
  void close() => _inner.close();

  Future<R> _paced<R extends http.BaseResponse>(
    Uri url,
    Map<String, String>? headers,
    Future<R> Function() send,
  ) async {
    final limiter = ApiRateLimiter.shared;
    final slot = await limiter.acquire(url);
    final response = await send();
    if (response.statusCode == 429) {
      final retryAfter = RateLimitPolicy.parseRetryAfter(
        response.headers['retry-after'],
      );
      limiter.backOff(url, retryAfter ?? ApiRateLimiter.defaultRetryAfter);
    } else if (slot != null && _fromPublicCache(response, headers)) {
      limiter.giveBack(slot);
    }
    return response;
  }

  /// The CDN answers these itself, so they never count toward the server's limit.
  static bool _fromPublicCache(
    http.BaseResponse response,
    Map<String, String>? headers,
  ) {
    final signedIn =
        headers?.keys.any((k) => k.toLowerCase() == 'authorization') ?? false;
    return !signedIn && response.headers['cf-cache-status'] == 'HIT';
  }
}
