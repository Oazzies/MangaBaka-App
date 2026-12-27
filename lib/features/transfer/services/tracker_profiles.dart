import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/transfer/models/entry_values.dart';
import 'package:mangabaka_app/features/transfer/models/import_entry.dart';
import 'package:mangabaka_app/features/transfer/services/readers/import_reader.dart';
import 'package:mangabaka_app/features/transfer/services/readers/status_words.dart';
import 'package:mangabaka_app/features/transfer/services/readers/table_values.dart';

/// Public lists of the trackers that hand them out by user name.
class TrackerProfiles {
  TrackerProfiles({http.Client? client}) : _client = client ?? http.Client();

  static const _timeout = Duration(seconds: 20);
  static final Uri _aniList = Uri.parse('https://graphql.anilist.co');
  static final Uri _kitsu = Uri.parse('https://kitsu.io/api/edge/');

  static const String _aniListQuery = r'''
query ($user: String, $chunk: Int) {
  MediaListCollection(userName: $user, type: MANGA, chunk: $chunk, perChunk: 500) {
    hasNextChunk
    lists {
      name
      isCustomList
      entries {
        status progress progressVolumes score(format: POINT_100) repeat notes private
        startedAt { year month day }
        completedAt { year month day }
        media { id idMal title { romaji english native } }
      }
    }
  }
}''';

  final http.Client _client;

  static const int _maxChunks = 200;

  Future<List<ImportEntry>> aniList(String username) async {
    final name = _name(username);
    final byId = <String, ImportEntry>{};
    var more = true;
    for (
      var chunk = 1;
      more && chunk <= _maxChunks && byId.length < ImportReader.maxEntries;
      chunk++
    ) {
      final response = await _send(
        () => _client.post(
          _aniList,
          headers: const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'query': _aniListQuery,
            'variables': {'user': name, 'chunk': chunk},
          }),
        ),
        notFound: true,
      );
      final data = _object(response.body)['data'];
      final collection = data is Map ? data['MediaListCollection'] : null;
      final lists = collection is Map ? collection['lists'] : null;
      if (lists is! List) {
        throw const TransferException('import_user_not_found');
      }
      for (final list in lists) {
        if (list is Map) _readAniList(list, byId);
      }
      // A chunk can hold nothing but repeats of earlier series on custom lists.
      more = collection['hasNextChunk'] == true;
    }
    return byId.values.toList();
  }

  /// A series on a custom list comes back once for its status and once for each custom list.
  static void _readAniList(
    Map<dynamic, dynamic> list,
    Map<String, ImportEntry> out,
  ) {
    final entries = list['entries'];
    if (entries is! List) return;
    final custom = list['isCustomList'] == true
        ? TableValues.text(list['name'])
        : '';
    for (final raw in entries) {
      if (raw is! Map) continue;
      final media = raw['media'];
      final id = media is Map ? TableValues.positiveInt(media['id']) : null;
      if (id == null) continue;
      final known = out['$id'];
      if (known != null) {
        if (custom.isNotEmpty && !known.lists.contains(custom)) {
          out['$id'] = known.copyWith(lists: [...known.lists, custom]);
        }
        continue;
      }
      final titles = media['title'];
      final malId = TableValues.positiveInt(media['idMal']);
      out['$id'] = ImportEntry(
        titles is Map
            ? TableValues.text(
                titles['romaji'] ?? titles['english'] ?? titles['native'],
              )
            : '',
        ids: {
          TrackerSite.aniList: '$id',
          if (malId != null) TrackerSite.myAnimeList: '$malId',
        },
        values: EntryValues({
          EntryField.state: StatusWords.stateOf(raw['status']),
          EntryField.chapter: raw['progress'],
          EntryField.volume: raw['progressVolumes'],
          EntryField.rating: raw['score'],
          EntryField.rereads: raw['repeat'],
          EntryField.note: raw['notes'],
          EntryField.startDate: _aniListDay(raw['startedAt']),
          EntryField.finishDate: _aniListDay(raw['completedAt']),
          EntryField.isPrivate: raw['private'] == true ? true : null,
        }),
        lists: [if (custom.isNotEmpty) custom],
      );
    }
  }

  static String? _aniListDay(Object? raw) {
    if (raw is! Map || raw['year'] is! int) return null;
    String two(Object? n) => '${n is int ? n : 1}'.padLeft(2, '0');
    return '${raw['year']}-${two(raw['month'])}-${two(raw['day'])}';
  }

  Future<List<ImportEntry>> kitsu(String username) async {
    final name = _name(username);
    final users = await _kitsuPage(
      _kitsu.resolve('users').replace(queryParameters: {'filter[slug]': name}),
    );
    final user = users['data'];
    final first = user is List ? user.firstOrNull : null;
    if (first is! Map) throw const TransferException('import_user_not_found');

    final entries = <ImportEntry>[];
    final seen = <Uri>{};
    Uri? next = _kitsu
        .resolve('library-entries')
        .replace(
          queryParameters: {
            'filter[userId]': '${first['id']}',
            'filter[kind]': 'manga',
            'include': 'manga',
            'fields[manga]': 'canonicalTitle,titles',
            'page[limit]': '100',
          },
        );
    while (next != null &&
        seen.add(next) &&
        entries.length < ImportReader.maxEntries) {
      final page = await _kitsuPage(next);
      entries.addAll(_kitsuEntries(page));
      final links = page['links'];
      final url = links is Map ? links['next'] : null;
      final parsed = url is String ? Uri.tryParse(url) : null;
      // The link comes from the response: only follow it back to Kitsu.
      next =
          parsed != null &&
              parsed.isScheme('https') &&
              parsed.host == _kitsu.host
          ? parsed
          : null;
    }
    return entries;
  }

  static Iterable<ImportEntry> _kitsuEntries(Map<String, dynamic> page) sync* {
    final included = page['included'];
    final manga = <String, Object?>{
      if (included is List)
        for (final item in included)
          if (item is Map && item['type'] == 'manga')
            '${item['id']}': item['attributes'],
    };
    final data = page['data'];
    if (data is! List) return;
    for (final item in data) {
      if (item is! Map || item['attributes'] is! Map) continue;
      final values = item['attributes'] as Map;
      final relation = item['relationships'];
      final link = relation is Map ? relation['manga'] : null;
      final target = link is Map ? link['data'] : null;
      final id = target is Map ? TableValues.positiveInt(target['id']) : null;
      if (id == null) continue;
      final rating = EntryValues.number(values['ratingTwenty']);
      yield ImportEntry(
        _kitsuTitle(manga['$id']),
        ids: {TrackerSite.kitsu: '$id'},
        values: EntryValues({
          EntryField.state: values['reconsuming'] == true
              ? 'rereading'
              : StatusWords.stateOf(values['status']),
          EntryField.chapter: values['progress'],
          EntryField.rating: rating == null ? null : rating * 5,
          EntryField.rereads: values['reconsumeCount'],
          EntryField.note: values['notes'],
          EntryField.startDate: values['startedAt'],
          EntryField.finishDate: values['finishedAt'],
          EntryField.isPrivate: values['private'] == true ? true : null,
        }),
        ratingStep: 5,
      );
    }
  }

  static String _kitsuTitle(Object? attributes) {
    if (attributes is! Map) return '';
    final titles = attributes['titles'];
    return [
      attributes['canonicalTitle'],
      if (titles is Map) ...[titles['en'], titles['en_jp'], titles['en_us']],
    ].map(TableValues.text).firstWhere((t) => t.isNotEmpty, orElse: () => '');
  }

  Future<Map<String, dynamic>> _kitsuPage(Uri uri) async {
    final response = await _send(
      () => _client.get(
        uri,
        headers: const {'Accept': 'application/vnd.api+json'},
      ),
    );
    return _object(response.body);
  }

  static String _name(String username) {
    final name = username.trim();
    if (name.isEmpty) throw const TransferException('import_user_empty');
    return name;
  }

  Future<http.Response> _send(
    Future<http.Response> Function() request, {
    bool notFound = false,
  }) async {
    final http.Response response;
    try {
      response = await request().timeout(_timeout);
    } catch (e, st) {
      LoggingService.logger.warning('Tracker import request failed', e, st);
      throw const TransferException('import_source_unreachable');
    }
    if (notFound && response.statusCode == 404) {
      throw const TransferException('import_user_not_found');
    }
    if (response.statusCode != 200) {
      throw const TransferException('import_source_unreachable');
    }
    return response;
  }

  static Map<String, dynamic> _object(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      // Not JSON is as unusable as the wrong shape.
    }
    throw const TransferException('import_source_unreachable');
  }

  void dispose() => _client.close();
}
