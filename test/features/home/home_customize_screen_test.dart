import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/home/models/home_layout.dart';
import 'package:mangabaka_app/desktop/screens/home/desktop_home_screen.dart';
import 'package:mangabaka_app/features/home/screens/home_customize_screen.dart';
import 'package:mangabaka_app/features/home/screens/home_screen.dart';
import 'package:mangabaka_app/features/home/widgets/home_empty_state.dart';

import '../../support/test_app.dart';

void main() {
  tearDown(tearDownEnvironment);

  String t(String key) => LocalizationService().translate(key);
  String label(HomeSection s) => t(s.labelKey);

  Future<void> pump(WidgetTester tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 1000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: HomeCustomizeScreen()));
  }

  testWidgets('hides, shows and resets sections', (tester) async {
    await tester.runAsync(() => setUpEnvironment(const Environment()));
    await pump(tester);
    expect(find.byType(Switch), findsNWidgets(HomeSection.values.length));
    TextButton reset() =>
        tester.widget(find.widgetWithText(TextButton, t('reset')));
    expect(reset().onPressed, isNull);

    await tester.tap(find.text(label(HomeSection.publishers)));
    await tester.pumpAndSettle();
    expect(HomeLayout.stored().shows(HomeSection.publishers), isFalse);
    expect(
      find.text(label(HomeSection.publishers)),
      findsOneWidget,
      reason: 'a hidden section keeps its row',
    );

    await tester.tap(find.text(t('reset')));
    await tester.pumpAndSettle();
    expect(HomeLayout.stored().isInitial, isTrue);
    expect(reset().onPressed, isNull);
  });

  Future<void> storeOnly(bool Function(HomeSection) shown) async {
    var layout = HomeLayout.initial;
    for (final s in HomeSection.values) {
      if (!shown(s)) layout = layout.toggled(s);
    }
    await layout.store();
  }

  testWidgets('signed out, hiding all that is listed says so on Home', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await setUpEnvironment(const Environment(signedIn: false));
      await storeOnly((s) => s.needsAccount);
    });
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await settle(tester);
    expect(find.byType(HomeEmptyState), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('on desktop, Upcoming alone is not an empty Home', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await setUpEnvironment(const Environment());
      await storeOnly((s) => s == HomeSection.upcoming);
    });
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1600, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(desktopApp());
    await settle(tester);
    expect(find.byType(DesktopHomeScreen), findsOneWidget);
    expect(find.byType(HomeEmptyState), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('a section can be dragged to another place', (tester) async {
    await tester.runAsync(() => setUpEnvironment(const Environment()));
    await pump(tester);
    final handles = find.byIcon(Icons.drag_indicator_rounded);
    final step =
        tester.getCenter(handles.at(1)).dy - tester.getCenter(handles.first).dy;
    final drag = await tester.startGesture(tester.getCenter(handles.first));
    await tester.pump(const Duration(milliseconds: 100));
    for (var moved = 0; moved < 9; moved++) {
      await drag.moveBy(Offset(0, step / 4));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 300));
    await drag.up();
    await tester.pumpAndSettle();

    expect(HomeLayout.stored().order.take(3), [
      HomeSection.upcoming,
      HomeSection.yourWeek,
      HomeSection.trending,
    ]);
  });

  testWidgets('signed out, the sections of an account are not offered', (
    tester,
  ) async {
    await tester.runAsync(
      () => setUpEnvironment(const Environment(signedIn: false)),
    );
    await pump(tester);
    for (final s in HomeSection.values) {
      expect(
        find.text(label(s)),
        s.needsAccount ? findsNothing : findsOneWidget,
      );
    }
  });
}
