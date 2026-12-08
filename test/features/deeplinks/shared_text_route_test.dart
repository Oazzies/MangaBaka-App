import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/deeplinks/deep_link_target.dart';
import 'package:mangabaka_app/features/deeplinks/services/shared_text_route.dart';
import 'package:mangabaka_app/features/source_lookup/models/source_link.dart';

void main() {
  SourceLink? linkOf(String text) => switch (SharedTextRoute.of(text)) {
    SharedSourceLink(:final link) => link,
    _ => null,
  };

  test('a bare tracker link', () {
    expect(
      linkOf('https://anilist.co/manga/30013/One-Piece/'),
      const SourceLink(SeriesSource.anilist, '30013'),
    );
  });

  test('a bare tracker link without a scheme', () {
    expect(
      linkOf('myanimelist.net/manga/2'),
      const SourceLink(SeriesSource.myAnimeList, '2'),
    );
  });

  test('a tracker link inside the text an app shares', () {
    expect(
      linkOf('One Piece - AniList\nhttps://anilist.co/manga/30013/One-Piece'),
      const SourceLink(SeriesSource.anilist, '30013'),
    );
    expect(
      linkOf(
        'Check out One Piece on Kitsu! https://kitsu.app/manga/one-piece.',
      ),
      const SourceLink(SeriesSource.kitsu, 'one-piece'),
    );
  });

  test('skips urls it does not know for the first one it does', () {
    expect(
      linkOf(
        'https://example.com/a and https://www.mangaupdates.com/series/pb8uwds/one-piece',
      ),
      const SourceLink(SeriesSource.mangaUpdates, 'pb8uwds'),
    );
  });

  test('a MangaBaka link becomes its deep link target', () {
    final route = SharedTextRoute.of(
      'Look https://mangabaka.org/manga/377/one-piece',
    );
    expect(route, isA<SharedDeepLink>());
    final target = (route as SharedDeepLink).target;
    expect(target, isA<SeriesTarget>());
    expect((target as SeriesTarget).id, '377');
  });

  test('a mangabaka:// link becomes its deep link target', () {
    final route = SharedTextRoute.of('Open mangabaka://manga/377 in the app');
    expect(route, isA<SharedDeepLink>());
    expect(((route as SharedDeepLink).target as SeriesTarget).id, '377');
  });

  test('malformed urls are skipped for the next one', () {
    expect(
      linkOf(
        'https://example.com/%E0%A4%A https://mangabaka.org/manga/%E0%A4%A '
        'https://anilist.co/manga/%E0%A4%A https://anilist.co/manga/30013',
      ),
      const SourceLink(SeriesSource.anilist, '30013'),
    );
    expect(
      SharedTextRoute.of('https://mangabaka.org/manga/%E0%A4%A'),
      isA<SharedNothing>(),
    );
  });

  test('nothing recognisable', () {
    for (final text in [
      '',
      'just some words',
      'https://example.com/manga/30013',
      'https://anilist.co/anime/21',
      'https://mangabaka.org/nowhere/at/all',
    ]) {
      expect(SharedTextRoute.of(text), isA<SharedNothing>(), reason: text);
    }
  });
}
