import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/desktop/screens/library/desktop_library_status_list.dart';
import 'package:mangabaka_app/features/navigation/models/nav_destinations.dart';

import '../support/layout_sweep.dart';
import '../support/test_app.dart';
import '../support/viewports.dart';

void main() {
  setUpAll(loadAppFonts);
  setUp(() async {
    await setUpEnvironment(const Environment());
    await SettingsManager().setLibraryTabOrder(['completed', 'reading']);
  });
  tearDown(tearDownEnvironment);

  testWidgets('the status list follows the order and opens on its first', (
    tester,
  ) async {
    applyViewport(tester, WindowSizes.desktop().first);
    addTearDown(() => resetViewport(tester));
    await tester.pumpWidget(desktopApp(destination: NavTabs.library));
    await settle(tester);

    final list = find.byType(DesktopLibraryStatusList);
    double top(String label) => tester
        .getTopLeft(find.descendant(of: list, matching: find.text(label)))
        .dy;
    expect(tester.widget<DesktopLibraryStatusList>(list).selected, 'completed');
    expect(top('Completed'), lessThan(top('Reading')));

    await SettingsManager().setLibraryTabOrder([
      'paused',
      'reading',
      'completed',
    ]);
    await settle(tester);
    expect(top('Paused'), lessThan(top('Reading')));
    expect(top('Reading'), lessThan(top('Completed')));
    expect(
      tester.widget<DesktopLibraryStatusList>(list).selected,
      'completed',
      reason: 'the open status stays open',
    );
    await disposeApp(tester);
  });
}
