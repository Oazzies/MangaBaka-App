import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/utils/search_utils.dart';
import 'package:mangabaka_app/features/library/helpers/library_filter_helper.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_autocomplete_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

/// The search as it was before titles were remembered: each text cleaned again for every query.
class _OldQuery {
  _OldQuery(String query)
    : rawLower = query.trim().toLowerCase(),
      quoted = SearchUtils.containsApostrophe(query),
      text = SearchUtils.normalize(
        query,
        keepApostrophes: SearchUtils.containsApostrophe(query),
      );

  final String rawLower;
  final bool quoted;
  final String text;

  late final String joined = text.replaceAll(' ', '');
  late final List<String> words = text.isEmpty ? const [] : text.split(' ');

  bool matches(String title) {
    if (rawLower.isEmpty) return true;
    if (title.isEmpty) return false;
    if (text.isEmpty) return title.toLowerCase().contains(rawLower);
    final norm = SearchUtils.normalize(title, keepApostrophes: quoted);
    if (norm.isEmpty) return false;
    final whole = norm.replaceAll(' ', '').contains(joined);
    if (words.length <= 1) return norm.contains(text) || whole;
    return words.every(norm.contains) || whole;
  }

  bool startsWith(String title) {
    if (rawLower.isEmpty) return true;
    if (title.isEmpty) return false;
    if (text.isEmpty) return title.toLowerCase().startsWith(rawLower);
    final norm = SearchUtils.normalize(title, keepApostrophes: quoted);
    if (norm.isEmpty) return false;
    return norm.startsWith(text) || norm.replaceAll(' ', '').startsWith(joined);
  }

  bool finds(Series s) =>
      matches(s.title) ||
      matches(s.nativeTitle) ||
      matches(s.romanizedTitle) ||
      s.secondaryTitles.any(matches);

  int score(Series s) {
    if (startsWith(s.title)) return 100;
    if (startsWith(s.nativeTitle) || startsWith(s.romanizedTitle)) return 90;
    if (s.secondaryTitles.any(startsWith)) return 80;
    if (matches(s.title)) return 50;
    if (matches(s.nativeTitle) || matches(s.romanizedTitle)) return 40;
    return s.secondaryTitles.any(matches) ? 30 : 0;
  }
}

const _titles = [
  "JoJo's Bizarre Adventure",
  'JoJo’s Bizarre Adventure: Stone Ocean',
  '“Oshi no Ko”',
  "Frieren: Beyond Journey's End",
  'Pokémon Spécial',
  'Pokemon Adventures',
  'Pokémon Spécial',
  'Kaguya-sama wa Kokurasetai: Tensai-tachi no Renai Zunōsen',
  'Les Misérables',
  'Ōoku: The Inner Chambers',
  'Ookami to Koushinryou',
  'Straße ins Glück',
  'Œuvre au noir',
  'Łódź Ghost Story',
  'I"s',
  "I''s Pure",
  '86―エイティシックス―',
  '進撃の巨人',
  'ワンピース',
  'ONE PIECE',
  'ＯＮＥ　ＰＩＥＣＥ',
  'かぐや様は告らせたい～天才たちの恋愛頭脳戦～',
  '【推しの子】',
  '「子供を殺してください」という親たち',
  '나 혼자만 레벨업',
  '全职高手',
  'Re:Zero kara Hajimeru Isekai Seikatsu',
  'Fate/stay night: Heaven’s Feel',
  '.hack//G.U.+',
  '3×3 Eyes',
  'Spy×Family',
  'SPY x FAMILY',
  'K-On!',
  'Kon',
  '...',
  '!?',
  '♥♥♥',
  '★',
  "'",
  '   ',
  '',
  'ヴィンランド・サガ',
  'Vinland  Saga',
  'Война и мир',
  'ÀÉÎÕÜ Çedilla Ñandú',
  '🔥 Fire Force 🔥',
];

List<String> _queries() => {
  for (final title in _titles) ...[
    title,
    title.toUpperCase(),
    title.replaceAll(RegExp("['’\"]"), ''),
    title.split(' ').reversed.join(' '),
    for (var end = 1; end <= title.length && end <= 12; end++)
      title.substring(0, end),
    ...title.split(RegExp(r'[\s:/-]+')),
  ],
  "jojo's stone",
  'jojo’S STONE',
  'jojos stone',
  'onepiece',
  'one  piece ',
  ' zunosen',
  'ｊｏｊｏ',
  "'s",
  '"',
  '-',
  ':',
  '巨人',
  '恋愛',
  'é',
  'ß',
  'zzz',
}.toList();

LibraryEntry _entry(int i) {
  String title(int step) => _titles[(i * step + i) % _titles.length];
  return LibraryEntry.fromJson({
    'id': '$i',
    'state': 'reading',
    'series': {
      'id': '$i',
      'title': _titles[i % _titles.length],
      'native_title': title(3),
      'romanized_title': title(5),
      'secondary_titles': {
        'en': [
          for (var extra = 7; extra < 7 + i % 4; extra++)
            {'title': title(extra)},
        ],
      },
      'content_rating': 'safe',
    },
  });
}

void main() {
  final queries = _queries();

  test('a remembered title answers every query as before', () {
    final remembered = {for (final t in _titles) t: SearchText(t)};
    final differences = <String>[];
    for (final query in queries) {
      final old = _OldQuery(query);
      final now = SearchUtils.prepare(query);
      for (final MapEntry(key: title, value: text) in remembered.entries) {
        final found = old.matches(title), starts = old.startsWith(title);
        if (now.matchesText(text) != found ||
            now.matches(title) != found ||
            now.startsWithText(text) != starts ||
            now.startsWith(title) != starts) {
          differences.add('query "$query", title "$title"');
        }
      }
    }
    expect(differences, isEmpty);
  });

  test('the library finds and suggests the same series as before', () {
    final entries = [for (var i = 0; i < 138; i++) _entry(i)];
    for (final query in queries.where((q) => q.trim().isNotEmpty)) {
      final old = _OldQuery(query);

      final list = LibraryFilterHelper(
        allEntries: entries,
        query: query,
        contentPreferences: const [],
      ).getFilteredAndSorted();
      expect(list.map((e) => e.id).toSet(), {
        for (final e in entries)
          if (old.finds(e.series)) e.id,
      }, reason: query);

      final scored =
          [
            for (final e in entries)
              if (old.score(e.series) case final score when score > 0)
                (score, e.series),
          ]..sort(
            (a, b) => a.$1 != b.$1
                ? b.$1.compareTo(a.$1)
                : a.$2.title.length.compareTo(b.$2.title.length),
          );
      final suggested = LibraryAutocompleteService().search(query, entries);
      expect(
        [for (final s in suggested) '${s.id}'],
        [for (final (_, s) in scored.take(6)) s.id],
        reason: query,
      );
    }
  });
}
