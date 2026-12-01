import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/widgets/series_hero.dart';
import 'package:mangabaka_app/features/series/widgets/series_tab_swipe.dart';

class _Host extends StatefulWidget {
  final String initialTab;

  const _Host({this.initialTab = 'Info'});

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late String tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: SeriesTabSwipe(
            selectedTab: tab,
            onTabChanged: (t) => setState(() => tab = t),
            child: SizedBox(
              height: 300,
              width: double.infinity,
              child: Text(tab),
            ),
          ),
        ),
      ),
    );
  }
}

String _tab(WidgetTester tester) =>
    tester.state<_HostState>(find.byType(_Host)).tab;

Offset _start(WidgetTester tester) =>
    tester.getTopLeft(find.byType(SeriesTabSwipe)) + const Offset(400, 150);

void main() {
  group('SeriesTabSwipe', () {
    testWidgets('a left fling opens the next tab', (tester) async {
      await tester.pumpWidget(const _Host());
      await tester.flingFrom(_start(tester), const Offset(-200, 0), 1000);
      await tester.pumpAndSettle();
      expect(_tab(tester), 'Covers');
    });

    testWidgets('a right fling opens the previous tab', (tester) async {
      await tester.pumpWidget(const _Host(initialTab: 'Covers'));
      await tester.flingFrom(_start(tester), const Offset(200, 0), 1000);
      await tester.pumpAndSettle();
      expect(_tab(tester), 'Info');
    });

    testWidgets('a right fling on the first tab stays put', (tester) async {
      await tester.pumpWidget(const _Host());
      await tester.flingFrom(_start(tester), const Offset(200, 0), 1000);
      await tester.pumpAndSettle();
      expect(_tab(tester), 'Info');
      expect(tester.getTopLeft(find.text('Info')).dx, 0);
    });

    testWidgets('a short slow drag springs back', (tester) async {
      await tester.pumpWidget(const _Host());
      await tester.timedDragFrom(
        _start(tester),
        const Offset(-100, 0),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(_tab(tester), 'Info');
      expect(tester.getTopLeft(find.text('Info')).dx, 0);
    });

    testWidgets('a slow drag past a quarter of the width commits', (
      tester,
    ) async {
      await tester.pumpWidget(const _Host());
      await tester.timedDragFrom(
        _start(tester),
        const Offset(-300, 0),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(_tab(tester), 'Covers');
      expect(tester.getTopLeft(find.text('Covers')).dx, 0);
    });

    testWidgets('a mouse drag does not switch tabs', (tester) async {
      await tester.pumpWidget(const _Host());
      await tester.dragFrom(
        _start(tester),
        const Offset(-400, 0),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(_tab(tester), 'Info');
    });
  });

  testWidgets('tapping the series title hands it to onCopy', (tester) async {
    String? copied;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(ThemePresets.fallback.dark!, showTooltips: false),
        home: Scaffold(
          body: SeriesTitleBlock(
            series: Series.fromJson({'id': '1', 'title': 'Test Manga'}),
            title: 'Test Manga',
            isWide: false,
            onCopy: (t) => copied = t,
          ),
        ),
      ),
    );
    await tester.tap(find.text('TEST MANGA'));
    expect(copied, 'Test Manga');
  });
}
