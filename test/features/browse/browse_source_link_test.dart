import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/browse/screens/browse_screen.dart';
import 'package:mangabaka_app/features/series/widgets/entry_list_item.dart';

import '../../support/fake_backend.dart';
import '../../support/fixtures.dart';
import '../../support/test_app.dart';

void main() {
  late FakeBackend backend;

  setUp(() async => backend = await setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  Future<void> pasteInto(WidgetTester tester, String text) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey<BrowseScreenState>();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: BrowseScreen(key: key),
      ),
    );
    key.currentState!.enterSearchMode();
    await tester.pump();
    await tester.enterText(find.byType(TextField), text);
    await settle(tester);
  }

  testWidgets('a pasted tracker link shows its series as the one result', (
    tester,
  ) async {
    await pasteInto(tester, 'https://myanimelist.net/manga/3/Berserk');

    expect(find.byType(EntryListItem), findsOneWidget);
    expect(find.text(Fixtures.seriesJson(3)['title'] as String), findsWidgets);
    expect(
      backend.requests.map((u) => u.path),
      allOf(
        contains('/v1/source/my-anime-list/3'),
        isNot(contains('/v1/series/search')),
      ),
    );
    await disposeApp(tester);
  });

  testWidgets('a link with no MangaBaka series says so', (tester) async {
    await pasteInto(
      tester,
      'https://anilist.co/manga/${FakeBackend.missingSourceId}',
    );

    expect(find.byType(EntryListItem), findsNothing);
    expect(
      find.text(LocalizationService().translate('source_link_not_found')),
      findsOneWidget,
    );
    expect(find.text(LocalizationService().translate('retry')), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('a series hidden by content rating stays hidden', (tester) async {
    // Fixture 2 is rated erotica, outside the default preferences.
    await pasteInto(tester, 'https://anilist.co/manga/2');

    expect(find.byType(EntryListItem), findsNothing);
    expect(
      find.text(LocalizationService().translate('error_content_filtered')),
      findsOneWidget,
    );
    await disposeApp(tester);
  });
}
