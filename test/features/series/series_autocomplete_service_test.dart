import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/network/backend_health_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/series/models/autocomplete_series_result.dart';
import 'package:mangabaka_app/features/series/services/series_autocomplete_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Health extends Fake implements BackendHealthService {
  int successes = 0;
  int failures = 0;

  @override
  void reportSuccess() => successes++;

  @override
  void reportServerFailure({
    required String context,
    int? statusCode,
    Object? error,
  }) => failures++;
}

http.Response _page(String title) => http.Response(
  jsonEncode({
    'data': [
      {'id': 1, 'title': title},
    ],
  }),
  200,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Health health;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall methodCall) async => '.',
        );
    SharedPreferences.setMockInitialValues({});
    await SettingsManager().init();
    await resetServiceLocator();
    health = _Health();
    getIt.registerSingleton<BackendHealthService>(health);
  });

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 300));

  test('search returns empty for short queries', () {
    List<AutocompleteSeriesResult>? results;
    SeriesAutocompleteService().search('a', onResults: (res) => results = res);
    expect(results, isEmpty);
  });

  test('a cancelled query never answers', () async {
    final service = SeriesAutocompleteService(
      clientFactory: () => MockClient((_) async => _page('Naruto')),
    );
    final answers = <List<AutocompleteSeriesResult>>[];

    service.search('naruto', onResults: answers.add);
    service.cancel();
    await settle();

    expect(answers, isEmpty);
  });

  test('a newer query drops the older one in flight', () async {
    final gate = Completer<void>();
    final service = SeriesAutocompleteService(
      clientFactory: () => MockClient((request) async {
        final q = request.url.queryParameters['q']!;
        if (q == 'naruto') await gate.future;
        return _page(q);
      }),
    );
    final titles = <String>[];
    void record(List<AutocompleteSeriesResult> r) =>
        titles.addAll(r.map((e) => e.title));

    service.search('naruto', onResults: record);
    await settle();
    service.search('bleach', onResults: record);
    gate.complete();
    await settle();

    expect(titles, ['bleach']);
  });

  test('outcomes reach the backend health banner', () async {
    final ok = SeriesAutocompleteService(
      clientFactory: () => MockClient((_) async => _page('Naruto')),
    );
    ok.search('naruto', onResults: (_) {});
    await settle();
    expect(health.successes, 1);

    final down = SeriesAutocompleteService(
      clientFactory: () => MockClient((_) async => http.Response('', 503)),
    );
    down.search('bleach', onResults: (_) {});
    await settle();
    expect(health.failures, 1);
  });
}
