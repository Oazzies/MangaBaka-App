import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/exceptions/server_api_exception.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/profile/models/banner_upload.dart';
import 'package:mangabaka_app/features/profile/models/profile_banner.dart';
import 'package:mangabaka_app/features/profile/services/profile_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_services.dart';
import '../../support/profile_fixtures.dart';

void main() {
  late List<http.Request> requests;
  late http.Response Function(http.Request) handler;
  late ProfileApi api;
  late FakeAuth auth;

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
    handler = (_) => json(myProfileResponse());
    auth = FakeAuth(signedIn: true);
    api = ProfileApi(
      auth: auth,
      client: MockClient((r) async {
        requests.add(r);
        return handler(r);
      }),
    );
  });

  tearDown(resetServiceLocator);

  group('updateProfile', () {
    test('patches exactly the changed fields with the token', () async {
      handler = (_) => json({
        'status': 200,
        'data': profileJson(bio: 'New bio', links: ['https://a.example']),
      });
      final details = await api.updateProfile({'bio': 'New bio'});
      final r = requests.single;
      expect(r.method, 'PATCH');
      expect(r.url.path, '/v2/my/profile');
      expect(r.headers['Authorization'], 'Bearer token');
      expect(r.headers['Content-Type'], startsWith('application/json'));
      expect(jsonDecode(r.body), {'bio': 'New bio'});
      expect(details.bio, 'New bio');
    });

    test('the answer becomes the cached header', () async {
      handler = (_) => json({'status': 200, 'data': profileJson(bio: 'Kept')});
      await api.updateProfile({'bio': 'Kept'});
      await Future<void>.delayed(Duration.zero);
      expect(api.cachedMine(auth.cachedProfile!.id)?.bio, 'Kept');
    });

    test('a refused layout keeps the code to act on', () async {
      handler = (_) => json({
        'status': 409,
        'message': 'Conflict',
        'code': 'newer_profile_blocks',
      }, 409);
      await expectLater(
        api.updateProfile({'layout': <Object>[]}),
        throwsA(
          isA<ServerApiException>()
              .having((e) => e.statusCode, 'status', 409)
              .having((e) => e.code, 'code', 'newer_profile_blocks'),
        ),
      );
    });

    test('a validation error keeps the server message', () async {
      handler = (_) =>
          json({'status': 400, 'message': 'links.0: Invalid url'}, 400);
      await expectLater(
        api.updateProfile({
          'links': ['x'],
        }),
        throwsA(
          isA<ServerApiException>().having(
            (e) => e.serverMessage,
            'message',
            'links.0: Invalid url',
          ),
        ),
      );
    });
  });

  group('uploadBanner', () {
    testWidgets('a slow upload gets minutes, not the usual 30 seconds', (
      tester,
    ) async {
      final never = Completer<http.Response>();
      handler = (_) => throw UnimplementedError();
      api = ProfileApi(
        auth: auth,
        client: MockClient((r) {
          requests.add(r);
          return never.future;
        }),
      );
      Object? failure;
      api
          .uploadBanner(BannerUpload(name: 'b.png', bytes: Uint8List(8)))
          .catchError((Object e) {
            failure = e;
            return null;
          });
      await tester.pump(const Duration(minutes: 1));
      expect(failure, isNull);
      await tester.pump(ProfileApi.uploadTimeout);
      expect(failure, isA<NetworkException>());
    });

    test('puts the file as multipart field "file"', () async {
      handler = (_) => json({'status': 200, 'data': uploadBannerJson()});
      final bytes = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);
      final banner = await api.uploadBanner(
        BannerUpload(name: 'Me.PNG', bytes: bytes),
      );
      final r = requests.single;
      expect(r.method, 'PUT');
      expect(r.url.path, '/v2/my/profile/banner');
      expect(r.headers['Authorization'], 'Bearer token');
      final type = r.headers['Content-Type']!;
      expect(type, startsWith('multipart/form-data; boundary='));
      final boundary = type.split('boundary=').last;
      final body = latin1.decode(r.bodyBytes);
      expect(body, startsWith('--$boundary\r\n'));
      expect(
        body,
        contains(
          'Content-Disposition: form-data; name="file"; '
          'filename="Me.PNG"\r\n',
        ),
      );
      expect(body, contains('Content-Type: image/png\r\n\r\n'));
      expect(body, contains(latin1.decode(bytes)));
      expect(body, endsWith('\r\n--$boundary--\r\n'));
      expect(banner?.source, ProfileBannerSource.upload);
    });

    test('a refusal is a ServerApiException', () async {
      handler = (_) =>
          json({'status': 400, 'message': 'Unsupported image'}, 400);
      await expectLater(
        api.uploadBanner(
          BannerUpload(name: 'a.png', bytes: Uint8List.fromList([1])),
        ),
        throwsA(isA<ServerApiException>()),
      );
    });
  });

  test('deleteBanner deletes', () async {
    handler = (_) => json({'status': 200});
    await api.deleteBanner();
    expect(requests.single.method, 'DELETE');
    expect(requests.single.url.path, '/v2/my/profile/banner');
  });

  group('BannerUpload.check', () {
    test('takes the five image types in any case', () {
      for (final name in ['a.png', 'b.JPG', 'c.jpeg', 'd.webp', 'e.gif']) {
        expect(BannerUpload.check(name, 10), isNull, reason: name);
      }
      expect(BannerUpload.check('f.AVIF', 10), isNull);
    });

    test('refuses other types and anything over 15 MB', () {
      expect(
        BannerUpload.check('a.bmp', 10),
        BannerUploadProblem.unsupportedType,
      );
      expect(
        BannerUpload.check('noext', 10),
        BannerUploadProblem.unsupportedType,
      );
      expect(BannerUpload.check('a.png', 15 * 1024 * 1024), isNull);
      expect(
        BannerUpload.check('a.png', 15 * 1024 * 1024 + 1),
        BannerUploadProblem.tooLarge,
      );
      expect(
        BannerUpload.check('a.png', null),
        BannerUploadProblem.unknownSize,
      );
    });
  });
}
