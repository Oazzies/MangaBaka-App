import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/features/browse/screens/browse_results_screen.dart';
import 'package:mangabaka_app/features/browse/screens/mix_screen.dart';
import 'package:mangabaka_app/features/home/models/home_layout.dart';
import 'package:mangabaka_app/features/home/screens/home_customize_screen.dart';
import 'package:mangabaka_app/features/home/screens/home_screen.dart';
import 'package:mangabaka_app/features/home/screens/upcoming_works_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/my_stacks_screen.dart';

import '../../support/fake_backend.dart';
import '../../support/fixtures.dart';
import '../../support/test_app.dart';

class _Backend extends FakeBackend {
  @override
  (int, Object?) respond(Uri uri) {
    if (!uri.path.endsWith('/readers-also-like')) return super.respond(uri);
    requests.add(uri);
    return (
      200,
      {
        'data': [
          for (var i = 70; i < 80; i++) {'series': Fixtures.seriesJson(i)},
        ],
      },
    );
  }
}

void main() {
  late _Backend backend;

  setUp(() async {
    await setUpEnvironment(const Environment());
    HttpOverrides.global = backend = _Backend();
    final library = Fixtures.library(6);
    final database = getIt<AppDatabase>();
    await database.seriesDao.upsertSeries([for (final e in library) e.series]);
    await database.libraryEntriesDao.upsertLibraryEntries(library);
  });
  tearDown(tearDownEnvironment);

  String t(String key) => LocalizationService().translate(key).toUpperCase();

  Future<void> pumpHome(WidgetTester tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 6000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await settle(tester);
    await settle(tester);
  }

  Finder header(String title) => find.ancestor(
    of: find.textContaining(title),
    matching: find.byType(MbSectionHeader),
  );

  Finder arrow(String title) => find.descendant(
    of: header(title),
    matching: find.byIcon(Icons.arrow_forward_rounded),
  );

  Future<void> open(WidgetTester tester, String title) async {
    await tester.tap(arrow(title));
    await settle(tester);
    await settle(tester);
  }

  testWidgets('For You opens all recommendations, a page at a time', (
    tester,
  ) async {
    await pumpHome(tester);
    backend.requests.clear();
    await open(tester, t('for_you'));
    expect(find.byType(BrowseResultsScreen), findsOneWidget);
    final asked = backend.requests.firstWhere(
      (u) => u.path.endsWith('/my/series/recommendations'),
    );
    expect(asked.queryParameters['page'], '1');
    expect(asked.queryParameters.containsKey('sort_by'), isFalse);
    await disposeApp(tester);
  });

  testWidgets('New Releases opens the same search as its rail', (tester) async {
    await pumpHome(tester);
    backend.requests.clear();
    await open(tester, t('new_releases'));
    expect(find.byType(BrowseResultsScreen), findsOneWidget);
    final asked = backend.requests
        .firstWhere((u) => u.path.endsWith('/series/search'))
        .queryParameters;
    expect(asked['sort_by'], 'published_start_date_desc');
    expect(asked, contains('published_start_date_lower'));
    await disposeApp(tester);
  });

  testWidgets('sections the API has no full list for show no arrow', (
    tester,
  ) async {
    await pumpHome(tester);
    for (final key in ['rising', 'hidden_gems']) {
      expect(header(t(key)), findsOneWidget);
      expect(arrow(t(key)), findsNothing);
    }
    await disposeApp(tester);
  });

  testWidgets('Because you read starts a mix from that series', (tester) async {
    await pumpHome(tester);
    await open(tester, t('home_because_you_read'));
    final mix = tester.widget<MixScreen>(find.byType(MixScreen));
    expect(mix.seed, isNotNull);
    await disposeApp(tester);
  });

  testWidgets('your week opens the calendar on the library', (tester) async {
    await pumpHome(tester);
    await open(tester, t('home_your_week'));
    final calendar = find.byType(UpcomingWorksScreen);
    expect(tester.widget<UpcomingWorksScreen>(calendar).onlyLibrary, isTrue);
    await disposeApp(tester);
  });

  testWidgets('followed stacks open on their tab', (tester) async {
    await pumpHome(tester);
    await open(tester, t('home_followed_stacks'));
    final stacks = find.byType(MyStacksScreen);
    expect(tester.widget<MyStacksScreen>(stacks).followed, isTrue);
    expect(
      backend.requests.where((u) => u.path.endsWith('/my/stacks/followed')),
      hasLength(greaterThan(1)),
    );
    await disposeApp(tester);
  });

  testWidgets('a section hidden while customizing is gone on return', (
    tester,
  ) async {
    await pumpHome(tester);
    expect(header(t('popular_publishers')), findsNothing);
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await settle(tester);
    expect(find.byType(HomeCustomizeScreen), findsOneWidget);
    await tester.runAsync(
      HomeLayout.initial.toggled(HomeSection.hiddenGems).store,
    );
    await tester.pump();
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(HomeCustomizeScreen), findsNothing);
    expect(header(t('hidden_gems')), findsNothing);
    expect(header(t('rising')), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('with everything hidden Home offers the way back', (
    tester,
  ) async {
    var layout = HomeLayout.initial;
    for (final s in HomeSection.values) {
      layout = layout.toggled(s);
    }
    await tester.runAsync(layout.store);
    await pumpHome(tester);
    expect(find.byType(MbSectionHeader), findsNothing);
    await tester.tap(find.text(t('home_customize')));
    await settle(tester);
    expect(find.byType(HomeCustomizeScreen), findsOneWidget);
    await disposeApp(tester);
  });
}
