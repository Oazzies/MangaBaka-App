import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/library/screens/library_screen.dart';
import 'package:mangabaka_app/features/library/widgets/library_tab_bar.dart';
import 'package:mangabaka_app/features/library/widgets/library_tab_order_sheet.dart';
import 'package:mangabaka_app/features/profile/widgets/settings/library_settings_items.dart';

import '../../support/test_app.dart';

void main() {
  setUpAll(loadAppFonts);
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(() async {
    DesktopLayout.debugOverride = null;
    await tearDownEnvironment();
  });

  String t(String key) => LocalizationService().translate(key);
  final handles = find.byIcon(Icons.drag_indicator_rounded);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 350));
    }
  }

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    Size size = const Size(420, 900),
  }) async {
    DesktopLayout.debugOverride = false;
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: home,
      ),
    );
    await settle(tester);
  }

  Widget page(WidgetBuilder builder) => Scaffold(
    body: ListenableBuilder(
      listenable: SettingsManager(),
      builder: (context, _) => builder(context),
    ),
  );

  Widget opener() => page(
    (context) => TextButton(
      onPressed: () => showLibraryTabOrderSheet(context),
      child: const Text('open'),
    ),
  );

  Future<void> dragRow(WidgetTester tester, int from, int rows) async {
    final height =
        tester.getCenter(handles.at(1)).dy - tester.getCenter(handles.at(0)).dy;
    final gesture = await tester.startGesture(
      tester.getCenter(handles.at(from)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    for (var i = 0; i < 8; i++) {
      await gesture.moveBy(Offset(0, rows * height * 1.1 / 8));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await settle(tester);
  }

  testWidgets('a dragged status stays where it was dropped, reset undoes it', (
    tester,
  ) async {
    await pump(tester, opener());
    await tester.tap(find.text('open'));
    await settle(tester);
    final reset = find.widgetWithText(TextButton, t('reset'));
    expect(tester.widget<TextButton>(reset).onPressed, isNull);

    await dragRow(tester, 0, 2);
    expect(SettingsManager().libraryTabOrder.take(3), [
      'paused',
      'completed',
      'reading',
    ]);

    await tester.tap(reset);
    await settle(tester);
    expect(SettingsManager().libraryTabOrder, isEmpty);
    expect(tester.widget<TextButton>(reset).onPressed, isNull);

    await tester.tap(find.text(t('done').toUpperCase()));
    await settle(tester);
    expect(handles, findsNothing);
  });

  testWidgets('it fits a phone on its side', (tester) async {
    await pump(tester, opener(), size: const Size(760, 360));
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    await dragRow(tester, 0, 1);
    expect(SettingsManager().libraryTabOrder.first, 'paused');
  });

  testWidgets('the Library opens on the first tab and follows a new order', (
    tester,
  ) async {
    await tester.runAsync(
      () => SettingsManager().setLibraryTabOrder(['completed', 'reading']),
    );
    await pump(tester, const LibraryScreen());
    LibraryTabBar bar() => tester.widget(find.byType(LibraryTabBar));
    String open() => bar().tabs[bar().controller.index].key;
    expect(bar().tabs.first.key, 'completed');
    expect(open(), 'completed');

    await SettingsManager().setLibraryTabOrder([
      'paused',
      'completed',
      'reading',
    ]);
    await settle(tester);
    expect(bar().tabs.first.key, 'paused');
    expect(open(), 'completed', reason: 'the open tab stays open');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  group('Content settings', () {
    Widget rows({bool hasSearchPosition = true}) => page(
      (context) => SingleChildScrollView(
        child: Column(
          children: LibrarySettingsItems.build(
            context,
            hasSearchPosition: hasSearchPosition,
          ),
        ),
      ),
    );

    testWidgets('pick where the search bar sits', (tester) async {
      await pump(tester, rows());
      expect(find.text(t('library_search_top')), findsOneWidget);
      await tester.tap(find.text(t('library_search_position').toUpperCase()));
      await settle(tester);
      await tester.tap(find.text(t('library_search_bottom')));
      await settle(tester);
      expect(
        SettingsManager().librarySearchPosition,
        LibrarySearchPosition.bottom,
      );
      expect(find.text(t('library_search_bottom')), findsOneWidget);
    });

    testWidgets('open the tab order', (tester) async {
      await pump(tester, rows());
      await tester.tap(find.text(t('library_tab_order').toUpperCase()));
      await settle(tester);
      expect(handles, findsNWidgets(7));
    });

    testWidgets('desktop has no search bar position', (tester) async {
      await pump(tester, rows(hasSearchPosition: false));
      expect(
        find.text(t('library_search_position').toUpperCase()),
        findsNothing,
      );
      expect(find.text(t('library_tab_order').toUpperCase()), findsOneWidget);
    });
  });
}
