import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/widgets/design/mb_cover.dart';
import 'package:mangabaka_app/features/home/screens/upcoming_works_screen.dart';
import 'package:mangabaka_app/features/home/services/upcoming_service.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_day_label.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_day_strip.dart';

import '../../support/test_app.dart';
import 'upcoming_fakes.dart';

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  String t(String key) => LocalizationService().translate(key);
  String upper(String key) => t(key).toUpperCase();

  final today = DateTime.now();
  DateTime inDays(int days) =>
      DateTime(today.year, today.month, today.day + days);
  String iso(int days) => inDays(days).toIso8601String().substring(0, 10);

  final works = [
    work(1, day: iso(2), publisher: 'Viz'),
    work(2, day: iso(2), publisher: 'Yen Press'),
    for (var i = 10; i < 30; i++) work(i, day: iso(3)),
    work(3, day: iso(4), medium: 'digital'),
  ];

  Future<void> pump(
    WidgetTester tester, {
    UpcomingData? initial,
    DateTime? day,
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: UpcomingWorksScreen(
          initial: initial,
          day: day,
          service: upcomingService(
            FakeUpcomingHome([works], today: inDays(0)),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  double offset(WidgetTester tester) => tester
      .widget<CustomScrollView>(find.byType(CustomScrollView))
      .controller!
      .offset;

  testWidgets('From Library narrows the list to library series', (
    tester,
  ) async {
    final base = UpcomingData(works: works, libraryCovers: const {'2': ''});
    await pump(tester, initial: base);
    expect(find.text('Series 1'), findsOneWidget);
    expect(find.text('Series 2'), findsOneWidget);

    await tester.tap(find.text('FROM LIBRARY'));
    await tester.pump();
    expect(find.text('Series 1'), findsNothing);
    expect(find.text('Series 2'), findsOneWidget);

    await tester.tap(find.text(upper('all')));
    await tester.pump();
    expect(find.text('Series 1'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('works without an image of their own show a cover', (
    tester,
  ) async {
    await pump(tester);
    expect(find.byIcon(Icons.book_outlined), findsNothing);
    expect(find.byType(MbCover), findsWidgets);
    await disposeApp(tester);
  });

  testWidgets('a day in the strip scrolls the list to that day', (
    tester,
  ) async {
    await pump(tester);
    expect(offset(tester), 0);
    final strip = find.byType(UpcomingDayStrip);
    await tester.tap(
      find.descendant(of: strip, matching: find.text('${inDays(3).day}')),
    );
    await tester.pumpAndSettle();

    final heading = find.descendant(
      of: find.byType(CustomScrollView),
      matching: find.text(UpcomingDayLabel.date(inDays(3)).toUpperCase()),
    );
    final list = tester.getTopLeft(find.byType(CustomScrollView)).dy;
    expect(offset(tester), greaterThan(0));
    expect(tester.getTopLeft(heading).dy - list, inInclusiveRange(0, 24));
    await disposeApp(tester);
  });

  testWidgets('a first load that failed can be tried again', (tester) async {
    final home = FakeUpcomingHome([works], today: inDays(0))..failPages = true;
    await tester.pumpWidget(
      MaterialApp(home: UpcomingWorksScreen(service: upcomingService(home))),
    );
    await settle(tester);
    expect(find.text('Series 1'), findsNothing);

    home.failPages = false;
    await tester.tap(find.text(upper('retry')));
    await settle(tester);
    expect(find.text('Series 1'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('opens on the day it was asked for', (tester) async {
    await pump(tester, day: inDays(3));
    expect(offset(tester), greaterThan(0));
    await disposeApp(tester);
  });

  testWidgets('search opens from the right, narrows, and back leaves it', (
    tester,
  ) async {
    await pump(tester);
    final button = find.byKey(const ValueKey('section_search'));
    expect(tester.getCenter(button).dx, greaterThan(300));
    await tester.tap(button);
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    expect(tester.getSize(field).width, greaterThan(300));

    await tester.enterText(field, 'yen');
    await tester.pump();
    expect(find.text('Series 2'), findsOneWidget);
    expect(find.text('Series 1'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(UpcomingWorksScreen), findsOneWidget);
    expect(field, findsNothing);
    expect(find.text('Series 1'), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('the filter sheet narrows by format', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('section_search')));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.filter_list_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text(upper('medium_digital')));
    await tester.pump();
    await tester.tap(find.text(upper('apply')));
    await tester.pumpAndSettle();

    expect(find.text('Series 3'), findsOneWidget);
    expect(find.text('Series 1'), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('the switch reads From Library in every language', (
    tester,
  ) async {
    const expected = {
      'en': 'From Library',
      'de': 'Aus Bibliothek',
      'es': 'De la biblioteca',
      'fr': 'De la bibliothèque',
      'ja': 'ライブラリから',
      'as': 'লাইব্ৰেৰীৰ পৰা',
    };
    for (final MapEntry(:key, :value) in expected.entries) {
      await tester.runAsync(() => LocalizationService().setLanguage(key));
      expect(t('upcoming_from_library'), value);
    }
  });

  for (final size in const [
    Size(844, 390),
    Size(1000, 700),
    Size(1600, 900),
    Size(320, 600),
  ]) {
    testWidgets('lays out at ${size.width}x${size.height}', (tester) async {
      await pump(tester, size: size);
      expect(tester.takeException(), isNull);
      expect(find.text('Series 1'), findsOneWidget);
      await disposeApp(tester);
    });
  }
}
