import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/profile/services/my_stack_choices.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';

import '../../support/fake_services.dart';
import '../stacks/stack_fixtures.dart';

void main() {
  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
  });
  tearDown(resetServiceLocator);

  test('every page of your stacks, at the 50 a page the API allows', () async {
    final asked = <Uri>[];
    final service = StackService(
      auth: FakeAuth(signedIn: true),
      client: MockClient((r) async {
        asked.add(r.url);
        final page = int.parse(r.url.queryParameters['page']!);
        return http.Response(
          jsonEncode({
            'status': 200,
            'data': [
              for (var i = 0; i < (page < 3 ? 50 : 7); i++)
                stackSummaryJson(id: page * 100 + i),
            ],
            'pagination': {
              'page': page,
              'next': page < 3 ? 'https://x/?page=${page + 1}' : null,
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    final stacks = await myStackChoices(service);
    expect(stacks, hasLength(107));
    expect(asked.map((u) => u.queryParameters['limit']).toSet(), {'50'});
    expect(asked.map((u) => u.queryParameters['page']), ['1', '2', '3']);
  });
}
