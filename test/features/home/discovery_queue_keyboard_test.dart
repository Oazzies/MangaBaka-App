import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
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
  final saved = Completer<void>();

  @override
  Future<void> createLibraryEntry(String seriesId, String state) =>
      saved.future;
}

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
        final library = _Library();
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

        library.saved.complete();
        await adding;
        await settle(tester);
        expect(isFocused(button), isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await settle(tester);
        expect(controller.currentIndex, 2);
        await disposeApp(tester);
      });
    }
  }
}
