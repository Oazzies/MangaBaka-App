import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/profile/models/my_profile_blocks.dart';
import 'package:mangabaka_app/features/profile/models/profile_block.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';

import '../../support/profile_block_fixtures.dart';

typedef F = ProfileBlockFixtures;

void main() {
  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
  });
  tearDown(resetServiceLocator);

  test('every known key parses to its kind, in page order', () {
    final blocks = ProfileBlock.listFrom(F.all());
    expect(blocks.map((b) => b.runtimeType), [
      SplitBlock,
      ActivityFeedBlock,
      SplitBlock,
      TextBlock,
      StackBlock,
      UnknownProfileBlock,
    ]);
    expect(blocks.every((b) => b.isReady), isTrue);
  });

  test('split columns are blocks of their own, null kept in place', () {
    final split =
        ProfileBlock.tryParse(F.split([null, F.heatmap()])) as SplitBlock;
    expect(split.columns, hasLength(2));
    expect(split.columns.first, isNull);
    final heatmap = split.columns.last as ActivityHeatmapBlock;
    expect(heatmap.days.map((d) => d.count), [4, 3, 10, 1]);
    expect(heatmap.days.last.date, DateTime(2026, 12, 7));
  });

  test('stats keep their nulls', () {
    final stats =
        (ProfileBlock.tryParse(F.stats()) as StatsOverviewBlock).stats!;
    expect(stats.totalSeries, 513);
    expect(stats.chaptersRead, 8902.5);
    expect(stats.meanScore, 76.8);
    expect(stats.libraryAgeDays, 477);
    final bare = ProfileBlock.tryParse({
      ...F.stats(),
      'data': {'total_series': 0, 'mean_score': null},
    });
    expect((bare as StatsOverviewBlock).stats!.meanScore, isNull);
  });

  test('activity feed reads layout, limit and title with their defaults', () {
    final rail = ProfileBlock.tryParse(F.activityFeed()) as ActivityFeedBlock;
    expect(rail.layout, ActivityFeedLayout.rail);
    expect(rail.limit, 16);
    expect(rail.title, isNull);
    expect(rail.cards.first, isA<ActivitySeriesCard>());

    final list =
        ProfileBlock.tryParse(
              F.activityFeed(
                config: const {'layout': 'list', 'limit': 2, 'title': 'Lately'},
              ),
            )
            as ActivityFeedBlock;
    expect(list.layout, ActivityFeedLayout.list);
    expect(list.title, 'Lately');
    expect(list.shown, hasLength(2));
  });

  test('library row reads its owner entry and series', () {
    final row =
        ProfileBlock.tryParse(
              F.libraryRow(
                config: const {
                  'state': ['reading'],
                  'sort_by': 'updated_at_desc',
                  'title': 'Current rotation',
                  'description': '-->',
                  'limit': 3,
                },
              ),
            )
            as LibraryRowBlock;
    expect(row.sortBy, 'updated_at_desc');
    expect(row.title, 'Current rotation');
    expect(row.description, '-->');
    expect(row.items, hasLength(6));
    expect(row.shown, hasLength(3));
    expect(row.items.first.state, 'reading');
    expect(row.items.first.rating, 100);
    expect(row.items.first.series.id, '1000');
    expect(row.config['state'], ['reading']);
  });

  test('a ready text block reads its config even with data as a list', () {
    final text = ProfileBlock.tryParse(F.text()) as TextBlock;
    expect(text.isReady, isTrue);
    expect(text.title, 'My stacks');
    expect(text.body, startsWith("I haven't"));
  });

  test('stack block uses its title, else the stack title', () {
    final stack = ProfileBlock.tryParse(F.stack()) as StackBlock;
    expect(stack.heading, 'My favorite isekais');
    expect(stack.layout, StackBlockLayout.row);
    expect(stack.numbered, isFalse);
    expect(stack.showDescription, isTrue);
    expect(stack.stack!.entryCount, 12);
    expect(stack.entries.map((e) => e.rank), [1, 2, 3, 4, 5]);
    expect(stack.entries.first.note, startsWith('Crap title'));

    final plain =
        ProfileBlock.tryParse(
              F.stack(config: const {'stack_id': 1, 'layout': 'grid'}),
            )
            as StackBlock;
    expect(plain.heading, 'Trashikais');
    expect(plain.layout, StackBlockLayout.grid);
    expect(plain.numbered, isTrue);
  });

  test('a block that is not ready keeps its reason and no data', () {
    final block = ProfileBlock.tryParse(
      F.unready('stats_overview', state: 'insufficient_data'),
    );
    expect(block!.isReady, isFalse);
    expect(block.state, ProfileBlockState.insufficientData);
    expect(block.stateDescription, startsWith('Add a few'));
    expect((block as StatsOverviewBlock).stats, isNull);

    final invalid = ProfileBlock.tryParse({
      'id': 'x',
      'key': 'retired',
      'version': 0,
      'state': 'invalid',
      'state_description': 'This block type no longer exists.',
      'config': null,
      'data': null,
    });
    expect(invalid, isA<UnknownProfileBlock>());
    expect(invalid!.state, ProfileBlockState.invalid);
  });

  test('a version newer than this app reads is unknown, config kept', () {
    final newer = ProfileBlock.tryParse({
      ...F.libraryRow(),
      'version': ProfileBlock.knownVersions['library_row']! + 1,
    })!;
    expect(newer, isA<UnknownProfileBlock>());
    expect(newer.isSupported, isFalse);
    expect(newer.key, 'library_row');
    expect(newer.config['sort_by'], 'my_rating_desc');

    final older = ProfileBlock.tryParse({...F.libraryRow(), 'version': 1})!;
    expect(older, isA<LibraryRowBlock>());
    expect(older.isSupported, isTrue);
    expect(ProfileBlock.tryParse(F.libraryRow()), isA<LibraryRowBlock>());
  });

  test('a block without a key is dropped', () {
    expect(
      ProfileBlock.listFrom([
        {'id': 'x'},
        'junk',
        F.text(),
      ]),
      hasLength(1),
    );
  });

  test('your own blocks carry the layout and the catalog', () {
    final mine = MyProfileBlocks.fromJson({
      'layout_mode': 'dynamic',
      'blocks': [F.stats(), F.unready('library_row')],
      'layout': [
        {'id': 'stats', 'key': 'stats_overview', 'version': 1, 'config': {}},
        {'id': 'x', 'keep': true},
      ],
      'catalog': [
        {
          'key': 'text',
          'version': 1,
          'config_schema': {'type': 'object'},
        },
        {'version': 1},
      ],
    });
    expect(mine.layoutMode, ProfileLayoutMode.dynamic);
    expect(mine.blocks.map((b) => b.isReady), [true, false]);
    expect(mine.layout, hasLength(2));
    expect(mine.catalog.single.key, 'text');
    expect(mine.catalog.single.configSchema['type'], 'object');
  });
}
