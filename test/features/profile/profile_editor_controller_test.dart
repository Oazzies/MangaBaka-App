import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/server_api_exception.dart';
import 'package:mangabaka_app/features/profile/controllers/profile_editor_controller.dart';
import 'package:mangabaka_app/features/profile/models/banner_upload.dart';
import 'package:mangabaka_app/features/profile/models/profile_banner.dart';
import 'package:mangabaka_app/features/series/models/series_cover.dart';

import '../../support/profile_block_fixtures.dart';
import '../../support/profile_catalog_fixtures.dart';
import '../../support/profile_fixtures.dart';
import 'profile_editor_test_harness.dart';

void main() {
  final h = ProfileEditorTestHarness();
  final json = ProfileEditorTestHarness.json;
  final blocks = ProfileEditorTestHarness.blocks;
  List<String> writes() => h.writes();
  Map<String, dynamic> patched() => h.patched();

  setUp(h.setUp);
  tearDown(h.tearDown);

  test('loads the profile and the layout', () {
    expect(h.c.loading, isFalse);
    expect(h.c.bio.text, startsWith('Hello!'));
    expect(h.c.links.single.text, 'https://expressional.social/@jippi');
    expect(h.c.layout.items, hasLength(ProfileBlockFixtures.all().length));
    expect(h.c.catalog, hasLength(7));
    expect(h.c.dirty, isFalse);
  });

  test('a block type newer than the app cannot be added', () async {
    h.answer('GET /v2/my/profile/blocks', (_) {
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
    });
    await h.c.load();
    expect(h.c.catalog, hasLength(7));
    expect(h.c.catalog.where((t) => t.key == 'library_row').single.version, 2);
  });

  test(
    'a split with an empty column and kept blocks goes back as read',
    () async {
      final layout = [
        {
          'id': '44444444-4444-4444-8444-444444444444',
          'key': 'split',
          'version': 1,
          'config': {
            'columns': [
              null,
              {'id': '55555555-5555-4555-8555-555555555555', 'keep': true},
            ],
          },
        },
        {'id': '22222222-2222-4222-8222-222222222222', 'keep': true},
        {
          'id': '66666666-6666-4666-8666-666666666666',
          'key': 'stats_overview',
          'version': 1,
          'config': <String, dynamic>{},
        },
      ];
      h.answer('GET /v2/my/profile/blocks', (_) {
        final r = blocks();
        (r['data'] as Map)['layout'] = layout;
        return json(r);
      });
      await h.c.load();
      h.c.editLayout((d) => d.move(2, 0));
      await h.c.save();
      expect(patched(), {
        'layout': [layout[2], layout[0], layout[1]],
      });
    },
  );

  test('nothing changed sends nothing', () async {
    await h.c.save();
    expect(writes(), isEmpty);
  });

  test('only the changed field is sent', () async {
    h.c.bio.text = 'Short bio';
    expect(h.c.dirty, isTrue);
    await h.c.save();
    expect(writes(), ['PATCH /v2/my/profile']);
    expect(patched(), {'bio': 'Short bio'});
    expect(h.c.dirty, isFalse);
  });

  test('an emptied bio clears it and blank link rows are dropped', () async {
    h.c.bio.text = '   ';
    h.c.addLink();
    h.c.links.last.text = ' https://b.example ';
    h.c.addLink();
    await h.c.save();
    expect(patched(), {
      'bio': null,
      'links': ['https://expressional.social/@jippi', 'https://b.example'],
    });
  });

  test('no more than five link rows', () {
    for (var i = 0; i < 4; i++) {
      expect(h.c.addLink(), isTrue);
    }
    expect(h.c.addLink(), isFalse);
    expect(h.c.links, hasLength(5));
  });

  test('an invalid link is a problem before anything is sent', () {
    h.c.links.single.text = 'javascript:alert(1)';
    expect(h.c.hasProblems, isTrue);
    expect(h.c.linkProblem?.$1, 0);
  });

  test('a reframe sends only banner_frame', () async {
    h.c.setFrame(const ProfileBannerFrame(x: 10, y: 20, zoom: 150));
    await h.c.save();
    expect(patched(), {
      'banner_frame': {'x': 10, 'y': 20, 'zoom': 150},
    });
  });

  test('a series image is sent as banner_image_id, centred', () async {
    h.c.stagePick(SeriesCover(id: 4242, url: 'https://x/raw.jpg'));
    await h.c.save();
    expect(writes(), ['PATCH /v2/my/profile']);
    expect(patched(), {
      'banner_image_id': 4242,
      'banner_frame': {'x': 50, 'y': 50, 'zoom': 100},
    });
  });

  test('an upload is put first, then its series and frame', () async {
    h.c.stageUpload(BannerUpload(name: 'b.png', bytes: Uint8List(4)));
    h.c.setBannerSeries(222, 'The Apothecary Diaries');
    h.c.setFrame(const ProfileBannerFrame(x: 0, y: 0, zoom: 120));
    await h.c.save();
    expect(writes(), ['PUT /v2/my/profile/banner', 'PATCH /v2/my/profile']);
    expect(patched(), {
      'banner_series_id': 222,
      'banner_frame': {'x': 0, 'y': 0, 'zoom': 120},
    });
  });

  test('a lone upload re-reads the profile instead of patching', () async {
    h.c.stageUpload(BannerUpload(name: 'b.png', bytes: Uint8List(4)));
    h.c.setFrame(const ProfileBannerFrame(x: 50, y: 73, zoom: 80));
    final details = await h.c.save();
    expect(writes(), ['PUT /v2/my/profile/banner']);
    expect(h.sent.last.method, 'GET');
    expect(details.banner?.source, ProfileBannerSource.series);
  });

  test('a removal is a DELETE and nothing else', () async {
    h.c.stageRemove();
    expect(h.c.dirty, isTrue);
    final details = await h.c.save();
    expect(writes(), ['DELETE /v2/my/profile/banner']);
    expect(h.c.dirty, isFalse);
    expect(details, isNotNull);
  });

  test(
    'upload saved but patch refused: the upload is not sent again',
    () async {
      h.answer(
        'PATCH /v2/my/profile',
        (_) => json({'status': 400, 'message': 'Bad Request'}, 400),
      );
      h.c.stageUpload(BannerUpload(name: 'b.png', bytes: Uint8List(4)));
      h.c.bio.text = 'New';
      await expectLater(h.c.save(), throwsA(isA<ServerApiException>()));
      expect(h.c.saving, isFalse);
      expect(h.c.bannerChange, isA<KeepBanner>());
      expect(h.c.dirty, isTrue);
      h.answer(
        'PATCH /v2/my/profile',
        (r) => json({
          'status': 200,
          'data': profileJson(bio: 'New', banner: uploadBannerJson()),
        }),
      );
      await h.c.save();
      expect(writes(), [
        'PUT /v2/my/profile/banner',
        'PATCH /v2/my/profile',
        'PATCH /v2/my/profile',
      ]);
      expect(patched()['bio'], 'New');
    },
  );

  test('a newer layout on the server is a 409 the editor can reload', () async {
    h.answer(
      'PATCH /v2/my/profile',
      (_) => json({
        'status': 409,
        'message': 'Conflict',
        'code': 'newer_profile_blocks',
      }, 409),
    );
    h.c.editLayout((d) => d.removeAt(0));
    await expectLater(
      h.c.save(),
      throwsA(
        isA<ServerApiException>().having(
          (e) => e.code,
          'code',
          'newer_profile_blocks',
        ),
      ),
    );
    expect(h.c.dirty, isTrue);
    await h.c.reloadLayout();
    expect(h.c.layout.changed, isFalse);
  });

  group('layout', () {
    test('a reorder sends the whole layout in its new order', () async {
      final ids = [for (final i in h.c.layout.items) i.id];
      h.c.editLayout((d) => d.move(0, 1));
      await h.c.save();
      final layout = patched()['layout'] as List;
      expect(patched().keys, ['layout']);
      expect(
        [for (final b in layout) (b as Map)['id']],
        [ids[1], ids[0], ...ids.skip(2)],
      );
      expect(h.c.layout.changed, isFalse);
    });

    test('a block with a problem stops the save', () {
      h.c.editLayout(
        (d) => d.add(h.c.catalog.firstWhere((t) => t.key == 'text')),
      );
      expect(h.c.layoutProblems.single.field, 'body');
      expect(h.c.hasProblems, isTrue);
    });

    test(
      'a stored block the app finds invalid does not stop a bio save',
      () async {
        h.answer('GET /v2/my/profile/blocks', (_) {
          final r = blocks();
          (r['data'] as Map)['layout'] = [
            {
              'id': '77777777-7777-4777-8777-777777777777',
              'key': 'text',
              'version': 1,
              'config': {'body': ''},
            },
          ];
          return json(r);
        });
        await h.c.load();
        h.c.bio.text = 'Bio only';
        expect(h.c.hasProblems, isFalse);
        await h.c.save();
        expect(patched(), {'bio': 'Bio only'});
      },
    );

    test('layout problems are worked out once per layout change', () {
      final first = h.c.layoutProblems;
      h.c.bio.text = 'Typing';
      expect(identical(h.c.layoutProblems, first), isTrue);
      h.c.editLayout((d) => d.removeAt(0));
      expect(identical(h.c.layoutProblems, first), isFalse);
    });

    test('back to the automatic layout sends null', () async {
      h.c.useAutomaticLayout();
      await h.c.save();
      expect(patched(), {'layout': null});
    });
  });
}
