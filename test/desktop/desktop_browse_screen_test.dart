import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/browse/desktop_browse_landing.dart';
import 'package:mangabaka_app/desktop/screens/browse/desktop_browse_screen.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_filter_panel.dart';
import 'package:mangabaka_app/features/browse/widgets/search/mb_search_bar.dart';

import '../support/fake_backend.dart';
import '../support/test_app.dart';

void main() {
  late FakeBackend backend;

  setUpAll(loadAppFonts);
  setUp(() async {
    backend = await setUpEnvironment(const Environment(populated: false));
  });
  tearDown(tearDownEnvironment);

  String t(String key) => LocalizationService().translate(key);
  final landing = find.byType(DesktopBrowseLanding);

  Future<void> search(WidgetTester tester, String text) async {
    DesktopLayout.debugOverride = true;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1400, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: const Scaffold(body: DesktopBrowseScreen()),
      ),
    );
    await settle(tester);
    expect(landing, findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byType(MBSearchBar),
        matching: find.byType(EditableText),
      ),
      text,
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await settle(tester);
  }

  testWidgets('a search without results says so', (tester) async {
    await search(tester, 'zzzz');
    expect(landing, findsNothing);
    expect(find.text(t('no_results')), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('"Clear all" on Publishers goes back to the start', (
    tester,
  ) async {
    await search(tester, 'kod');
    final publishers = find.text(t('publishers').toUpperCase());
    await tester.tap(publishers.first);
    await settle(tester);
    expect(find.byType(DesktopFilterPanel), findsNothing);

    final asked = backend.requests.length;
    await tester.tap(find.text(t('clear_all').toUpperCase()));
    await settle(tester);
    expect(landing, findsOneWidget);
    expect(find.byType(DesktopFilterPanel), findsOneWidget);
    expect(
      backend.requests.skip(asked).where((u) => u.path.contains('publisher')),
      isEmpty,
    );
    await disposeApp(tester);
  });

  testWidgets('a picked language narrows the search', (tester) async {
    await search(tester, 'zzzz');
    final chip = find
        .widgetWithText(DesktopTriChip, t('language_ko'), skipOffstage: false)
        .first;
    await tester.scrollUntilVisible(
      chip,
      300,
      scrollable: find
          .descendant(
            of: find.byType(DesktopFilterPanel),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await settle(tester);

    final asked = backend.requests.length;
    await tester.tap(chip);
    await settle(tester);

    final searches = backend.requests
        .skip(asked)
        .where((u) => u.path.endsWith('/series/search'));
    expect(searches, isNotEmpty);
    expect(searches.last.queryParametersAll['available_language'], ['ko']);
    await disposeApp(tester);
  });
}
