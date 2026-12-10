import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/desktop/screens/home/desktop_upcoming_rail.dart';
import 'package:mangabaka_app/desktop/widgets/series_hover_preview.dart';
import 'package:mangabaka_app/features/home/services/upcoming_loader.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';
import 'package:mangabaka_app/features/series/services/series_cover_queue.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';

import '../support/fixtures.dart';
import '../support/test_app.dart';

Set<String> _onScreen(WidgetTester tester) {
  final viewport = tester.getRect(find.byType(ListView));
  return {
    for (final e in find.byType(SeriesHoverPreview).evaluate())
      if (tester.getRect(find.byWidget(e.widget)).overlaps(viewport))
        (e.widget as SeriesHoverPreview).seriesId!,
  };
}

Widget _rail(
  SeriesCoverQueue covers,
  List<SeriesWork> works,
  ValueNotifier<DesktopUpcomingView> view, {
  bool onScreen = true,
}) => MaterialApp(
  home: Scaffold(
    body: SizedBox(
      width: 320,
      child: DesktopUpcomingRail(
        seriesService: SeriesService(),
        covers: covers,
        onScreen: onScreen,
        data: UpcomingData(
          works: works,
          librarySeriesIds: const {},
          libraryCovers: const {},
        ),
        loading: false,
        loadingMore: false,
        loadMoreFailed: false,
        onLoadMore: () {},
        view: view,
      ),
    ),
  ),
);

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  testWidgets('only cards on screen ask for a cover, not those scrolled past', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1100, 700);
    addTearDown(tester.view.reset);

    final requests = <List<String>>[];
    final covers = SeriesCoverQueue(
      fetch: (ids) async {
        requests.add(ids);
        return <String, Series?>{for (final id in ids) id: null};
      },
      gap: Duration.zero,
    );
    addTearDown(covers.dispose);
    final view = ValueNotifier(const DesktopUpcomingView());
    addTearDown(view.dispose);
    final works = [
      for (final json in Fixtures.workList(40)) SeriesWork.fromJson(json),
    ];

    await tester.pumpWidget(_rail(covers, works, view));
    await tester.pump(const Duration(milliseconds: 400));

    expect(requests, hasLength(1));
    final first = requests.single;
    expect(first.toSet(), _onScreen(tester));
    expect(first.length, lessThan(works.length ~/ 2));
    expect(first, contains('${works.first.seriesId}'));
    expect(first, isNot(contains('${works.last.seriesId}')));

    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));

    final requested = {for (final r in requests) ...r};
    expect(requests, hasLength(2));
    expect(requests.last.toSet(), _onScreen(tester));
    expect(requests.last.toSet().intersection(first.toSet()), isEmpty);
    expect(requested.length, lessThan(works.length ~/ 2));
    await disposeApp(tester);
  });

  testWidgets('a closed slide-over asks for no covers', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1100, 700);
    addTearDown(tester.view.reset);

    final requests = <List<String>>[];
    final covers = SeriesCoverQueue(
      fetch: (ids) async {
        requests.add(ids);
        return <String, Series?>{for (final id in ids) id: null};
      },
      gap: Duration.zero,
    );
    addTearDown(covers.dispose);
    final view = ValueNotifier(const DesktopUpcomingView());
    addTearDown(view.dispose);
    final works = [
      for (final json in Fixtures.workList(10)) SeriesWork.fromJson(json),
    ];

    await tester.pumpWidget(_rail(covers, works, view, onScreen: false));
    await tester.pump(const Duration(seconds: 1));
    expect(requests, isEmpty);

    await tester.pumpWidget(_rail(covers, works, view));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(_rail(covers, works, view, onScreen: false));
    await tester.pump(const Duration(seconds: 1));
    expect(requests, isEmpty);

    await tester.pumpWidget(_rail(covers, works, view));
    await tester.pump(const Duration(seconds: 1));
    expect(requests, hasLength(1));
    await disposeApp(tester);
  });
}
