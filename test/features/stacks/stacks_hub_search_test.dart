import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/network/paged_list.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_status_controller.dart';
import 'package:mangabaka_app/features/stacks/models/stack_enums.dart';
import 'package:mangabaka_app/features/stacks/models/stack_summary.dart';
import 'package:mangabaka_app/features/stacks/screens/stacks_hub_screen.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';
import 'package:mangabaka_app/features/stacks/widgets/stacks_paged_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_services.dart';
import 'fake_stack_service.dart';
import 'stack_fixtures.dart';

class _SearchingStacks extends FakeStacksService {
  int browses = 0;
  final List<String> queries = [];
  final List<StackSort> sorts = [];

  @override
  Future<PagedList<StackSummary>> browse({
    int page = 1,
    int limit = 24,
    bool featured = false,
  }) {
    browses++;
    return super.browse(page: page, limit: limit, featured: featured);
  }

  @override
  Future<PagedList<StackSummary>> search(
    String query, {
    int page = 1,
    int limit = 24,
    StackSort sort = StackSort.relevance,
    StackSpoilerFilter spoilers = StackSpoilerFilter.exclude,
  }) async {
    queries.add(query);
    sorts.add(sort);
    return PagedList([
      for (var i = 0; i < 4; i++)
        StackSummary.fromJson(stackSummaryJson(id: 300 + i)),
    ], hasNext: false);
  }
}

void main() {
  late _SearchingStacks stacks;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    await resetServiceLocator();
    LocalizationService.resetForTesting();
    await LocalizationService().init();
    getIt.registerSingleton<LoggingService>(LoggingService());
    stacks = _SearchingStacks();
    final auth = FakeAuth(signedIn: true);
    getIt
      ..registerSingleton<ProfileAuthService>(auth)
      ..registerSingleton<StackService>(stacks)
      ..registerSingleton<StackStatusController>(
        StackStatusController(service: stacks, auth: auth),
      );
  });

  tearDown(() {
    DesktopLayout.debugOverride = null;
    return resetServiceLocator();
  });

  String t(String key) => LocalizationService().translate(key);

  Finder heading(String text) => find.byWidgetPredicate(
    (w) => w is Text && (w.data ?? '').toLowerCase() == text.toLowerCase(),
  );

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    bool desktop = false,
  }) async {
    DesktopLayout.debugOverride = desktop;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: StacksHubScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump(AppConstants.debounceDelay);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  Finder field() => find.widgetWithText(TextField, t('stacks_search'));

  ScrollableState hubScroll(WidgetTester tester) => tester.state(
    find
        .descendant(
          of: find.byKey(
            const ValueKey('stacks_hub_scroll'),
            skipOffstage: false,
          ),
          matching: find.byType(Scrollable, skipOffstage: false),
          skipOffstage: false,
        )
        .first,
  );

  testWidgets('typing searches after the debounce; clearing returns to the '
      'same hub', (tester) async {
    await pump(tester);
    final hub = hubScroll(tester);
    final browses = stacks.browses;

    await tester.enterText(field(), 'isek');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(field(), 'isekai');
    await tester.pump(AppConstants.debounceDelay ~/ 2);
    expect(stacks.queries, isEmpty);
    await settle(tester);
    expect(stacks.queries, ['isekai']);
    expect(find.text('Stack 300'), findsOneWidget);
    expect(heading(t('stacks_mine')), findsNothing);

    final route = ModalRoute.of(tester.element(find.byType(StacksHubScreen)))!;
    tester.widget<TextField>(field()).focusNode!.unfocus();
    await tester.pump();
    expect(route.popDisposition, RoutePopDisposition.doNotPop);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    expect(route.popDisposition, isNot(RoutePopDisposition.doNotPop));
    expect(heading(t('stacks_mine')), findsOneWidget);
    expect(find.text('Stack 300'), findsNothing);
    expect(identical(hubScroll(tester), hub), isTrue);
    expect(stacks.browses, browses, reason: 'the hub is not reloaded');
  });

  testWidgets('submitting searches at once', (tester) async {
    await pump(tester);
    await tester.enterText(field(), 'isekai');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(stacks.queries, ['isekai']);
  });

  testWidgets('desktop searches from the hub', (tester) async {
    await pump(tester, size: const Size(1280, 800), desktop: true);
    await tester.enterText(field(), 'isekai');
    await settle(tester);
    expect(find.text('Stack 300'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'search state survives the window crossing the desktop width',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(home: DesktopLayoutScope(child: StacksHubScreen())),
      );
      await tester.pump();
      expect(find.byType(AppBar), findsNothing, reason: 'desktop layout');
      await tester.enterText(field(), 'isekai');
      await settle(tester);
      await tester.tap(find.byIcon(Icons.sort_rounded));
      await settle(tester);
      await tester.tap(find.text(t('stacks_sort_most_voted')).last);
      await settle(tester);
      expect(stacks.sorts.last, StackSort.mostVoted);
      final results = tester.state(find.byType(StacksPagedView));
      final fetched = stacks.queries.length;

      await tester.enterText(field(), 'romance');
      tester.view.physicalSize = const Size(900, 800);
      await tester.pump();
      expect(find.byType(AppBar), findsOneWidget, reason: 'phone layout');
      expect(find.widgetWithText(TextField, 'romance'), findsOneWidget);
      expect(
        identical(tester.state(find.byType(StacksPagedView)), results),
        isTrue,
      );
      expect(stacks.queries, hasLength(fetched), reason: 'no refetch');

      await settle(tester);
      expect(stacks.queries.last, 'romance');
      expect(stacks.sorts.last, StackSort.mostVoted);
      expect(find.widgetWithText(TextField, 'romance'), findsOneWidget);
    },
    skip: !DesktopLayout.isDesktopPlatform,
  );

  testWidgets('landscape phone with the keyboard open lays out', (
    tester,
  ) async {
    await pump(tester, size: const Size(844, 390));
    tester.view.viewInsets = const FakeViewPadding(bottom: 200);
    addTearDown(tester.view.resetViewInsets);
    await tester.enterText(field(), 'isekai');
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(field().hitTestable(), findsOneWidget);
    expect(find.text('Stack 300'), findsWidgets);
  });
}
