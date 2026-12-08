import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/server_api_exception.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/features/profile/controllers/profile_editor_controller.dart';
import 'package:mangabaka_app/features/profile/models/banner_upload.dart';
import 'package:mangabaka_app/features/profile/models/profile_banner.dart';
import 'package:mangabaka_app/features/profile/services/profile_api.dart';
import 'package:mangabaka_app/features/series/models/series_cover.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_services.dart';
import '../../support/profile_block_fixtures.dart';
import '../../support/profile_catalog_fixtures.dart';
import '../../support/profile_fixtures.dart';

void main() {
  late List<http.Request> sent;
  late Map<String, http.Response Function(http.Request)> routes;
  late ProfileEditorController c;

  http.Response json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  Map<String, dynamic> blocks() {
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

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    sent = [];
    routes = {
      'GET /v2/my/profile': (_) =>
          json(myProfileResponse(banner: seriesBannerJson())),
      'GET /v2/my/profile/blocks': (_) => json(blocks()),
      'PATCH /v2/my/profile': (r) => json({
        'status': 200,
        'data': {
          ...profileJson(banner: seriesBannerJson()),
          ...(jsonDecode(r.body) as Map).cast<String, dynamic>(),
        },
      }),
      'PUT /v2/my/profile/banner': (_) =>
          json({'status': 200, 'data': uploadBannerJson()}),
      'DELETE /v2/my/profile/banner': (_) => json({'status': 200}),
    };
    final api = ProfileApi(
      auth: FakeAuth(signedIn: true),
      client: MockClient((r) async {
        sent.add(r);
        return routes['${r.method} ${r.url.path}']!(r);
      }),
    );
    c = ProfileEditorController(api: api);
    await c.load();
  });

  tearDown(() async {
    c.dispose();
    await resetServiceLocator();
  });

  test('loads the profile and the layout', () {
    expect(c.loading, isFalse);
    expect(c.bio.text, startsWith('Hello!'));
    expect(c.links.single.text, 'https://expressional.social/@jippi');
    expect(c.layout.items, hasLength(ProfileBlockFixtures.all().length));
    expect(c.catalog, hasLength(7));
    expect(c.dirty, isFalse);
  });

  test('a block type newer than the app cannot be added', () async {
    routes['GET /v2/my/profile/blocks'] = (_) {
      final r = blocks();
      (r['data'] as Map)['catalog'] = [
        ...ProfileCatalogFixtures.catalog(),
        {
          'key': 'library_row',
          'version': 3,
          'config_schema': <String, dynamic>{},
        },
        {'key': 'poll', 'version': 1, 'config_schema': <String, dynamic>{}},
      ];
      return json(r);
    };
    await c.load();
    expect(c.catalog, hasLength(7));
    expect(c.catalog.where((t) => t.key == 'library_row').single.version, 2);
  });

  test('nothing changed sends nothing', () async {
    await c.save();
    expect(writes(), isEmpty);
  });

  test('only the changed field is sent', () async {
    c.bio.text = 'Short bio';
    expect(c.dirty, isTrue);
    await c.save();
    expect(writes(), ['PATCH /v2/my/profile']);
    expect(patched(), {'bio': 'Short bio'});
    expect(c.dirty, isFalse);
  });

  test('an emptied bio clears it and blank link rows are dropped', () async {
    c.bio.text = '   ';
    c.addLink();
    c.links.last.text = ' https://b.example ';
    c.addLink();
    await c.save();
    expect(patched(), {
      'bio': null,
      'links': ['https://expressional.social/@jippi', 'https://b.example'],
    });
  });

  test('no more than five link rows', () {
    for (var i = 0; i < 4; i++) {
      expect(c.addLink(), isTrue);
    }
    expect(c.addLink(), isFalse);
    expect(c.links, hasLength(5));
  });

  test('an invalid link is a problem before anything is sent', () {
    c.links.single.text = 'javascript:alert(1)';
    expect(c.hasProblems, isTrue);
    expect(c.linkProblem?.$1, 0);
  });

  test('a reframe sends only banner_frame', () async {
    c.setFrame(const ProfileBannerFrame(x: 10, y: 20, zoom: 150));
    await c.save();
    expect(patched(), {
      'banner_frame': {'x': 10, 'y': 20, 'zoom': 150},
    });
  });

  test('a series image is sent as banner_image_id, centred', () async {
    c.stagePick(SeriesCover(id: 4242, url: 'https://x/raw.jpg'));
    await c.save();
    expect(writes(), ['PATCH /v2/my/profile']);
    expect(patched(), {
      'banner_image_id': 4242,
      'banner_frame': {'x': 50, 'y': 50, 'zoom': 100},
    });
  });

  test('an upload is put first, then its series and frame', () async {
    c.stageUpload(BannerUpload(name: 'b.png', bytes: Uint8List(4)));
    c.setBannerSeries(222, 'The Apothecary Diaries');
    c.setFrame(const ProfileBannerFrame(x: 0, y: 0, zoom: 120));
    await c.save();
    expect(writes(), ['PUT /v2/my/profile/banner', 'PATCH /v2/my/profile']);
    expect(patched(), {
      'banner_series_id': 222,
      'banner_frame': {'x': 0, 'y': 0, 'zoom': 120},
    });
  });

  test('a lone upload re-reads the profile instead of patching', () async {
    c.stageUpload(BannerUpload(name: 'b.png', bytes: Uint8List(4)));
    c.setFrame(const ProfileBannerFrame(x: 50, y: 73, zoom: 80));
    final details = await c.save();
    expect(writes(), ['PUT /v2/my/profile/banner']);
    expect(sent.last.method, 'GET');
    expect(details.banner?.source, ProfileBannerSource.series);
  });

  test('a removal is a DELETE and nothing else', () async {
    c.stageRemove();
    expect(c.dirty, isTrue);
    final details = await c.save();
    expect(writes(), ['DELETE /v2/my/profile/banner']);
    expect(c.dirty, isFalse);
    expect(details, isNotNull);
  });

  test(
    'upload saved but patch refused: the upload is not sent again',
    () async {
      routes['PATCH /v2/my/profile'] = (_) =>
          json({'status': 400, 'message': 'Bad Request'}, 400);
      c.stageUpload(BannerUpload(name: 'b.png', bytes: Uint8List(4)));
      c.bio.text = 'New';
      await expectLater(c.save(), throwsA(isA<ServerApiException>()));
      expect(c.saving, isFalse);
      expect(c.bannerChange, isA<KeepBanner>());
      expect(c.dirty, isTrue);
      routes['PATCH /v2/my/profile'] = (r) => json({
        'status': 200,
        'data': profileJson(bio: 'New', banner: uploadBannerJson()),
      });
      await c.save();
      expect(writes(), [
        'PUT /v2/my/profile/banner',
        'PATCH /v2/my/profile',
        'PATCH /v2/my/profile',
      ]);
      expect(patched()['bio'], 'New');
    },
  );

  test('a newer layout on the server is a 409 the editor can reload', () async {
    routes['PATCH /v2/my/profile'] = (_) => json({
      'status': 409,
      'message': 'Conflict',
      'code': 'newer_profile_blocks',
    }, 409);
    c.editLayout((d) => d.removeAt(0));
    await expectLater(
      c.save(),
      throwsA(
        isA<ServerApiException>().having(
          (e) => e.code,
          'code',
          'newer_profile_blocks',
        ),
      ),
    );
    expect(c.dirty, isTrue);
    await c.reloadLayout();
    expect(c.layout.changed, isFalse);
  });

  group('layout', () {
    test('a reorder sends the whole layout in its new order', () async {
      final ids = [for (final i in c.layout.items) i.id];
      c.editLayout((d) => d.move(0, 1));
      await c.save();
      final layout = patched()['layout'] as List;
      expect(patched().keys, ['layout']);
      expect(
        [for (final b in layout) (b as Map)['id']],
        [ids[1], ids[0], ...ids.skip(2)],
      );
      expect(c.layout.changed, isFalse);
    });

    test('a block with a problem stops the save', () {
      c.editLayout((d) => d.add(c.catalog.firstWhere((t) => t.key == 'text')));
      expect(c.layoutProblems.single.field, 'body');
      expect(c.hasProblems, isTrue);
    });

    test('back to the automatic layout sends null', () async {
      c.useAutomaticLayout();
      await c.save();
      expect(patched(), {'layout': null});
    });
  });
}
