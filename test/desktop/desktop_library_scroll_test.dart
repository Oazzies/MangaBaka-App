import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/library/widgets/library_grid_list.dart';
import 'package:mangabaka_app/features/navigation/models/nav_destinations.dart';

import '../support/layout_sweep.dart';
import '../support/test_app.dart';
import '../support/viewports.dart';

void main() {
  setUpAll(loadAppFonts);
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  String t(String key) => LocalizationService().translate(key);

  ScrollPosition gridPosition(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(LibraryGridList),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;

  Future<void> pickStatus(WidgetTester tester, String key) async {
    await tester.tap(find.text(t(key)).first);
    await settle(tester);
  }

  testWidgets('each status keeps its own scroll offset', (tester) async {
    applyViewport(tester, WindowSizes.desktop().first);
    addTearDown(() => resetViewport(tester));
    await tester.pumpWidget(desktopApp(destination: NavTabs.library));
    await settle(tester);

    await pickStatus(tester, 'all');
    gridPosition(tester).jumpTo(400);
    await tester.pump();

    await pickStatus(tester, 'reading');
    expect(gridPosition(tester).pixels, 0);

    await pickStatus(tester, 'all');
    expect(gridPosition(tester).pixels, 400);
    await disposeApp(tester);
  });
}
