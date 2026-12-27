import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/browse/screens/browse_publishers_screen.dart';
import 'package:mangabaka_app/features/browse/screens/browse_results_screen.dart';
import 'package:mangabaka_app/features/browse/screens/browse_screen.dart';
import 'package:mangabaka_app/features/browse/screens/mix_screen.dart';
import 'package:mangabaka_app/features/browse/widgets/shortcuts/shortcut_button.dart';
import 'package:mangabaka_app/features/home/screens/discovery_queue_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stacks_hub_screen.dart';
import 'package:mangabaka_app/shared/transitions/expand_route.dart';

import '../../support/fake_backend.dart';
import '../../support/test_app.dart';

void main() {
  late FakeBackend backend;

  setUpAll(loadAppFonts);
  tearDown(() async {
    DesktopLayout.debugOverride = null;
    await tearDownEnvironment();
  });

  Finder button(String label) => find.widgetWithText(ShortcutButton, label);
  Finder pill(String label) => find.widgetWithText(MbPill, label);

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));
  }

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(420, 1000),
    BrowseFormat format = BrowseFormat.all,
  }) async {
    await tester.runAsync(() async {
      backend = await setUpEnvironment(const Environment());
      await SettingsManager().setBrowseFormat(format);
    });
    DesktopLayout.debugOverride = false;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: const BrowseScreen(),
      ),
    );
    await settle(tester);
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  Map<String, String> lastSearch() => backend.requests
      .lastWhere((uri) => uri.path.endsWith('/series/search'))
      .queryParameters;

  for (final (label, page) in const <(String, Type)>[
    ('MIX', MixScreen),
    ('DISCOVERY QUEUE', DiscoveryQueueScreen),
    ('STACKS', StacksHubScreen),
    ('PUBLISHERS', BrowsePublishersScreen),
    ('TRENDING', BrowseResultsScreen),
    ('MOST POPULAR', BrowseResultsScreen),
    ('TOP COMMUNITY RATED', BrowseResultsScreen),
    ('RECENTLY ADDED', BrowseResultsScreen),
    ('RANDOM', BrowseResultsScreen),
  ]) {
    testWidgets('$label grows into its page and back', (tester) async {
      await pump(tester);
      final from = tester.getRect(button(label));
      await tester.tap(button(label));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      final route = ModalRoute.of(tester.element(find.byType(page)));
      expect(route, isA<ExpandRoute>());
      final clip = tester
          .widget<ClipRRect>(
            find
                .ancestor(
                  of: find.byType(page),
                  matching: find.byType(ClipRRect),
                )
                .first,
          )
          .clipper!
          .getClip(const Size(420, 1000));
      expect(clip.outerRect.top, closeTo(from.top, 2));
      expect(clip.outerRect.height, closeTo(from.height, 4));

      await settle(tester);
      expect(tester.getSize(find.byType(page)), const Size(420, 1000));
      expect(tester.takeException(), isNull);

      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(page), findsNothing);
      expect(button(label), findsOneWidget);
      await finish(tester);
    });
  }

  testWidgets('a picked format counts for every chart and is remembered', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(button('TOP COMMUNITY RATED'));
    await settle(tester);
    expect(lastSearch()['type'], isNull);
    expect(lastSearch()['sort_by'], 'score_desc');
    await tester.binding.handlePopRoute();
    await settle(tester);

    await tester.tap(pill('MANHWA'));
    await settle(tester);
    expect(SettingsManager().browseFormat, BrowseFormat.manhwa);
    await tester.tap(button('RECENTLY ADDED'));
    await settle(tester);
    expect(lastSearch()['type'], 'manhwa');
    expect(lastSearch()['sort_by'], 'latest');
    expect(find.text('Manhwa'), findsOneWidget, reason: 'under the title');
    await finish(tester);
  });

  for (final (format, label) in const [
    (BrowseFormat.oel, 'OEL'),
    (BrowseFormat.other, 'OTHER'),
  ]) {
    testWidgets('$label is a format of its own', (tester) async {
      await pump(tester, format: format);
      expect(
        tester.getRect(pill(label)).right,
        lessThanOrEqualTo(420),
        reason: 'a picked format at the end is scrolled into view',
      );
      await tester.tap(button('MOST POPULAR'));
      await settle(tester);
      expect(lastSearch()['type'], format.name);
      await finish(tester);
    });
  }

  for (final size in const [
    Size(320, 568),
    Size(740, 360),
    Size(800, 1280),
    Size(1280, 800),
  ]) {
    testWidgets('fits $size, also with large text', (tester) async {
      await pump(tester, size: size);
      expect(tester.takeException(), isNull);
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await settle(tester);
      expect(tester.takeException(), isNull);
      await finish(tester);
    });
  }
}
