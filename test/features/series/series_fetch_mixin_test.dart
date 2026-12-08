import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/network/api_client.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/series/services/mixins/series_fetch_mixin.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Host with SeriesFetchMixin {
  _Host(this._api);

  final ApiClient _api;
  DateTime clock = DateTime(2026, 1, 1);

  @override
  ApiClient get seriesApi => _api;

  @override
  DateTime now() => clock;
}

http.Response _series(String id, {String state = 'active', int? mergedWith}) =>
    http.Response(
      jsonEncode({
        'status': 200,
        'data': {
          'id': int.parse(id),
          'title': 'Series $id',
          'state': state,
          'merged_with': mergedWith,
          'content_rating': 'safe',
        },
      }),
      200,
    );

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    SharedPreferences.setMockInitialValues({});
    await SettingsManager().init();
  });

  test('a 429 is retried by ApiClient instead of failing the page', () async {
    var calls = 0;
    final host = _Host(
      ApiClient(
        delay: (_) async {},
        client: MockClient((_) async {
          calls++;
          return calls == 1 ? http.Response('', 429) : _series('1');
        }),
      ),
    );

    final series = await host.fetchSeries('1');

    expect(series.id, '1');
    expect(calls, 2);
  });

  test('concurrent fetches of one id share a request', () async {
    var calls = 0;
    final gate = Completer<void>();
    final host = _Host(
      ApiClient(
        client: MockClient((_) async {
          calls++;
          await gate.future;
          return _series('7');
        }),
      ),
    );

    final a = host.fetchSeries('7');
    host.prefetchSeries('7');
    final b = host.fetchSeries('7');
    gate.complete();

    expect((await a).id, '7');
    expect((await b).id, '7');
    expect(calls, 1);
  });

  test('a cached series is refetched once it is older than the ttl', () async {
    var calls = 0;
    final host = _Host(
      ApiClient(
        client: MockClient((_) async {
          calls++;
          return _series('3');
        }),
      ),
    );

    await host.fetchSeries('3');
    await host.fetchSeries('3');
    expect(calls, 1);

    host.clock = host.clock.add(SeriesFetchMixin.cacheTtl);
    await host.fetchSeries('3');
    expect(calls, 2);
  });

  test('refreshSeries skips a fresh cache entry', () async {
    var calls = 0;
    final host = _Host(
      ApiClient(
        client: MockClient((_) async {
          calls++;
          return _series('4');
        }),
      ),
    );

    await host.fetchSeries('4');
    await host.refreshSeries('4');

    expect(calls, 2);
  });

  test('a merged series resolves to the series it was merged into', () async {
    final host = _Host(
      ApiClient(
        client: MockClient((request) async {
          final id = request.url.pathSegments.last;
          return id == '10'
              ? _series('10', state: 'merged', mergedWith: 20)
              : _series(id);
        }),
      ),
    );

    final series = await host.fetchSeries('10');

    expect(series.id, '20');
    expect(host.cache['10']?.id, '20');
  });

  test('a failed prefetch is not an unhandled error', () async {
    final host = _Host(
      ApiClient(client: MockClient((_) async => http.Response('', 404))),
    );

    final errors = <Object>[];
    await runZonedGuarded(() async {
      host.prefetchSeries('5');
      await pumpEventQueue();
    }, (e, _) => errors.add(e));

    expect(errors, isEmpty);
    await expectLater(host.fetchSeries('5'), throwsA(isA<ApiException>()));
  });

  test('a batch asks for all ids at once and drops filtered ratings', () async {
    Uri? asked;
    final host = _Host(
      ApiClient(
        client: MockClient((request) async {
          asked = request.url;
          return http.Response(
            jsonEncode({
              'status': 200,
              'data': [
                for (final (id, rating) in [
                  (1, 'safe'),
                  (2, 'pornographic'),
                  (3, 'safe'),
                ])
                  {
                    'id': id,
                    'title': 'Series $id',
                    'state': 'active',
                    'content_rating': rating,
                  },
              ],
            }),
            200,
          );
        }),
      ),
    );

    final found = await host.fetchSeriesBatch(['1', '2', '3']);

    expect(asked!.path, endsWith('/v1/series/batch'));
    expect(asked!.queryParametersAll['id'], ['1', '2', '3']);
    expect(found.map((s) => s.id), ['1', '3']);
  });
}
