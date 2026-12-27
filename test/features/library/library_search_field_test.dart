import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/library/screens/library_screen.dart';
import 'package:mangabaka_app/features/library/widgets/library_search_bar.dart';
import 'package:mangabaka_app/features/library/widgets/library_tab_bar.dart';
import 'package:mangabaka_app/features/lists/screens/library_lists_screen.dart';
import 'package:mangabaka_app/features/transfer/screens/transfer_screen.dart';

import '../../support/test_app.dart';

void main() {
  tearDown(() async {
    DesktopLayout.debugOverride = null;
    await tearDownEnvironment();
  });

  final search = find.byType(LibrarySearchBar);
  final lists = find.byKey(const ValueKey('library_open_lists'));
  final transfer = find.byKey(const ValueKey('library_open_transfer'));

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));
  }

  Future<void> pumpLibrary(WidgetTester tester, {bool signedIn = true}) async {
    await setUpEnvironment(Environment(signedIn: signedIn));
    DesktopLayout.debugOverride = false;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(420, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: const LibraryScreen(),
      ),
    );
    await settle(tester);
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  String typed(WidgetTester tester) => tester
      .widget<EditableText>(
        find.descendant(of: search, matching: find.byType(EditableText)),
      )
      .controller
      .text;

  testWidgets('the search bar sits above the tabs, the lists button left', (
    tester,
  ) async {
    await pumpLibrary(tester);
    expect(
      tester.getBottomLeft(search).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.byType(LibraryTabBar)).dy),
    );
    expect(tester.getCenter(lists).dx, lessThan(60));
    expect(tester.getCenter(transfer).dx, greaterThan(210));
    await finish(tester);
  });

  testWidgets('a rotation keeps what is typed', (tester) async {
    await pumpLibrary(tester);
    await tester.enterText(
      find.descendant(of: search, matching: find.byType(EditableText)),
      'series',
    );
    await settle(tester);
    tester.view.physicalSize = const Size(900, 420);
    await settle(tester);
    expect(typed(tester), 'series');
    expect(search, findsOneWidget);
    await finish(tester);
  });

  testWidgets('lists and import open as drawers', (tester) async {
    await pumpLibrary(tester);
    await tester.tap(lists);
    await settle(tester);
    expect(find.byType(LibraryListsScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(LibraryListsScreen), findsNothing);

    await tester.tap(transfer);
    await settle(tester);
    expect(find.byType(TransferScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(TransferScreen), findsNothing);
    await finish(tester);
  });

  testWidgets('signed out there is no lists button', (tester) async {
    await pumpLibrary(tester, signedIn: false);
    expect(lists, findsNothing);
    expect(search, findsOneWidget);
    await finish(tester);
  });
}
