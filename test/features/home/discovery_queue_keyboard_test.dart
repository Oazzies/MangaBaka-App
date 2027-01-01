import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/widgets/focus_ring.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/home/controllers/discovery_queue_controller.dart';
import 'package:mangabaka_app/features/home/screens/discovery_queue_screen.dart';
import 'package:mangabaka_app/features/home/services/home_service.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/widgets/series_detail_skeleton.dart';

import '../../support/test_app.dart';

class _Home extends Fake implements HomeService {
  @override
  Future<ForYouReadiness?> fetchForYouReadiness({
    bool throwOnError = false,
  }) async => null;

  @override
  Future<List<Series>> fetchForYou({
    int limit = 20,
    bool throwOnError = false,
  }) async => [
    for (var i = 1; i <= 4; i++)
      Series.fromRecommendationJson({'id': i, 'title': 'Series $i'}),
  ];

  @override
  void dispose() {}
}

class _Library extends Fake implements LibraryService {
  final added = <String>[];
  Completer<void>? hold;

  @override
  Future<void> createLibraryEntry(String seriesId, String state) async {
    await hold?.future;
    added.add('$seriesId $state');
  }
}

typedef _Leave =
    FutureOr<void> Function(WidgetTester, DiscoveryQueueController);

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  bool isFocused(Finder label) {
    final focused = FocusManager.instance.primaryFocus?.context;
    var found = false;
    label.evaluate().single.visitAncestorElements((e) {
      found = e == focused;
      return !found && e.widget is! Scaffold;
    });
    return found;
  }

  Future<void> tabTo(WidgetTester tester, Finder label) async {
    for (var i = 0; i < 80; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      if (isFocused(label)) return;
    }
    fail('Tab never reached $label');
  }

  Future<void> open(
    WidgetTester tester,
    DiscoveryQueueController controller,
    Size size,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    DesktopLayout.debugOverride = size.width >= 1000;
    addTearDown(controller.dispose);
    await tester.runAsync(controller.loadQueue);
    await tester.pumpWidget(
      MaterialApp(home: DiscoveryQueueScreen(controller: controller)),
    );
    await settle(tester);
  }

  final add = find.text('+ PLAN TO READ');
  final arrow = find.byIcon(Icons.arrow_drop_down_rounded);

  const sizes = {
    'on a phone': Size(420, 900),
    'above the series on a small desktop window': Size(1100, 800),
    'beside the series on a wide desktop window': Size(1600, 900),
  };
  for (final MapEntry(key: place, value: size) in sizes.entries) {
    for (final label in ['SKIP', 'NOT INTERESTED']) {
      testWidgets('$label $place keeps the keyboard for the next series', (
        tester,
      ) async {
        final controller = DiscoveryQueueController(homeService: _Home());
        await open(tester, controller, size);
        final button = find.text(label);
        final loading = find.byType(SeriesDetailSkeleton);
        await tabTo(tester, button);

        for (var i = 1; i <= 3; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();
          expect(controller.currentIndex, i);
          expect(loading, findsOneWidget);
          expect(isFocused(button), isTrue);

          await settle(tester);
          expect(loading, findsNothing);
          expect(isFocused(button), isTrue);
        }
        expect(
          SettingsManager().dismissedRecommendations,
          hasLength(label == 'SKIP' ? 0 : 3),
        );
        await disposeApp(tester);
      });

      testWidgets('$label $place waits while a series is added', (
        tester,
      ) async {
        final library = _Library()..hold = Completer();
        final controller = DiscoveryQueueController(
          homeService: _Home(),
          libraryService: library,
        );
        await open(tester, controller, size);
        final button = find.text(label);
        await tabTo(tester, button);

        final adding = controller.addToLibrary('reading');
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(controller.currentIndex, 0);
        expect(isFocused(button), isTrue);

        library.hold!.complete();
        await adding;
        await settle(tester);
        expect(isFocused(button), isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await settle(tester);
        expect(controller.currentIndex, 2);
        await disposeApp(tester);
      });
    }

    testWidgets('the add button $place adds one series after another', (
      tester,
    ) async {
      final library = _Library();
      final controller = DiscoveryQueueController(
        homeService: _Home(),
        libraryService: library,
      );
      await open(tester, controller, size);
      await tabTo(tester, add);

      for (var i = 1; i <= 3; i++) {
        library.hold = Completer();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(isFocused(add), isTrue);

        library.hold!.complete();
        await settle(tester);
        expect(library.added, hasLength(i));
        expect(isFocused(add), isTrue);
      }
      expect(library.added, [for (var i = 1; i <= 3; i++) '$i plan_to_read']);
      await disposeApp(tester);
    });

    testWidgets('Space $place presses the add button and opens its menu', (
      tester,
    ) async {
      final library = _Library();
      final controller = DiscoveryQueueController(
        homeService: _Home(),
        libraryService: library,
      );
      await open(tester, controller, size);

      await tabTo(tester, arrow);
      expect(
        find.ancestor(of: arrow, matching: find.byType(FocusRing)),
        paints..rrect(style: PaintingStyle.stroke),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await settle(tester);
      expect(controller.currentIndex, 0);
      await tabTo(tester, find.text('Reading').last);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(find.text('+ READING'), findsOneWidget);
      expect(isFocused(arrow), isTrue);
      expect(library.added, isEmpty);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await settle(tester);
      expect(library.added, ['1 reading']);
      expect(controller.currentIndex, 1);
      await disposeApp(tester);
    });

    for (final (what, leave) in <(String, _Leave)>[
      ('its series', (_, _) {}),
      ('its tab', (tester, _) => tester.tap(find.text('COVERS'))),
      (
        'its series under a dialog',
        (tester, controller) async {
          final page = tester.element(find.byType(DiscoveryQueueScreen));
          showDialog<void>(context: page, builder: (_) => const Dialog());
          await settle(tester);
          controller.skip();
          await settle(tester);
          Navigator.of(page).pop();
        },
      ),
    ]) {
      testWidgets('Space $place skips after the description left with $what', (
        tester,
      ) async {
        final library = _Library();
        final controller = DiscoveryQueueController(
          homeService: _Home(),
          libraryService: library,
        );
        await open(tester, controller, size);
        await tabTo(tester, add);
        final description = find.descendant(
          of: find.byType(SelectionArea),
          matching: find.byType(RichText),
        );
        Focus.of(tester.element(description.first)).requestFocus();
        await tester.pump();
        await leave(tester, controller);
        await settle(tester);

        final index = controller.currentIndex;
        for (var i = 1; i <= 2; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await settle(tester);
          expect(controller.currentIndex, index + i);
        }
        expect(library.added, isEmpty);
        await disposeApp(tester);
      });
    }

    testWidgets('the arrow $place keeps the keyboard while a series is added', (
      tester,
    ) async {
      final library = _Library()..hold = Completer();
      final controller = DiscoveryQueueController(
        homeService: _Home(),
        libraryService: library,
      );
      await open(tester, controller, size);
      await tabTo(tester, arrow);

      await tester.tap(add);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(find.text('Reading'), findsNothing);
      expect(isFocused(arrow), isTrue);

      library.hold!.complete();
      await settle(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(find.text('Reading'), findsOneWidget);
      expect(library.added, ['1 plan_to_read']);
      await disposeApp(tester);
    });
  }
}
