import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_profile_block_rails.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_card_tile.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_rail.dart';
import 'package:mangabaka_app/features/profile/models/profile_block.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_block_rails.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_blocks_view.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_heatmap_block.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_series_tile.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_unready_block.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_bio_image.dart';
import 'package:mangabaka_app/features/stacks/screens/stack_detail_screen.dart';
import 'package:mangabaka_app/features/stacks/widgets/stack_detail_components.dart';

import '../../support/profile_block_fixtures.dart';
import '../../support/test_app.dart';

typedef F = ProfileBlockFixtures;

void main() {
  setUp(() async => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  Future<void> pump(
    WidgetTester tester,
    List<Map<String, dynamic>> raw, {
    double width = 390,
    bool own = false,
    VoidCallback? onOpenActivity,
    ProfileBlockRails rails = const PhoneProfileBlockRails(),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: Scaffold(
          body: ListView(
            children: [
              ProfileBlocksView(
                blocks: ProfileBlock.listFrom(raw),
                options: ProfileBlockOptions(
                  rails: rails,
                  own: own,
                  onOpenActivity: onOpenActivity,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('renders each known block and skips an unknown key', (
    tester,
  ) async {
    await pump(tester, F.all(), width: 1100);
    expect(find.text('AT A GLANCE'), findsOneWidget);
    expect(find.byType(ActivityHeatmap), findsOneWidget);
    expect(find.byType(ActivityRail), findsOneWidget);
    expect(find.text('HIGHEST RATED'), findsOneWidget);
    expect(find.text('RECENTLY CHANGED'), findsOneWidget);
    expect(find.text('MY STACKS'), findsOneWidget);
    expect(find.text('MY FAVORITE ISEKAIS'), findsOneWidget);
    expect(find.byType(ProfileBlockView), findsNWidgets(9));
    await disposeApp(tester);
  });

  testWidgets('a split sits side by side when wide, stacked when narrow', (
    tester,
  ) async {
    final split = F.split([F.stats(), F.heatmap()]);
    await pump(tester, [split], width: 844);
    final stats = tester.getTopLeft(find.text('AT A GLANCE'));
    final heat = tester.getTopLeft(find.text('ACTIVITY HEATMAP'));
    expect(stats.dy, heat.dy);
    expect(heat.dx, greaterThan(stats.dx));

    await pump(tester, [split], width: 390);
    final stacked = tester.getTopLeft(find.text('ACTIVITY HEATMAP'));
    expect(
      stacked.dy,
      greaterThan(tester.getTopLeft(find.text('AT A GLANCE')).dy),
    );
    expect(tester.takeException(), isNull);
    await disposeApp(tester);
  });

  for (final (name, rails) in [
    ('phone', const PhoneProfileBlockRails() as ProfileBlockRails),
    ('desktop', const DesktopProfileBlockRails()),
  ]) {
    testWidgets('$name headings side by side line up with or without actions', (
      tester,
    ) async {
      await pump(
        tester,
        [
          F.split([F.stats(), F.heatmap()], id: 'a'),
          F.split([F.stats(), F.libraryRow()], id: 'b'),
        ],
        width: 1300,
        rails: rails,
        onOpenActivity: () {},
      );
      double top(String text, int i) =>
          tester.getTopLeft(find.text(text).at(i)).dy;
      expect(top('AT A GLANCE', 0), top('ACTIVITY HEATMAP', 0));
      expect(top('AT A GLANCE', 1), top('HIGHEST RATED', 0));
      await disposeApp(tester);
    });
  }

  testWidgets('a split with one column left shows it full width', (
    tester,
  ) async {
    await pump(tester, [
      F.split([null, F.text(title: 'Only')]),
    ]);
    expect(find.text('ONLY'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('images in a stranger\'s text open only from the web', (
    tester,
  ) async {
    await pump(tester, [F.text(body: '![a local file](file:///etc/hosts)')]);
    expect(find.byType(ProfileBioImage), findsOneWidget);
    expect(find.text('a local file'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('a block that goes away keeps the blocks below mounted', (
    tester,
  ) async {
    Element stack() => tester.element(
      find.byWidgetPredicate(
        (w) => w is ProfileBlockView && w.block.id == 'stack',
      ),
    );
    await pump(tester, [F.text(id: 'intro'), F.stack()]);
    final before = stack();
    await pump(tester, [F.stack()]);
    expect(stack(), same(before));
    await disposeApp(tester);
  });

  testWidgets('a block this app cannot read yet shows only on your own page', (
    tester,
  ) async {
    final newer = {...F.text(title: 'From the future'), 'version': 99};
    await pump(tester, [newer]);
    expect(find.byType(ProfileUnreadyBlock), findsNothing);
    await pump(tester, [newer], own: true);
    expect(find.byType(ProfileUnreadyBlock), findsOneWidget);
    expect(find.text('FROM THE FUTURE'), findsOneWidget);
    expect(
      find.text(LocalizationService().translate('profile_block_unsupported')),
      findsOneWidget,
    );
    await disposeApp(tester);
  });

  testWidgets('a spoiler stack hides until revealed, except on your page', (
    tester,
  ) async {
    await pump(tester, [F.stack(spoiler: true)]);
    expect(find.text('MY FAVORITE ISEKAIS'), findsOneWidget);
    expect(find.byType(StackSpoilerGate), findsOneWidget);
    expect(find.byType(ProfileSeriesTile), findsNothing);
    expect(find.textContaining('perfect collection'), findsNothing);
    await tester.tap(find.byType(TextButton));
    await settle(tester);
    expect(find.byType(StackSpoilerGate), findsNothing);
    expect(find.byType(ProfileSeriesTile), findsWidgets);

    await pump(tester, [F.stack(id: 'mine', spoiler: true)], own: true);
    expect(find.byType(StackSpoilerGate), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('a stack with nothing left in it is left out', (tester) async {
    await pump(tester, [F.stack(count: 0), F.text()]);
    expect(find.text('MY FAVORITE ISEKAIS'), findsNothing);
    expect(find.text('MY STACKS'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('blocks that are not ready show only on your own page', (
    tester,
  ) async {
    final blocks = [F.unready('library_row'), F.text()];
    await pump(tester, blocks);
    expect(find.byType(ProfileUnreadyBlock), findsNothing);

    await pump(tester, blocks, own: true);
    expect(find.byType(ProfileUnreadyBlock), findsOneWidget);
    expect(find.text('LIBRARY ROW'), findsOneWidget);
    expect(find.text('Add a few more series to show this.'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('a library row uses its title and shows the owner state', (
    tester,
  ) async {
    await pump(tester, [
      F.libraryRow(
        config: const {
          'sort_by': 'updated_at_desc',
          'title': 'Current rotation',
        },
        count: 3,
      ),
    ]);
    expect(find.text('CURRENT ROTATION'), findsOneWidget);
    expect(find.byType(ProfileSeriesTile), findsNWidgets(3));
    expect(find.text('Reading'), findsNWidgets(3));
    await disposeApp(tester);
  });

  testWidgets('a row of one state does not repeat it under every cover', (
    tester,
  ) async {
    await pump(tester, [
      F.libraryRow(
        config: const {
          'sort_by': 'updated_at_desc',
          'state': ['reading'],
        },
        count: 3,
      ),
    ]);
    expect(find.byType(ProfileSeriesTile), findsNWidgets(3));
    expect(find.text('Reading'), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('an activity list shows cards and opens the full feed', (
    tester,
  ) async {
    var opened = 0;
    await pump(tester, [
      F.activityFeed(config: const {'layout': 'list', 'limit': 2}),
    ], onOpenActivity: () => opened++);
    expect(find.byType(ActivityCardTile), findsNWidgets(2));
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    expect(opened, 1);
    await disposeApp(tester);
  });

  testWidgets('a numbered stack grid shows ranks and opens the stack', (
    tester,
  ) async {
    await pump(tester, [
      F.stack(
        config: const {'stack_id': 1, 'layout': 'grid', 'numbered': true},
        count: 3,
      ),
    ]);
    expect(find.text('TRASHIKAIS'), findsOneWidget);
    expect(
      find.text('A (almost) perfect collection of isekai series'),
      findsOneWidget,
    );
    for (final rank in ['1', '2', '3']) {
      expect(find.text(rank), findsOneWidget);
    }
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await settle(tester);
    expect(find.byType(StackDetailScreen), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('the heatmap fits a phone and a desktop column', (tester) async {
    for (final width in [320.0, 390.0, 1400.0]) {
      await pump(tester, [F.heatmap()], width: width);
      expect(tester.takeException(), isNull);
      final size = tester.getSize(find.byType(ActivityHeatmap));
      expect(size.width, lessThanOrEqualTo(width));
    }
    await disposeApp(tester);
  });
}
