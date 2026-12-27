import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/widgets/mb_drawer.dart';
import 'package:mangabaka_app/core/widgets/mb_drawer_app_bar.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';

void main() {
  const size = Size(400, 800);

  setUp(() => DesktopLayout.debugOverride = false);
  tearDown(() => DesktopLayout.debugOverride = null);

  Future<void> pump(
    WidgetTester tester,
    void Function(BuildContext context) open,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => open(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Widget page({bool canPop = true}) => PopScope(
    canPop: canPop,
    child: Builder(
      builder: (context) => Scaffold(
        appBar: mbDrawerAppBar(context, title: 'Page'),
        body: const Center(child: Text('content')),
      ),
    ),
  );

  void openPage(BuildContext context, {bool canPop = true}) =>
      showMbDrawer<void>(
        context: context,
        builder: (_) => page(canPop: canPop),
      );

  testWidgets('fills the screen and closes with its button', (tester) async {
    await pump(tester, openPage);
    expect(tester.getSize(find.byType(Scaffold).last), size);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.text('content'), findsNothing);
  });

  testWidgets('a long pull closes it, a short one does not', (tester) async {
    await pump(tester, openPage);
    await tester.timedDrag(
      find.text('content'),
      const Offset(0, 120),
      const Duration(milliseconds: 600),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byType(Scaffold).last), Offset.zero);

    await tester.timedDrag(
      find.text('content'),
      const Offset(0, 380),
      const Duration(milliseconds: 900),
    );
    await tester.pumpAndSettle();
    expect(find.text('content'), findsNothing);
  });

  testWidgets('comes back up when the content refuses to close', (
    tester,
  ) async {
    await pump(tester, (context) => openPage(context, canPop: false));
    await tester.timedDrag(
      find.text('content'),
      const Offset(0, 380),
      const Duration(milliseconds: 900),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byType(Scaffold).last), Offset.zero);
  });

  testWidgets('is a dialog on desktop', (tester) async {
    DesktopLayout.debugOverride = true;
    await pump(tester, openPage);
    expect(
      tester.getSize(find.byType(Scaffold).last).height,
      lessThan(size.height),
    );
  });

  testWidgets('on its own a page keeps the plain bar', (tester) async {
    await pump(
      tester,
      (context) => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => page())),
    );
    expect(find.byIcon(Icons.close_rounded), findsNothing);
  });

  group('half', () {
    late MbHalfDrawer drawer;

    void openHalf(BuildContext context) => showMbHalfDrawer<void>(
      context: context,
      builder: (_, d) {
        drawer = d;
        return Column(
          key: const ValueKey('content'),
          children: [
            const SizedBox(height: 60, child: Center(child: Text('head'))),
            Expanded(
              child: ListView(
                controller: d.scroll,
                children: [
                  for (var i = 0; i < 40; i++)
                    SizedBox(height: 50, child: Text('row $i')),
                ],
              ),
            ),
          ],
        );
      },
    );

    double height(WidgetTester tester) =>
        tester.getSize(find.byKey(const ValueKey('content'))).height;

    testWidgets('opens halfway and grows on request', (tester) async {
      await pump(tester, openHalf);
      expect(height(tester), closeTo(size.height * 0.56, 1));

      drawer.expand();
      await tester.pumpAndSettle();
      expect(height(tester), size.height);
    });

    testWidgets('grows when its list is scrolled', (tester) async {
      await pump(tester, openHalf);
      await tester.drag(find.text('row 3'), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(height(tester), size.height);
    });

    testWidgets('closes when pulled down or tapped beside', (tester) async {
      await pump(tester, openHalf);
      await tester.fling(find.text('row 0'), const Offset(0, 300), 1500);
      await tester.pumpAndSettle();
      expect(find.text('row 0'), findsNothing);

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(200, 40));
      await tester.pumpAndSettle();
      expect(find.text('row 0'), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('does not squeeze its content while pulled down', (
      tester,
    ) async {
      await pump(tester, openHalf);
      final pull = await tester.startGesture(
        tester.getCenter(find.text('head')),
      );
      for (var i = 0; i < 10; i++) {
        await pull.moveBy(const Offset(0, 25));
        await tester.pump();
      }
      expect(tester.getTopLeft(find.text('head')).dy, greaterThan(500));
      expect(height(tester), closeTo(size.height * 0.56, 1));
      await pull.up();
      await tester.pumpAndSettle();
    });

    testWidgets('leaves its content room above the keyboard', (tester) async {
      await pump(tester, openHalf);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      drawer.expand();
      await tester.pumpAndSettle();
      expect(height(tester), size.height - 300);

      await tester.timedDrag(
        find.text('head'),
        const Offset(0, 330),
        const Duration(milliseconds: 900),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('head')).dy, greaterThan(300));
      expect(height(tester), closeTo(size.height * 0.56, 1));
    });

    testWidgets('fills a phone that is turned on its side', (tester) async {
      await pump(tester, openHalf);
      await tester.timedDrag(
        find.text('head'),
        const Offset(0, -40),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect(height(tester), closeTo(size.height * 0.56, 1));

      tester.view.physicalSize = size.flipped;
      await tester.pumpAndSettle();
      expect(height(tester), size.width);
    });
  });
}
