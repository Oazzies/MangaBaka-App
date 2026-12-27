import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_cover_card.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_cover.dart';
import 'package:mangabaka_app/features/navigation/models/nav_destinations.dart';
import 'package:mangabaka_app/features/news/widgets/news_card.dart';
import 'package:mangabaka_app/features/news/widgets/news_series_drawer.dart';

import '../support/fake_backend.dart';
import '../support/fixtures.dart';
import '../support/test_app.dart';

/// A release list of thirty series, one of them in the library, and a review.
class _Backend extends FakeBackend {
  @override
  (int, Object?) respond(Uri uri) {
    if (!uri.path.endsWith('/news')) return super.respond(uri);
    final type = uri.queryParameters['type'];
    return (
      200,
      {
        'data': [
          if (uri.queryParameters['page'] == '1')
            for (final article in [
              {
                ...Fixtures.newsJson(1),
                'id': 'list',
                'title': 'This week in stores',
                'type': 'releases',
                'series': [
                  for (var i = 0; i < 29; i++)
                    {...Fixtures.seriesJson(i), 'id': 9000 + i},
                  Fixtures.seriesJson(3),
                ],
              },
              {
                ...Fixtures.newsJson(2),
                'id': 'review',
                'title': 'Worth a read',
                'type': 'review',
                'series': [
                  {...Fixtures.seriesJson(5), 'id': 9100},
                ],
              },
            ])
              if (type == null || article['type'] == type) article,
        ],
      },
    );
  }
}

void main() {
  setUpAll(loadAppFonts);

  setUp(() async {
    await setUpEnvironment(const Environment());
    HttpOverrides.global = _Backend();
  });

  tearDown(tearDownEnvironment);

  Future<void> open(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 700);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(desktopApp(destination: NavTabs.news));
    await settle(tester);
  }

  testWidgets('the rest of a release list opens in a dialog', (tester) async {
    await open(tester);
    final card = find.byType(NewsCard).first;
    final shown = find.descendant(
      of: card,
      matching: find.byType(DesktopCoverCard),
    );
    final hidden = 30 - shown.evaluate().length;
    expect(
      find.descendant(of: card, matching: find.byType(UpcomingLibraryMark)),
      findsOneWidget,
      reason: 'the one in the library comes first',
    );

    await tester.tap(find.text('+$hidden'));
    await settle(tester);
    expect(find.byType(NewsSeriesDrawer), findsOneWidget);
    expect(find.text('30 SERIES'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('a release list on its own day takes both columns', (
    tester,
  ) async {
    await open(tester);
    double widthOf(String title) => tester
        .getSize(
          find.ancestor(of: find.text(title), matching: find.byType(NewsCard)),
        )
        .width;

    expect(
      widthOf('This week in stores'),
      greaterThan(widthOf('Worth a read') * 2),
    );
    await disposeApp(tester);
  });

  testWidgets('shows one kind, or only the library', (tester) async {
    await open(tester);
    expect(find.text('This week in stores'), findsOneWidget);

    await tester.tap(find.text('REVIEWS'));
    await settle(tester);
    expect(find.text('Worth a read'), findsOneWidget);
    expect(find.text('This week in stores'), findsNothing);

    await tester.tap(find.text('ALL'));
    await settle(tester);
    await tester.tap(find.text('FROM LIBRARY'));
    await settle(tester);
    expect(find.text('This week in stores'), findsOneWidget);
    expect(find.text('Worth a read'), findsNothing);
    await disposeApp(tester);
  });
}
