import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/source_lookup/models/source_link.dart';
import 'package:mangabaka_app/features/source_lookup/services/source_link_parser.dart';

void main() {
  void expectLink(
    String input,
    SeriesSource source,
    String id, {
    bool legacy = false,
  }) {
    expect(
      SourceLinkParser.parse(input),
      SourceLink(source, id, legacyId: legacy),
      reason: input,
    );
  }

  void expectNone(String input) =>
      expect(SourceLinkParser.parse(input), isNull, reason: input);

  group('AniList', () {
    for (final input in [
      'https://anilist.co/manga/30013',
      'https://anilist.co/manga/30013/',
      'https://anilist.co/manga/30013/One-Piece',
      'https://anilist.co/manga/30013/One-Piece/',
      'https://anilist.co/manga/30013/One-Piece/characters',
      'http://anilist.co/manga/30013',
      'https://www.anilist.co/manga/30013',
      'https://ANILIST.CO/manga/30013',
      'anilist.co/manga/30013/One-Piece',
      'www.anilist.co/manga/30013',
      'https://anilist.co/manga/30013?ref=share',
      'https://anilist.co/manga/30013/One-Piece/#reviews',
      '  https://anilist.co/manga/30013  ',
    ]) {
      test(input, () => expectLink(input, SeriesSource.anilist, '30013'));
    }

    for (final input in [
      'https://anilist.co/anime/21',
      'https://anilist.co/manga/',
      'https://anilist.co/manga/abc',
      'https://anilist.co/manga/0',
      'https://anilist.co/manga/99999999999',
      'https://anilist.co/user/someone',
      'ftp://anilist.co/manga/30013',
    ]) {
      test('rejects $input', () => expectNone(input));
    }
  });

  group('MyAnimeList', () {
    for (final input in [
      'https://myanimelist.net/manga/2',
      'https://myanimelist.net/manga/2/',
      'https://myanimelist.net/manga/2/Berserk',
      'https://myanimelist.net/manga/2/Berserk/characters',
      'https://m.myanimelist.net/manga/2/Berserk',
      'http://www.myanimelist.net/manga/2',
      'myanimelist.net/manga/2/Berserk?q=x',
      'https://myanimelist.net/manga.php?id=2',
    ]) {
      test(input, () => expectLink(input, SeriesSource.myAnimeList, '2'));
    }

    for (final input in [
      'https://myanimelist.net/anime/2',
      'https://myanimelist.net/manga.php?id=abc',
      'https://myanimelist.net/manga.php',
      'https://myanimelist.net/manga/Berserk',
    ]) {
      test('rejects $input', () => expectNone(input));
    }
  });

  group('MangaUpdates', () {
    for (final input in [
      'https://www.mangaupdates.com/series/pb8uwds',
      'https://www.mangaupdates.com/series/pb8uwds/',
      'https://www.mangaupdates.com/series/pb8uwds/one-piece',
      'https://mangaupdates.com/series/PB8UWDS/one-piece',
      'http://m.mangaupdates.com/series/pb8uwds',
      'mangaupdates.com/series/pb8uwds/one-piece?tab=1',
    ]) {
      test(
        input,
        () => expectLink(input, SeriesSource.mangaUpdates, 'pb8uwds'),
      );
    }

    for (final input in [
      'https://www.mangaupdates.com/series.html?id=33',
      'https://mangaupdates.com/series.html?id=33&x=1',
      'http://www.mangaupdates.com/series.html?id=33',
    ]) {
      test(
        'legacy $input',
        () => expectLink(input, SeriesSource.mangaUpdates, '33', legacy: true),
      );
    }

    for (final input in [
      'https://www.mangaupdates.com/series.html',
      'https://www.mangaupdates.com/series.html?id=abc',
      'https://www.mangaupdates.com/series/',
      'https://www.mangaupdates.com/series/pb8-uwds',
      'https://www.mangaupdates.com/releases.html',
    ]) {
      test('rejects $input', () => expectNone(input));
    }
  });

  group('Kitsu', () {
    for (final input in [
      'https://kitsu.app/manga/one-piece',
      'https://kitsu.io/manga/one-piece',
      'https://kitsu.app/manga/one-piece/',
      'https://kitsu.app/manga/One-Piece/reactions',
      'https://www.kitsu.app/manga/one-piece?x=1',
      'kitsu.io/manga/one-piece',
    ]) {
      test(input, () => expectLink(input, SeriesSource.kitsu, 'one-piece'));
    }

    for (final input in [
      'https://kitsu.app/manga/38',
      'https://kitsu.io/manga/38/',
    ]) {
      test(input, () => expectLink(input, SeriesSource.kitsu, '38'));
    }

    test('a numeric id is not a slug', () {
      expect(
        SourceLinkParser.parse('https://kitsu.app/manga/38')!.isKitsuSlug,
        isFalse,
      );
      expect(
        SourceLinkParser.parse(
          'https://kitsu.app/manga/one-piece',
        )!.isKitsuSlug,
        isTrue,
      );
    });

    for (final input in [
      'https://kitsu.app/anime/one-piece',
      'https://kitsu.app/manga/',
      'https://kitsu.app/users/someone',
    ]) {
      test('rejects $input', () => expectNone(input));
    }
  });

  group('Anime-Planet', () {
    for (final input in [
      'https://www.anime-planet.com/manga/one-piece',
      'https://anime-planet.com/manga/one-piece/',
      'https://www.anime-planet.com/manga/One-Piece/reviews',
      'http://www.anime-planet.com/manga/one-piece?x=y#top',
      'anime-planet.com/manga/one-piece',
    ]) {
      test(
        input,
        () => expectLink(input, SeriesSource.animePlanet, 'one-piece'),
      );
    }

    for (final input in [
      'https://www.anime-planet.com/anime/one-piece',
      'https://www.anime-planet.com/manga/',
      'https://www.anime-planet.com/users/someone',
      'https://www.anime-planet.com/manga/all',
      'https://www.anime-planet.com/manga/all?sort=title',
      'https://www.anime-planet.com/manga/top-manga',
      'https://www.anime-planet.com/manga/top-manga/week',
      'https://www.anime-planet.com/manga/tags/action',
      'https://www.anime-planet.com/manga/recommendations',
      'https://www.anime-planet.com/manga/read-online',
      'https://www.anime-planet.com/manga/characters',
      'https://www.anime-planet.com/manga/magazines/weekly-shonen-jump',
    ]) {
      test('rejects $input', () => expectNone(input));
    }
  });

  group('not a tracker link', () {
    for (final input in [
      '',
      '   ',
      'one piece',
      'anilist manga',
      'anilist.co',
      'https://anilist.co',
      'https://mangabaka.org/manga/377',
      'https://example.com/manga/30013',
      'https://notanilist.co/manga/30013',
      'https://anilist.co.evil.com/manga/30013',
      'look https://anilist.co/manga/30013',
      'https://anilist.co/manga/30013 and more',
      'mailto:someone@anilist.co',
    ]) {
      test('rejects "$input"', () => expectNone(input));
    }
  });

  group('urlsIn', () {
    test('finds the urls inside prose, in order', () {
      expect(
        SourceLinkParser.urlsIn(
          'Check this out https://anilist.co/manga/30013/One-Piece/ ! '
          'Also (https://kitsu.app/manga/38).',
        ).map((u) => u.toString()),
        [
          'https://anilist.co/manga/30013/One-Piece/',
          'https://kitsu.app/manga/38',
        ],
      );
    });

    test('strips trailing punctuation and quotes', () {
      for (final tail in ['.', ',', '!', '?', ')', ']', '>', '"', "'", '…']) {
        expect(
          SourceLinkParser.urlsIn(
            'see https://myanimelist.net/manga/2$tail',
          ).single.toString(),
          'https://myanimelist.net/manga/2',
          reason: tail,
        );
      }
    });

    test('accepts a scheme in any case', () {
      expect(
        SourceLinkParser.urlsIn('HTTPS://anilist.co/manga/1').single.host,
        'anilist.co',
      );
    });

    test('finds mangabaka:// links too', () {
      expect(
        SourceLinkParser.urlsIn('see mangabaka://manga/377.').single.toString(),
        'mangabaka://manga/377',
      );
    });

    test('is empty without a url', () {
      expect(SourceLinkParser.urlsIn('just some words'), isEmpty);
      expect(SourceLinkParser.urlsIn(''), isEmpty);
    });
  });

  test('every source maps to its API path segment', () {
    expect(
      {for (final s in SeriesSource.values) s: s.apiPath},
      {
        SeriesSource.anilist: 'anilist',
        SeriesSource.myAnimeList: 'my-anime-list',
        SeriesSource.mangaUpdates: 'manga-updates',
        SeriesSource.kitsu: 'kitsu',
        SeriesSource.animePlanet: 'anime-planet',
      },
    );
  });

  group('malformed percent-escapes', () {
    for (final input in [
      'https://anilist.co/manga/%E0%A4%A',
      'https://anilist.co/manga/30013/%E0%A4%A',
      'https://myanimelist.net/manga.php?id=%E0%A4%A',
      'https://www.mangaupdates.com/series.html?id=%zz',
      'https://kitsu.app/manga/%',
      'https://www.anime-planet.com/manga/%E0',
    ]) {
      test('parse rejects $input without throwing', () {
        expect(() => SourceLinkParser.parse(input), returnsNormally);
        expect(SourceLinkParser.parse(input), isNull);
      });
    }

    test('fromUri rejects instead of throwing', () {
      final uri = Uri.parse('https://anilist.co/manga/%E0%A4%A');
      expect(SourceLinkParser.fromUri(uri), isNull);
    });
  });
}
