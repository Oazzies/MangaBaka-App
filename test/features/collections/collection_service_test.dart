import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/collections/services/collection_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/work_fixtures.dart';

class _Client extends Fake implements http.Client {
  http.Response response = http.Response('{"data": {}}', 200);
  Uri? lastUri;

  @override
  Future<http.Response> get(Uri url, {Map<String, String>? headers}) async {
    lastUri = url;
    return response;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Client client;
  late CollectionService service;

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => '.',
        );
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    client = _Client();
    service = CollectionService(client: client);
  });

  http.Response ok(Map<String, dynamic> data) =>
      http.Response(jsonEncode({'status': 200, 'data': data}), 200);

  group('fetchWork', () {
    test('reads the full work from the v1 endpoint', () async {
      client.response = ok(WorkFixtures.fullJson());
      final work = await service.fetchWork(WorkFixtures.fullId);
      expect(client.lastUri!.path, '/v1/works/${WorkFixtures.fullId}/full');
      expect(work.identifiers.single.value, '978-6-075-78567-7');
    });

    test('a missing work surfaces the 404', () async {
      client.response = http.Response('{"status": 404}', 404);
      expect(
        service.fetchWork('nope'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'code', 404)),
      );
    });

    test('a work of a filtered series rating is refused', () async {
      await SettingsManager().setContentPreferences(['safe']);
      client.response = ok(WorkFixtures.fullJson(contentRating: 'erotica'));
      expect(
        service.fetchWork(WorkFixtures.fullId),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'CONTENT_FILTERED'),
        ),
      );
    });

    test('a response without a data object is a parse failure', () async {
      client.response = http.Response('{"status": 200}', 200);
      expect(service.fetchWork('x'), throwsA(isA<AppException>()));
    });
  });

  group('fetchEdition', () {
    test('reads one edition', () async {
      client.response = ok(WorkFixtures.editionJson());
      final edition = await service.fetchEdition(WorkFixtures.editionId);
      expect(client.lastUri!.path, '/v1/editions/${WorkFixtures.editionId}');
      expect(edition.name, 'Standard Edition');
      expect(edition.language, 'English (English)');
    });
  });
}
