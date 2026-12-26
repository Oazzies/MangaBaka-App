import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/library/services/authorized_api.dart';
import 'package:mangabaka_app/features/transfer/services/library_write_api.dart';

import '../../support/fake_services.dart';

void main() {
  late http.Request seen;
  LibraryWriteApi api(int status) => LibraryWriteApi(
    AuthorizedApi(
      auth: () => FakeAuth(signedIn: true),
      client: MockClient((request) async {
        seen = request;
        return http.Response('{"status":$status}', status);
      }),
    ),
  );

  test('posts the entries as they are', () async {
    await api(200).send([
      {'series_id': 1, 'state': 'reading'},
    ], insertOnly: true);
    expect(seen.method, 'POST');
    expect(seen.url.path, '/v1/my/library/batch');
    expect(seen.url.queryParameters, {'insert_only': 'true'});
    expect(jsonDecode(seen.body), [
      {'series_id': 1, 'state': 'reading'},
    ]);
  });

  test('only asks to skip existing series for new ones', () async {
    await api(200).send([
      {'series_id': 1},
    ], insertOnly: false);
    expect(seen.url.queryParameters, isEmpty);
  });

  test('a refusal is an error', () {
    expect(
      api(400).send([
        {'series_id': 1},
      ], insertOnly: false),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 400)),
    );
  });

  test('never sends more than the endpoint takes', () {
    expect(
      api(200).send(List.filled(101, {}), insertOnly: true),
      throwsArgumentError,
    );
  });
}
