import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/deeplinks/deep_link_target.dart';
import 'package:mangabaka_app/features/navigation/models/nav_destinations.dart';

DeepLinkTarget? parse(String url) => DeepLinkTarget.parse(Uri.parse(url));

void main() {
  group('series', () {
    test('web format/id/slug', () {
      final t = parse('https://mangabaka.org/manga/20776/Gambling-Apocalypse');
      expect(t, isA<SeriesTarget>());
      expect((t as SeriesTarget).id, '20776');
    });

    test('every format reaches a series', () {
      for (final f in ['manga', 'novel', 'manhwa', 'manhua', 'oel', 'other']) {
        expect(parse('https://mangabaka.org/$f/5/x'), isA<SeriesTarget>());
      }
    });

    test('www host and no slug', () {
      final t = parse('https://www.mangabaka.org/novel/85316');
      expect((t as SeriesTarget).id, '85316');
    });

    test('custom scheme and legacy /series/<id>', () {
      expect((parse('mangabaka://manga/12') as SeriesTarget).id, '12');
      expect((parse('mangabaka://series/12') as SeriesTarget).id, '12');
      expect((parse('https://mangabaka.org/series/12') as SeriesTarget).id,
          '12');
    });

    test('a format index is a typed search, not a series', () {
      final t = parse('https://mangabaka.org/manhwa') as SearchTarget;
      expect(t.filters.type, ['manhwa']);
    });
  });

  group('search', () {
    test('repeated tags and a sort', () {
      final t = parse(
        'https://mangabaka.org/search?tag=94&tag=126&sort_by=random',
      ) as SearchTarget;
      expect(t.filters.tag, ['94', '126']);
      expect(t.filters.sortBy, 'random');
      expect(t.query, '');
    });

    test('query and genre', () {
      final t = parse('mangabaka://search?q=berserk&genre=action')
          as SearchTarget;
      expect(t.query, 'berserk');
      expect(t.filters.genre, ['action']);
    });

    test('popular and highest-rated carry a sort', () {
      expect((parse('https://mangabaka.org/popular') as SearchTarget)
          .filters
          .sortBy, 'popularity_asc');
      expect((parse('https://mangabaka.org/highest-rated') as SearchTarget)
          .filters
          .sortBy, 'score_desc');
    });
  });

  group('screens and tabs', () {
    test('publisher by id and the list', () {
      expect((parse('https://mangabaka.org/publisher/42') as PublisherTarget)
          .id, '42');
      expect(parse('https://mangabaka.org/publisher'),
          isA<PublisherListTarget>());
    });

    test('work by id', () {
      const id = '019e2e17-4c57-71eb-9a5d-e248ee29aaa9';
      expect((parse('https://mangabaka.org/work/$id') as WorkTarget).id, id);
      expect((parse('mangabaka://work/$id') as WorkTarget).id, id);
      expect(
        (parse('https://mangabaka.org/work/${id.toUpperCase()}') as WorkTarget)
            .id,
        id,
      );
    });

    test('tabs', () {
      int tab(String u) => (parse(u) as TabTarget).index;
      expect(tab('https://mangabaka.org/'), NavTabs.home);
      expect(tab('https://mangabaka.org/my/library'), NavTabs.library);
      expect(tab('https://mangabaka.org/news'), NavTabs.news);
      expect(tab('https://mangabaka.org/my/news'), NavTabs.news);
      expect(tab('mangabaka://library'), NavTabs.library);
    });

    test('other pages', () {
      expect(parse('https://mangabaka.org/discover'), isA<DiscoverTarget>());
      expect(parse('https://mangabaka.org/my/discover'),
          isA<DiscoverTarget>());
      expect(parse('https://mangabaka.org/mix'), isA<MixTarget>());
      expect(parse('https://mangabaka.org/my/stats'), isA<StatsTarget>());
    });

    test('stacks', () {
      expect(parse('https://mangabaka.org/stacks'), isA<StackHubTarget>());
      expect(parse('https://mangabaka.org/stacks/new'), isA<StackListTarget>());
      final stack = parse(
        'https://mangabaka.org/stacks/18-non-slop-fantasy-reincarnation-manga-only',
      );
      expect(stack, isA<StackTarget>());
      expect((stack as StackTarget).id, 18);
      expect((parse('mangabaka://stacks/35') as StackTarget).id, 35);
      expect(parse('https://mangabaka.org/stacks/oops'), isA<StackHubTarget>());
      expect(parse('https://mangabaka.org/my/stacks'), isA<MyStacksTarget>());
      expect(parse('https://mangabaka.org/my/lists'), isA<MyListsTarget>());
    });
  });

  group('users', () {
    test('a profile on the web and in the app scheme', () {
      final web = parse('https://mangabaka.org/u/Jippi');
      expect((web as UserProfileTarget).username, 'Jippi');
      final app = parse('mangabaka://u/Jippi');
      expect((app as UserProfileTarget).username, 'Jippi');
    });

    test('their activity and stacks', () {
      final activity = parse('https://mangabaka.org/u/Jippi/activity');
      expect((activity as UserActivityTarget).username, 'Jippi');
      final stacks = parse('mangabaka://u/Jippi/stacks');
      expect((stacks as UserStacksTarget).username, 'Jippi');
    });

    test('other user pages open the profile', () {
      for (final page in ['library', 'stats', 'library?sort_by=x']) {
        final t = parse('https://mangabaka.org/u/Jippi/$page');
        expect((t as UserProfileTarget).username, 'Jippi');
      }
    });

    test('no username is no link', () {
      expect(parse('https://mangabaka.org/u'), isNull);
      expect(parse('https://mangabaka.org/u/'), isNull);
    });

    test('a username arrives without surrounding space', () {
      final t =
          parse('https://mangabaka.org/u/%20jippi%20') as UserProfileTarget;
      expect(t.username, 'jippi');
      expect(parse('https://mangabaka.org/u/%20'), isNull);
    });

    test('an escaped username arrives decoded', () {
      final t = parse('https://mangabaka.org/u/a%20b') as UserProfileTarget;
      expect(t.username, 'a b');
    });
  });

  group('untrusted input', () {
    test('links from other schemes and hosts are not ours', () {
      final oauth = Uri.parse('dev.oazzies.mangabaka-app://oauthredirect?code=x');
      expect(DeepLinkTarget.isOurs(oauth), isFalse);
      expect(DeepLinkTarget.parse(oauth), isNull);
      expect(parse('https://evil.example/manga/1'), isNull);
      expect(DeepLinkTarget.isOurs(Uri.parse('mangabaka://manga/1')), isTrue);
    });

    test('a link with a broken escape is no target', () {
      for (final link in [
        'mangabaka://u/%FF',
        'https://mangabaka.org/u/%FF/x',
        'mangabaka://search?q=%FF',
        'https://mangabaka.org/manga/%E0%A4%A',
      ]) {
        expect(parse(link), isNull, reason: link);
      }
    });

    test('a publisher id must be a number', () {
      expect(parse('mangabaka://publisher/..%2F..%2Fv1%2Fmy%2Flibrary'),
          isA<PublisherListTarget>());
    });

    test('a work id must be a uuid', () {
      expect(parse('https://mangabaka.org/work'), isNull);
      expect(parse('https://mangabaka.org/work/42'), isNull);
      expect(parse('mangabaka://work/..%2F..%2Fv1%2Fmy%2Flibrary'), isNull);
    });

    test('search drops values the API would refuse', () {
      final t = parse(
        'https://mangabaka.org/search?sort_by=drop_table&type=manga'
        '&type=comic&status=releasing&status=bogus',
      ) as SearchTarget;
      expect(t.filters.sortBy, isNull);
      expect(t.filters.type, ['manga']);
      expect(t.filters.status, ['releasing']);
    });
  });

  test('pages the app has no screen for are null', () {
    expect(parse('https://mangabaka.org/forum'), isNull);
    expect(parse('https://mangabaka.org/about/terms'), isNull);
    expect(parse('https://mangabaka.org/my/library/import/mal'), isA<TabTarget>());
    expect(parse('https://mangabaka.org/my/settings'), isNull);
  });
}
