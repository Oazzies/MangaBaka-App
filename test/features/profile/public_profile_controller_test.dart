import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/profile/controllers/public_profile_controller.dart';
import 'package:mangabaka_app/features/profile/models/profile_block.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/services/profile_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_services.dart';
import '../../support/profile_block_fixtures.dart';
import '../../support/profile_fixtures.dart';

void main() {
  late List<http.Request> requests;
  late http.Response Function(http.Request) handler;
  late ProfileApi api;

  http.Response json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    requests = [];
    handler = (r) => r.url.path.endsWith('/blocks')
        ? json(ProfileBlockFixtures.myBlocksResponse())
        : r.url.path.startsWith('/v2/users/')
        ? json(_withBlocks(publicProfileResponse()))
        : json(myProfileResponse());
    api = ProfileApi(
      auth: FakeAuth(signedIn: true),
      client: MockClient((r) async {
        requests.add(r);
        return handler(r);
      }),
    );
  });

  tearDown(resetServiceLocator);

  test('a user page parses the header and every block', () async {
    final controller = PublicProfileController.user(api, 'Jippi');
    await controller.load();
    final view = controller.view!;
    expect(view.user.username, 'Jippi');
    expect(view.details.bio, startsWith('Hello!'));
    expect(view.layoutMode, ProfileLayoutMode.custom);
    expect(view.blocks.first, isA<SplitBlock>());
    expect(view.own, isFalse);
    expect(controller.loading, isFalse);
    controller.dispose();
  });

  test('an unknown user is not found, not an error to retry', () async {
    handler = (_) => json({'status': 404, 'message': 'User not found'}, 404);
    final controller = PublicProfileController.user(api, 'nobody');
    await controller.load();
    expect(controller.notFound, isTrue);
    expect(controller.view, isNull);
    controller.dispose();
  });

  test('your page reads your header and blocks, unready ones too', () async {
    final controller = PublicProfileController.mine(
      api,
      user: () => const ProfileUser(username: 'me', displayName: 'Me'),
    );
    await controller.load();
    final view = controller.view!;
    expect(view.own, isTrue);
    expect(view.user.shownName, 'Me');
    expect(view.blocks.last.isReady, isFalse);
    expect(requests.map((r) => r.url.path).toSet(), {
      '/v2/my/profile',
      '/v2/my/profile/blocks',
    });
    controller.dispose();
  });

  test('your page fails as a whole when either half fails', () async {
    handler = (r) => r.url.path.endsWith('/blocks')
        ? json({'status': 500, 'message': 'Boom'}, 500)
        : json(myProfileResponse());
    final controller = PublicProfileController.mine(
      api,
      user: () => const ProfileUser(username: 'me'),
    );
    await controller.load();
    expect(controller.error, isA<ApiException>());
    expect(controller.notFound, isFalse);
    controller.dispose();
  });

  test('a failed reload keeps the page on screen', () async {
    var fail = false;
    final controller = PublicProfileController(
      load: () async {
        if (fail) throw NetworkException(message: 'offline');
        return const PublicProfileView(
          user: ProfileUser(username: 'a'),
          details: ProfileDetails.empty,
          layoutMode: ProfileLayoutMode.dynamic,
          blocks: [],
        );
      },
    );
    await controller.load();
    fail = true;
    await controller.load();
    expect(controller.view, isNotNull);
    expect(controller.error, isA<NetworkException>());
    controller.dispose();
  });
}

Map<String, dynamic> _withBlocks(Map<String, dynamic> response) =>
    response..['data']['blocks'] = ProfileBlockFixtures.all();
