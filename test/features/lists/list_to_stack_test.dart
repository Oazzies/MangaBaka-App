import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/lists/models/library_list.dart';
import 'package:mangabaka_app/features/lists/screens/library_lists_screen.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_status_controller.dart';
import 'package:mangabaka_app/features/stacks/models/stack_enums.dart';
import 'package:mangabaka_app/features/stacks/screens/stack_editor_screen.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';
import 'package:mangabaka_app/features/stacks/widgets/stack_editor_body.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_services.dart';
import '../../support/fixtures.dart';
import '../stacks/fake_stack_service.dart';
import 'lists_fakes.dart';

class _NoSeries extends Fake implements SeriesService {}

class _NoSeriesSearch extends Fake implements SeriesSearchService {}

class _OldSession extends FakeAuth {
  _OldSession() : super(signedIn: true);

  @override
  bool hasScopes(Iterable<String> required) => false;
}

void main() {
  late FakeStacksService stacks;
  late FakeListsService lists;
  late FakeEntriesLibrary library;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    await SettingsManager().setContentPreferences([
      'safe',
      'suggestive',
      'erotica',
      'pornographic',
    ]);
    await resetServiceLocator();
    LocalizationService.resetForTesting();
    await LocalizationService().init();
    stacks = FakeStacksService();
    library = FakeEntriesLibrary(Fixtures.library(12));
    lists = FakeListsService(
      lists: [
        const LibraryList(id: 1, name: 'Favourites', isPrivate: true),
        const LibraryList(id: 2, name: 'Empty', isPrivate: false),
      ],
      members: {
        1: {for (var i = 0; i < 8; i++) Fixtures.libraryEntry(i).series.id},
        2: {},
      },
    );
  });

  tearDown(() async {
    DesktopLayout.debugOverride = null;
    await resetServiceLocator();
  });

  String t(String key) => LocalizationService().translate(key);

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));
  }

  Future<void> pumpLists(WidgetTester tester, {FakeAuth? auth}) async {
    final session = auth ?? FakeAuth(signedIn: true);
    getIt
      ..registerSingleton<LoggingService>(LoggingService())
      ..registerSingleton<ProfileAuthService>(session)
      ..registerSingleton<LibraryService>(library)
      ..registerSingleton<SeriesService>(_NoSeries())
      ..registerSingleton<SeriesSearchService>(_NoSeriesSearch())
      ..registerSingleton<StackService>(stacks)
      ..registerSingleton<StackStatusController>(
        StackStatusController(service: stacks, auth: session),
      );
    DesktopLayout.debugOverride = false;
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: LibraryListsScreen(
          service: lists,
          library: library,
          auth: session,
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> openMenu(WidgetTester tester, String list) async {
    await tester.tap(find.text(list));
    await settle(tester);
    await tester.tap(find.byTooltip(t('more_options')).last);
    await settle(tester);
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('a list opens the stack editor filled in, and saves nothing', (
    tester,
  ) async {
    await pumpLists(tester);
    await openMenu(tester, 'Favourites');
    await tester.tap(find.text(t('lists_to_stack')));
    await settle(tester);

    expect(find.byType(StackEditorScreen), findsOneWidget);
    final editor = tester
        .widget<StackEditorBody>(find.byType(StackEditorBody))
        .controller;
    expect(editor.title.text, 'Favourites');
    expect(editor.visibility, StackVisibility.public);
    expect(editor.entries, hasLength(8));
    final titles = [for (final e in editor.entries) e.title.toLowerCase()];
    expect(titles, [...titles]..sort());
    expect(stacks.calls, isEmpty);
    expect(lists.calls, ['refresh']);
    await finish(tester);
  });

  testWidgets('an empty list has nothing to turn into a stack', (tester) async {
    await pumpLists(tester);
    await openMenu(tester, 'Empty');
    expect(find.text(t('lists_edit')), findsOneWidget);
    expect(find.text(t('lists_to_stack')), findsNothing);
    await finish(tester);
  });

  testWidgets('a session from before stacks is asked to sign in again', (
    tester,
  ) async {
    await pumpLists(tester, auth: _OldSession());
    await openMenu(tester, 'Favourites');
    await tester.tap(find.text(t('lists_to_stack')));
    await settle(tester);
    expect(find.text(t('stacks_reconnect_title')), findsOneWidget);
    expect(find.byType(StackEditorScreen), findsNothing);
    await finish(tester);
  });
}
