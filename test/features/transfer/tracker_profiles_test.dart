import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/services/tracker_profiles.dart';

http.Response _json(Object? body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

Future<String> _failure(Future<Object?> Function() run) async {
  try {
    await run();
  } on TransferException catch (e) {
    return e.key;
  }
  return 'no failure';
}

void main() {
  group('AniList', () {
    Map<String, Object?> entry(int id, {String status = 'CURRENT'}) => {
      'status': status,
      'progress': 31,
      'progressVolumes': 6,
      'score': 90,
      'repeat': 0,
      'notes': null,
      'private': false,
      'startedAt': {'year': 2020, 'month': 3, 'day': null},
      'completedAt': {'year': null, 'month': null, 'day': null},
      'media': {
        'id': id,
        'idMal': id + 1,
        'title': {'romaji': 'Title $id', 'english': null, 'native': null},
      },
    };

    http.Response page(List<Object?> lists, {bool more = false}) => _json({
      'data': {
        'MediaListCollection': {'hasNextChunk': more, 'lists': lists},
      },
    });

    test('carries the entry over and folds custom lists into it', () async {
      final sent = <Object?>[];
      final client = MockClient((request) async {
        sent.add((jsonDecode(request.body) as Map)['variables']);
        return page([
          {
            'name': 'Reading',
            'isCustomList': false,
            'entries': [entry(1)],
          },
          {
            'name': 'Cosy',
            'isCustomList': true,
            'entries': [entry(1)],
          },
        ]);
      });
      final entries = await TrackerProfiles(client: client).aniList(' me ');
      expect(sent, [
        {'user': 'me', 'chunk': 1},
      ]);
      expect(entries, [
        ImportEntry(
          'Title 1',
          ids: const {TrackerSite.aniList: '1', TrackerSite.myAnimeList: '2'},
          values: EntryValues.fromApi(const {
            'state': 'reading',
            'progress_chapter': 31,
            'progress_volume': 6,
            'rating': 90,
            'start_date': '2020-03-01',
          }),
          lists: const ['Cosy'],
        ),
      ]);
    });

    test('reads on while AniList has more', () async {
      var chunk = 0;
      final client = MockClient((_) async {
        chunk++;
        return page([
          {
            'name': 'Reading',
            'isCustomList': false,
            'entries': [entry(chunk * 10)],
          },
        ], more: chunk < 3);
      });
      final entries = await TrackerProfiles(client: client).aniList('me');
      expect(entries, hasLength(3));
    });

    test('a chunk of nothing but repeats is not the last one', () async {
      var chunk = 0;
      final client = MockClient((_) async {
        chunk++;
        return page([
          {
            'name': 'Big list',
            'isCustomList': true,
            'entries': [entry(chunk == 3 ? 2 : 1)],
          },
        ], more: chunk < 3);
      });
      final entries = await TrackerProfiles(client: client).aniList('me');
      expect(entries, hasLength(2));
    });

    test('a missing user and a dead server are told apart', () async {
      Future<String> key(int status) => _failure(
        () => TrackerProfiles(
          client: MockClient((_) async => _json(const {}, status)),
        ).aniList('x'),
      );
      expect(await key(404), 'import_user_not_found');
      expect(await key(500), 'import_source_unreachable');
    });
  });

  group('Kitsu', () {
    test('finds the user, then carries the entries over', () async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/users')) {
          return _json({
            'data': [
              {'id': '7', 'type': 'users'},
            ],
          });
        }
        final second = request.url.queryParameters.containsKey('page[offset]');
        return _json({
          'data': [
            {
              'attributes': {
                'status': second ? 'planned' : 'current',
                'progress': 10,
                'volumesOwned': 12,
                'ratingTwenty': 17,
                'reconsumeCount': 0,
                'reconsuming': false,
                'notes': '',
                'private': false,
                'startedAt': '2014-06-28T13:38:58.177Z',
                'finishedAt': null,
              },
              'relationships': {
                'manga': {
                  'data': {'type': 'manga', 'id': second ? '11' : '10'},
                },
              },
            },
          ],
          'included': [
            {
              'id': '10',
              'type': 'manga',
              'attributes': {'canonicalTitle': 'Frieren'},
            },
          ],
          'links': {
            if (!second)
              'next':
                  'https://kitsu.io/api/edge/library-entries?page%5Boffset%5D=100',
          },
        });
      });
      final entries = await TrackerProfiles(client: client).kitsu('me');
      expect(
        entries.first,
        ImportEntry(
          'Frieren',
          ids: const {TrackerSite.kitsu: '10'},
          // The volumes are owned, not read.
          values: EntryValues.fromApi(const {
            'state': 'reading',
            'progress_chapter': 10,
            'rating': 85,
            'start_date': '2014-06-28',
          }),
          ratingStep: 5,
        ),
      );
      expect(entries.last.state, 'plan_to_read');
    });

    test('never follows a link away from Kitsu', () async {
      final hosts = <String>{};
      final client = MockClient((request) async {
        hosts.add(request.url.host);
        return _json({
          'data': [
            {'id': '7'},
          ],
          'links': {'next': 'https://evil.example/next'},
        });
      });
      await TrackerProfiles(client: client).kitsu('me');
      expect(hosts, {'kitsu.io'});
    });

    test('says when there is no such user', () async {
      final profiles = TrackerProfiles(
        client: MockClient((_) async => _json(const {'data': []})),
      );
      expect(
        await _failure(() => profiles.kitsu('ghost')),
        'import_user_not_found',
      );
      expect(await _failure(() => profiles.kitsu('  ')), 'import_user_empty');
    });
  });
}
