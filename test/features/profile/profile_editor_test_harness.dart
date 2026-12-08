import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/profile/controllers/profile_editor_controller.dart';
import 'package:mangabaka_app/features/profile/services/profile_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_services.dart';
import '../../support/profile_block_fixtures.dart';
import '../../support/profile_catalog_fixtures.dart';
import '../../support/profile_fixtures.dart';

/// A loaded [ProfileEditorController] on a fake API whose answers are [routes], by method and path.
class ProfileEditorTestHarness {
  late List<http.Request> sent;
  late Map<String, Future<http.Response> Function(http.Request)> routes;
  late ProfileEditorController c;
  bool _closed = false;

  static http.Response json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  static Map<String, dynamic> blocks() {
    final r = ProfileBlockFixtures.myBlocksResponse();
    (r['data'] as Map)['catalog'] = ProfileCatalogFixtures.catalog();
    return r;
  }

  List<String> writes() => [
    for (final r in sent)
      if (r.method != 'GET') '${r.method} ${r.url.path}',
  ];

  Map<String, dynamic> patched() =>
      jsonDecode(sent.lastWhere((r) => r.method == 'PATCH').body)
          as Map<String, dynamic>;

  void answer(String route, http.Response Function(http.Request) handler) =>
      routes[route] = (r) async => handler(r);

  Future<void> setUp() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    sent = [];
    routes = {};
    _closed = false;
    answer(
      'GET /v2/my/profile',
      (_) => json(myProfileResponse(banner: seriesBannerJson())),
    );
    answer('GET /v2/my/profile/blocks', (_) => json(blocks()));
    answer(
      'PATCH /v2/my/profile',
      (r) => json({
        'status': 200,
        'data': {
          ...profileJson(banner: seriesBannerJson()),
          ...(jsonDecode(r.body) as Map).cast<String, dynamic>(),
        },
      }),
    );
    answer(
      'PUT /v2/my/profile/banner',
      (_) => json({'status': 200, 'data': uploadBannerJson()}),
    );
    answer('DELETE /v2/my/profile/banner', (_) => json({'status': 200}));
    final api = ProfileApi(
      auth: FakeAuth(signedIn: true),
      client: MockClient((r) {
        sent.add(r);
        return routes['${r.method} ${r.url.path}']!(r);
      }),
    );
    c = ProfileEditorController(api: api);
    await c.load();
  }

  void close() {
    _closed = true;
    c.dispose();
  }

  Future<void> tearDown() async {
    if (!_closed) c.dispose();
    await resetServiceLocator();
  }
}
