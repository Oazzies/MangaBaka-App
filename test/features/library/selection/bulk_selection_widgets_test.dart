import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/library/controllers/library_selection_controller.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_change.dart';
import 'package:mangabaka_app/features/library/models/library_bulk_filter.dart';
import 'package:mangabaka_app/features/library/services/library_bulk_service.dart';
import 'package:mangabaka_app/features/library/widgets/selection/bulk_lists_sheet.dart';
import 'package:mangabaka_app/features/library/widgets/selection/bulk_status_sheet.dart';
import 'package:mangabaka_app/features/library/widgets/selection/library_bulk_actions.dart';
import 'package:mangabaka_app/features/library/widgets/selection/library_selection_overlay.dart';
import 'package:mangabaka_app/features/lists/controllers/library_lists_controller.dart';
import 'package:mangabaka_app/features/lists/models/library_list.dart';
import 'package:mangabaka_app/features/lists/widgets/lists_selection_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/fixtures.dart';
import '../../lists/lists_fakes.dart';
import '../library_bulk_fakes.dart';

void main() {
  late FakeBulkApi api;
  late FakeEntriesLibrary library;
  late FakeListsService listsService;
  late LibraryListsController lists;
  late LibrarySelectionController selection;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    await SettingsManager().setContentPreferences(['safe', 'suggestive']);
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    LocalizationService.resetForTesting();
    await LocalizationService().init();
    DesktopLayout.debugOverride = false;
    api = FakeBulkApi()..matched = 6;
    library = FakeEntriesLibrary(Fixtures.library(6));
    listsService = FakeListsService(
      lists: [
        const LibraryList(id: 1, name: 'Favourites', isPrivate: false),
        const LibraryList(id: 2, name: 'Train', isPrivate: true),
      ],
      members: {
        1: {'1000', '1001'},
        2: {'1000'},
      },
    );
    lists = LibraryListsController(service: listsService, library: library);
    selection = LibrarySelectionController(
      bulk: LibraryBulkService(api: api, library: library),
      listCountsOf: (_) => const {},
      scopeOf: () => (
        filter: const LibraryBulkFilter(state: ['reading']),
        ids: [for (final e in Fixtures.library(6)) e.series.id],
      ),
    );
  });

  tearDown(() async {
    DesktopLayout.debugOverride = null;
    selection.dispose();
    lists.dispose();
    await resetServiceLocator();
  });

  String t(String key) => LocalizationService().translate(key);

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
    await tester.pump();
  }

  Widget overlay({VoidCallback? onSelectAll, bool extra = false}) =>
      LibrarySelectionOverlay(
        selection: selection,
        onSelectAll: onSelectAll,
        actions: (context) => [
          if (extra)
            SelectionAction(
              icon: Icons.playlist_remove_rounded,
              label: t('lists_remove_from_list'),
              onPressed: () {},
            ),
          ...LibraryBulkActions(
            selection: selection,
            lists: lists,
          ).actions(context),
        ],
        child: const SizedBox.expand(),
      );

  testWidgets('status sheet fills progress only for Completed', (tester) async {
    BulkSetState? picked;
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => picked = await showBulkStatusSheet(context),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final fill = find.byKey(const ValueKey('bulk_fill_chapters'));
    expect(tester.widget<SwitchListTile>(fill).onChanged, isNull);

    await tester.tap(find.byKey(const ValueKey('bulk_state_completed')));
    await tester.pump();
    await tester.tap(fill);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('bulk_status_apply')));
    await tester.pumpAndSettle();
    expect(picked!.toJson(), {
      'action': 'set_state',
      'state': 'completed',
      'set_progress': {'chapter': true, 'volume': false},
    });
  });

  testWidgets('lists sheet starts from membership and returns the changes', (
    tester,
  ) async {
    BulkUpdateLists? picked;
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => picked = await showBulkListsSheet(
            context,
            lists: lists,
            seriesIds: {'1000', '1001'},
          ),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    Checkbox box(int id) => tester.widget<Checkbox>(
      find.descendant(
        of: find.byKey(ValueKey('bulk_list_$id')),
        matching: find.byType(Checkbox),
      ),
    );
    expect(box(1).value, isTrue);
    expect(box(2).value, isNull);

    await tester.tap(find.byKey(const ValueKey('bulk_list_1')));
    await tester.tap(find.byKey(const ValueKey('bulk_list_2')));
    await tester.pump();
    expect(box(1).value, isFalse);
    expect(box(2).value, isTrue);
    await tester.tap(find.byKey(const ValueKey('bulk_lists_apply')));
    await tester.pumpAndSettle();
    expect(picked!.add, [2]);
    expect(picked!.remove, [1]);
  });

  testWidgets('select all offers the server count and selects it', (
    tester,
  ) async {
    await pump(tester, overlay());
    selection.toggle('1000');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final pill = find.text(
      t('bulk_select_all_count').replaceAll('{count}', '6').toUpperCase(),
    );
    expect(pill, findsOneWidget);
    await tester.tap(pill);
    await tester.pump(const Duration(milliseconds: 400));
    expect(selection.isAllMatching, isTrue);
    expect(
      find.text(t('lists_selected_count').replaceAll('{count}', '6')),
      findsOneWidget,
    );
  });

  testWidgets('removal confirms with the count and only then sends ids', (
    tester,
  ) async {
    await pump(tester, overlay());
    selection.selectAll(['1000', '1001']);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip(t('delete_from_library')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        t('bulk_delete_title').replaceAll('{count}', '2').toUpperCase(),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text(t('cancel')));
    await tester.pumpAndSettle();
    expect(api.idCalls, isEmpty);

    await tester.tap(find.byTooltip(t('delete_from_library')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('list_confirm_action')));
    await tester.pumpAndSettle();
    expect(api.idCalls.single, [1000, 1001]);
    expect(api.changes.single, isA<BulkDelete>());
    expect(selection.isSelecting, isFalse);
  });

  testWidgets('a phone bar with five actions folds the rest into a menu', (
    tester,
  ) async {
    await pump(tester, overlay(onSelectAll: () {}, extra: true));
    selection.toggle('1000');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('selection_bar_more')), findsOneWidget);
    expect(find.byTooltip(t('delete_from_library')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('selection_bar_more')));
    await tester.pumpAndSettle();
    expect(find.text(t('delete_from_library')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with nothing selected the actions are off', (tester) async {
    await pump(tester, overlay());
    selection.begin();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final button = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.delete_outline_rounded),
        matching: find.byType(IconButton),
      ),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('close is off while a change is in flight', (tester) async {
    await pump(
      tester,
      LibrarySelectionOverlay(
        selection: selection,
        busy: true,
        actions: (_) => const [],
        child: const SizedBox.expand(),
      ),
    );
    selection.toggle('1000');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final close = tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip(t('close')),
        matching: find.byType(IconButton),
      ),
    );
    expect(close.onPressed, isNull);
  });
}
