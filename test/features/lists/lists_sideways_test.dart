import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/lists/controllers/library_lists_controller.dart';
import 'package:mangabaka_app/features/lists/models/library_list.dart';
import 'package:mangabaka_app/features/lists/screens/library_lists_screen.dart';
import 'package:mangabaka_app/features/lists/widgets/add_series_to_list_form.dart';
import 'package:mangabaka_app/features/lists/widgets/global_series_for_list.dart';
import 'package:mangabaka_app/features/lists/widgets/library_list_form.dart';
import 'package:mangabaka_app/features/lists/widgets/series_pick_row.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';

import '../../support/fake_services.dart';
import '../../support/fixtures.dart';
import '../../support/sideways_phone.dart';
import '../../support/test_app.dart';
import 'lists_fakes.dart';

class _NoSeries extends Fake implements SeriesService {}

void main() {
  const list = LibraryList(id: 1, name: 'Favourites', isPrivate: false);
  late FakeListsService service;
  late FakeEntriesLibrary library;

  setUp(() async {
    await setUpEnvironment(const Environment());
    library = FakeEntriesLibrary(Fixtures.library(12));
    service = FakeListsService(
      lists: [list],
      members: {
        1: {'1000', '1001'},
      },
    );
    getIt.allowReassignment = true;
    getIt
      ..registerSingleton<LibraryService>(library)
      ..registerSingleton<SeriesService>(_NoSeries());
  });
  tearDown(() async {
    DesktopLayout.debugOverride = null;
    await tearDownEnvironment();
  });

  Future<void> pump(WidgetTester tester, Widget home) async {
    await tester.pumpWidget(MaterialApp(home: home));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> open(
    WidgetTester tester,
    void Function(BuildContext context) onOpen,
  ) async {
    await pump(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => onOpen(context),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  LibraryListsController controller() {
    final lists = LibraryListsController(service: service, library: library);
    addTearDown(lists.dispose);
    return lists;
  }

  for (final size in sidewaysPhones) {
    final name = '${size.width.round()}x${size.height.round()}';

    testWidgets('$name: both searches of the lists', (tester) async {
      turnSideways(tester, size);
      await pump(
        tester,
        LibraryListsScreen(
          service: service,
          library: library,
          auth: FakeAuth(signedIn: true),
        ),
      );
      expect(find.byType(TextField), findsNWidgets(2));
      await typeSideways(tester, find.byType(TextField).first, 'f');
      await typeSideways(tester, find.byType(TextField).last, 'x');
      await finish(tester);
    });

    testWidgets('$name: adding series still shows what it finds', (
      tester,
    ) async {
      turnSideways(tester, size);
      final lists = controller();
      final search = FakeSeriesSearch([Fixtures.series(40)]);
      await open(
        tester,
        (context) => showAddSeriesToList(context, lists, list, search: search),
      );
      expect(find.byKey(const ValueKey('list_form_close')), findsOneWidget);
      final title = Fixtures.libraryEntry(3).series.title;
      await typeSideways(tester, find.byType(TextField), title);
      final row = find.byType(SeriesPickRow).first;
      expectAboveKeyboard(tester, row);
      await tester.tap(row);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('add_series_submit')));
      await tester.pump(const Duration(milliseconds: 600));
      expect(service.calls.last, contains('1003'));
      await finish(tester);
    });

    testWidgets('$name: searching all series', (tester) async {
      turnSideways(tester, size);
      final lists = controller();
      await open(
        tester,
        (context) => showGlobalSeriesForList(
          context,
          lists: lists,
          list: list,
          search: FakeSeriesSearch([Fixtures.series(40)]),
        ),
      );
      await typeSideways(tester, find.byType(TextField), 'zz');
      await finish(tester);
    });

    testWidgets('$name: naming a list', (tester) async {
      turnSideways(tester, size);
      await open(
        tester,
        (context) =>
            showLibraryListForm(context, onSubmit: (_, _) async => null),
      );
      await typeSideways(tester, find.byType(TextField), 'Winter');
      await tester.ensureVisible(find.byKey(const ValueKey('list_form_save')));
      await finish(tester);
    });
  }
}
