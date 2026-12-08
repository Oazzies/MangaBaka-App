import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/widgets/focus_ring.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_cover_card.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_series_row.dart';
import 'package:mangabaka_app/features/navigation/models/nav_destinations.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';

import '../support/layout_sweep.dart';
import '../support/test_app.dart';
import '../support/viewports.dart';

Series _series(String title) => Series.fromJson({
  'id': '1',
  'title': title,
  'state': 'active',
  'type': 'manga',
  'status': 'releasing',
  'year': 2020,
});

bool _ringShown(WidgetTester tester, Finder of) => tester
    .widgetList<CustomPaint>(
      find.descendant(
        of: find.descendant(of: of, matching: find.byType(FocusRing)),
        matching: find.byType(CustomPaint),
      ),
    )
    .any((paint) => paint.foregroundPainter != null);

String? _focusedLabel() {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return null;
  String? label;
  void visit(Element element) {
    final widget = element.widget;
    if (widget is Text) label ??= widget.data;
    if (label == null) element.visitChildren(visit);
  }

  (context as Element).visitChildren(visit);
  return label;
}

Future<void> _tab(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pump();
}

void main() {
  setUpAll(loadAppFonts);
  setUp(() => setUpEnvironment(const Environment()));
  tearDown(tearDownEnvironment);

  testWidgets('a cover card lights up on focus and opens with Enter', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DesktopCoverCard(
            series: _series('Frieren'),
            prefetch: (_) {},
            width: 120,
            onTap: () => opened++,
          ),
        ),
      ),
    );
    final cover = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainer).first,
    );
    final idle = (cover.decoration! as BoxDecoration).border;

    await _tab(tester);
    await tester.pumpAndSettle();
    final lit = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainer).first,
    );
    expect((lit.decoration! as BoxDecoration).border, isNot(idle));

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(opened, 1);
  });

  testWidgets('a series row draws the ring of the tap target around it', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InkWell(
            onTap: () {},
            child: DesktopSeriesRow(
              series: _series('Frieren'),
              style: AppListStyle.comfortable,
              displayTitle: 'Frieren',
            ),
          ),
        ),
      ),
    );
    final row = find.byType(DesktopSeriesRow);
    expect(_ringShown(tester, row), isFalse);

    await _tab(tester);
    expect(_ringShown(tester, row), isTrue);
  });

  testWidgets('Tab walks the library status panel before the list, and '
      'Enter opens a focused row', (tester) async {
    applyViewport(tester, WindowSize.logical(1100, 760));
    addTearDown(() => resetViewport(tester));
    await tester.pumpWidget(desktopApp(destination: NavTabs.library));
    await settle(tester);
    final l10n = LocalizationService();

    final seen = <String?>[];
    for (var i = 0; i < 4; i++) {
      await _tab(tester);
      seen.add(_focusedLabel());
    }
    expect(seen, [
      l10n.translate('all'),
      l10n.translate('reading'),
      l10n.translate('paused'),
      l10n.translate('completed'),
    ]);

    for (var i = 0; i < 80; i++) {
      final focused = FocusManager.instance.primaryFocus?.context;
      if (focused != null &&
          find
              .descendant(
                of: find.byWidget(focused.widget),
                matching: find.byType(DesktopSeriesRow),
              )
              .evaluate()
              .isNotEmpty) {
        break;
      }
      await _tab(tester);
    }
    expect(tester.takeException(), isNull);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    expect(find.byType(SeriesDetailScreen), findsOneWidget);
    await disposeApp(tester);
  });
}
