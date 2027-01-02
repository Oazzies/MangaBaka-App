import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';
import 'package:mangabaka_app/features/series/widgets/entry_list_item.dart';

import '../../support/fixtures.dart';
import '../../support/test_app.dart';

const _up = Icons.keyboard_double_arrow_up_rounded;
const _down = Icons.keyboard_double_arrow_down_rounded;

void main() {
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(() async {
    DesktopLayout.debugOverride = null;
    await tearDownEnvironment();
  });

  LibraryEntry entry(int priority, {String state = 'plan_to_read'}) =>
      LibraryEntry(
        id: 'e1',
        state: state,
        priority: priority,
        series: Fixtures.series(1),
      );

  Future<void> pumpRow(
    WidgetTester tester,
    LibraryEntry entry,
    AppListStyle style, {
    bool isLibrary = true,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: style.isGrid ? 160 : null,
              height: style.isGrid ? 300 : null,
              child: EntryListItem(
                series: entry.series,
                deps: SeriesListDeps(
                  auth: getIt<ProfileAuthService>(),
                  library: getIt<LibraryService>(),
                  prefetch: (_) {},
                ),
                isLibrary: isLibrary,
                listStyle: style,
                previewEntry: entry,
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  for (final isDesktop in const [false, true]) {
    for (final style in AppListStyle.values) {
      testWidgets('high and low show in the library, medium does not: '
          '${style.name}, desktop $isDesktop', (tester) async {
        DesktopLayout.debugOverride = isDesktop;
        tester.view.physicalSize = Size(isDesktop ? 1200 : 430, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await pumpRow(tester, entry(30), style);
        expect(find.byIcon(_up), findsOneWidget);
        expect(find.byIcon(_down), findsNothing);

        await pumpRow(tester, entry(10), style);
        expect(find.byIcon(_down), findsOneWidget);
        expect(find.byIcon(_up), findsNothing);

        for (final none in [entry(20), entry(30, state: 'reading')]) {
          await pumpRow(tester, none, style);
          expect(find.byIcon(_up), findsNothing);
          expect(find.byIcon(_down), findsNothing);
        }

        await pumpRow(tester, entry(30), style, isLibrary: false);
        expect(find.byIcon(_up), findsNothing);
        await disposeApp(tester);
      });
    }
  }

  testWidgets('a screen reader hears what the arrow means', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpRow(tester, entry(30), AppListStyle.compact);
    expect(find.bySemanticsLabel(RegExp('High priority')), findsOneWidget);
    handle.dispose();
    await disposeApp(tester);
  });
}
