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

  @override
  ApiClient get seriesApi => _api;
}

Map<String, Object?> _json(
  String id, {
  String rating = 'safe',
  String state = 'active',
  int? mergedWith,
}) => {
  'id': int.parse(id),
  'title': 'Series $id',
  'state': state,
  'merged_with': mergedWith,
  'content_rating': rating,
};

http.Response _ok(Object data) =>
    http.Response(jsonEncode({'status': 200, 'data': data}), 200);

_Host _host(http.Response Function(http.Request request) answer) => _Host(
  ApiClient(
    delay: (_) async {},
    client: MockClient((request) async => answer(request)),
  ),
);

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    SharedPreferences.setMockInitialValues({});
    await SettingsManager().init();
  });

  test(
    'a batch asks for all ids at once; a filtered rating answers null',
    () async {
      final asked = <Uri>[];
      final host = _host((request) {
        asked.add(request.url);
        return _ok([
          _json('1'),
          _json('2', rating: 'pornographic'),
          _json('3'),
        ]);
      });

      final found = await host.fetchSeriesBatch(['1', '2', '3']);

      expect(asked.single.path, endsWith('/v1/series/batch'));
      expect(asked.single.queryParametersAll['id'], ['1', '2', '3']);
      expect(found.keys, unorderedEquals(['1', '2', '3']));
      expect(found['1']!.id, '1');
      expect(found['2'], isNull);
    },
  );

  test('an id the API rejects is split off and the rest still load', () async {
    final host = _host((request) {
      final ids = request.url.queryParametersAll['id'] ?? const [];
      if (request.url.path.endsWith('/batch')) {
        if (ids.contains('bad')) return http.Response('', 400);
        return _ok([for (final id in ids) _json(id)]);
      }
      return http.Response('', 400);
    });

    final found = await host.fetchSeriesBatch(['1', '2', 'bad', '4']);

    expect(found.keys, unorderedEquals(['1', '2', 'bad', '4']));
    expect(found['bad'], isNull);
    expect(found['4']!.id, '4');
  });

  test(
    'an id the batch leaves out follows its merge, keyed as asked',
    () async {
      final host = _host((request) {
        final path = request.url.path;
        if (path.endsWith('/batch')) return _ok([_json('1')]);
        if (path.endsWith('/series/10')) {
          return _ok(_json('10', state: 'merged', mergedWith: 20));
        }
        if (path.endsWith('/series/20')) return _ok(_json('20'));
        return http.Response('', 404);
      });

      final found = await host.fetchSeriesBatch(['1', '10', '30']);

      expect(found['10']!.id, '20');
      expect(found.containsKey('30'), isTrue);
      expect(found['30'], isNull);
    },
  );

  test('a single lookup that cannot be reached leaves the id out', () async {
    final host = _host((request) {
      if (request.url.path.endsWith('/batch')) return _ok([_json('1')]);
      return http.Response('', 503);
    });

    final found = await host.fetchSeriesBatch(['1', '2']);

    expect(found.keys, ['1']);
  });

  test('a batch that cannot be reached throws', () async {
    final host = _host((_) => http.Response('', 503));

    await expectLater(
      host.fetchSeriesBatch(['1', '2']),
      throwsA(isA<ApiException>()),
    );
  });
}
