import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/network/paged_list.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_status_controller.dart';
import 'package:mangabaka_app/features/stacks/models/stack_summary.dart';
import 'package:mangabaka_app/features/stacks/models/stacks_list_source.dart';
import 'package:mangabaka_app/features/stacks/screens/my_stacks_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stacks_hub_screen.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';
import 'package:mangabaka_app/features/stacks/widgets/stack_card.dart';
import 'package:mangabaka_app/features/stacks/widgets/stacks_grid.dart';

import '../../support/test_app.dart';
import 'fake_stack_service.dart';
import 'stack_fixtures.dart';

class _PagedStacks extends FakeStacksService {
  int mineCount = 24;
  bool fail = false;
  Completer<void>? hold;
  final List<int> minePages = [];

  @override
  Future<PagedList<StackSummary>> mine({int page = 1, int limit = 24}) async {
    minePages.add(page);
    if (fail) throw Exception('offline');
    final ids = [for (var i = 1; i <= mineCount; i++) i];
    return PagedList([
      for (final id in ids.skip((page - 1) * 24).take(24))
        StackSummary.fromJson(stackSummaryJson(id: id)),
    ], hasNext: page * 24 < mineCount);
  }

  @override
  Future<PagedList<StackSummary>> saved({int page = 1, int limit = 24}) async {
    await hold?.future;
    return super.saved(page: page, limit: limit);
  }

  @override
  Future<PagedList<StackSummary>> followed({
    int page = 1,
    int limit = 24,
  }) async {
    await hold?.future;
    return super.followed(page: page, limit: limit);
  }

  @override
  Future<PagedList<StackSummary>> browse({
    int page = 1,
    int limit = 24,
    bool featured = false,
  }) async {
    if (fail) throw Exception('offline');
    return super.browse(page: page, limit: limit, featured: featured);
  }
}

void main() {
  late _PagedStacks stacks;

  setUpAll(loadAppFonts);
  setUp(() async {
    await setUpEnvironment(const Environment());
    stacks = _PagedStacks();
    await getIt.unregister<StackService>();
    await getIt.unregister<StackStatusController>();
    getIt
      ..registerSingleton<StackService>(stacks)
      ..registerSingleton<StackStatusController>(
        StackStatusController(
          service: stacks,
          auth: getIt<ProfileAuthService>(),
        ),
      );
  });
  tearDown(tearDownEnvironment);

  String t(String key) => LocalizationService().translate(key);

  // Not `settle`: in real time the covers would start to download.
  Future<void> tick(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> show(
    WidgetTester tester,
    Widget screen, {
    double? height,
  }) async {
    DesktopLayout.debugOverride = false;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = Size(412, height ?? 892);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: screen,
      ),
    );
    await tick(tester);
  }

  Future<void> pull(WidgetTester tester) async {
    final height = tester.view.physicalSize.height;
    await tester.timedDragFrom(
      Offset(200, height * 0.45),
      Offset(0, height * 0.45),
      const Duration(milliseconds: 300),
    );
    await tick(tester);
  }

  ScrollPosition position(WidgetTester tester) =>
      tester.state<ScrollableState>(find.byType(Scrollable).first).position;

  Future<void> showThreePages(WidgetTester tester) async {
    stacks.mineCount = 60;
    await show(tester, const MyStacksScreen());
    while (stacks.minePages.length < 3) {
      position(tester).jumpTo(position(tester).maxScrollExtent);
      await tick(tester);
    }
  }

  testWidgets('a failed refresh keeps My Stacks and can be tried again', (
    tester,
  ) async {
    stacks.mineCount = 3;
    await show(tester, const MyStacksScreen(), height: 1400);
    expect(find.byType(StackCard), findsNWidgets(3));

    stacks.fail = true;
    await pull(tester);
    expect(stacks.minePages, [1, 1], reason: 'a short list refreshes too');
    expect(find.byType(StackCard), findsNWidgets(3));
    expect(find.text(t('retry')), findsOneWidget);

    stacks
      ..fail = false
      ..mineCount = 4;
    await tester.tap(find.text(t('retry')));
    await tick(tester);
    expect(find.byType(StackCard), findsNWidgets(4));
    expect(find.text(t('retry')), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('the last stack and a failed load end above New stack', (
    tester,
  ) async {
    stacks.mineCount = 10;
    await show(tester, const MyStacksScreen());
    final button = find.byType(FloatingActionButton);
    position(tester).jumpTo(position(tester).maxScrollExtent);
    await tick(tester);
    expect(
      tester.getBottomLeft(find.byType(StackCard).last).dy,
      lessThanOrEqualTo(tester.getTopLeft(button).dy),
    );

    stacks.fail = true;
    getIt<StackStatusController>().markListsChanged();
    await tick(tester);
    position(tester).jumpTo(position(tester).maxScrollExtent);
    await tick(tester);
    expect(
      tester.getBottomLeft(find.text(t('retry'))).dy,
      lessThanOrEqualTo(tester.getTopLeft(button).dy),
    );
    await disposeApp(tester);
  });

  testWidgets('a changed stack leaves My Stacks where it was', (tester) async {
    await showThreePages(tester);
    position(tester).jumpTo(5000);
    await tick(tester);

    stacks.minePages.clear();
    getIt<StackStatusController>().markListsChanged();
    await tick(tester);
    expect(stacks.minePages, [1, 2, 3]);
    expect(position(tester).pixels, 5000);
    await disposeApp(tester);
  });

  testWidgets('Retry after a failed refresh brings back every page', (
    tester,
  ) async {
    await showThreePages(tester);
    position(tester).jumpTo(0);
    await tick(tester);

    stacks.fail = true;
    await pull(tester);
    final message = find.text(t('error_generic'));
    expect(message, findsOneWidget, reason: 'the list hides its own error');
    await tester.pump(const Duration(seconds: 10));
    await tick(tester);
    expect(message, findsNothing);

    stacks
      ..fail = false
      ..minePages.clear();
    position(tester).jumpTo(position(tester).maxScrollExtent);
    await tick(tester);
    await tester.tap(find.text(t('retry')));
    await tick(tester);
    expect(stacks.minePages, [1, 2, 3]);
    await disposeApp(tester);
  });

  testWidgets('an empty tab doesn\'t say the next one is empty before it '
      'answered', (tester) async {
    await show(tester, const MyStacksScreen());
    await tester.tap(find.text(t('stacks_tab_saved').toUpperCase()));
    await tick(tester);
    final empty = find.text(t(const StacksListSource.saved().emptyKey));
    expect(empty, findsOneWidget);

    stacks.hold = Completer();
    await tester.tap(find.text(t('stacks_tab_followed').toUpperCase()));
    await tick(tester);
    expect(find.byIcon(Icons.layers_rounded), findsNothing);
    expect(find.byType(StackCardSkeleton), findsWidgets);

    stacks.hold!.complete();
    await tick(tester);
    expect(find.byType(StackCard), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('a failed refresh keeps the new stacks on the Stacks page', (
    tester,
  ) async {
    await show(tester, const StacksHubScreen(), height: 2400);
    final newest = find.descendant(
      of: find.byType(SliverStackGrid),
      matching: find.byType(StackCard),
    );
    expect(newest, findsNWidgets(3));

    stacks.fail = true;
    await pull(tester);
    expect(newest, findsNWidgets(3));
    expect(find.text(t('retry')), findsOneWidget);
    await disposeApp(tester);
  });
}
