import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/widgets/design/mb_cover.dart';
import 'package:mangabaka_app/desktop/screens/home/desktop_upcoming_rail.dart';
import 'package:mangabaka_app/features/home/models/upcoming_data.dart';
import 'package:mangabaka_app/features/home/models/upcoming_release.dart';

import '../features/home/upcoming_fakes.dart';
import '../support/test_app.dart';

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  late List<UpcomingRelease> opened;
  late int calendar;

  Future<void> pump(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1100, 700);
    addTearDown(tester.view.reset);
    opened = [];
    calendar = 0;
    final view = ValueNotifier(const DesktopUpcomingView());
    addTearDown(view.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: DesktopUpcomingRail(
              data: UpcomingData(
                works: [
                  work(1),
                  work(2),
                  work(20, series: 2, medium: 'digital'),
                ],
                series: {'1': seriesInfo(1), '2': seriesInfo(2)},
                libraryCovers: const {'2': ''},
              ),
              loading: false,
              loadingMore: false,
              loadMoreFailed: false,
              onLoadMore: () {},
              onOpenCalendar: () => calendar++,
              onOpenRelease: opened.add,
              view: view,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('every release has its cover, one card per volume', (
    tester,
  ) async {
    await pump(tester);
    expect(find.byType(MbCover), findsNWidgets(2));
    expect(find.byIcon(Icons.book_outlined), findsNothing);
    expect(find.text('Series 2'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('From Library keeps only library series', (tester) async {
    await pump(tester);
    await tester.tap(find.text('FROM LIBRARY'));
    await tester.pump();
    expect(find.text('Series 1'), findsNothing);
    await tester.tap(find.text('Series 2'));
    expect(opened.single.work.seriesId, 2);
    await disposeApp(tester);
  });

  testWidgets('the header opens the whole calendar', (tester) async {
    await pump(tester);
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    expect(calendar, 1);
    await disposeApp(tester);
  });
}
