import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';
import 'package:mangabaka_app/shared/transitions/expand_route.dart';

void main() {
  const button = ValueKey('button');
  const page = ValueKey('page');
  const start = Rect.fromLTWH(20, 300, 160, 60);
  const full = Rect.fromLTWH(0, 0, 400, 800);

  Future<NavigatorState> pump(
    WidgetTester tester, {
    ValueNotifier<int>? tab,
    bool still = false,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
    final navigator = GlobalKey<NavigatorState>();
    final shown = tab ?? ValueNotifier(0);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        theme: AppTheme.build(inkPalette, showTooltips: false),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: child!,
        ),
        home: ValueListenableBuilder(
          valueListenable: shown,
          builder: (context, index, _) => IndexedStack(
            index: index,
            children: [
              Stack(
                children: [
                  Positioned.fromRect(
                    rect: start,
                    child: Builder(
                      key: button,
                      builder: (context) => GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => Navigator.of(context).push(
                          AppTransitions.expandFrom<void>(
                            ExpandSource(
                              context,
                              face: const Text('Face'),
                              color: Colors.grey,
                              radius: 20,
                            ),
                            const Scaffold(key: page, body: Text('Page')),
                          ),
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox.expand(),
            ],
          ),
        ),
      ),
    );
    return navigator.currentState!;
  }

  Rect opening(WidgetTester tester) => tester
      .widget<ClipRRect>(
        find.ancestor(of: find.byKey(page), matching: find.byType(ClipRRect)),
      )
      .clipper!
      .getClip(full.size)
      .outerRect;

  testWidgets('grows from the button to the whole screen', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(button));
    await tester.pump();
    // The first frame of a page is laid out unseen, to look for heroes.
    await tester.pump();
    expect(opening(tester), start);
    expect(find.text('Face'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 180));
    final half = opening(tester);
    expect(half.width, inExclusiveRange(start.width, full.width));
    expect(half.height, inExclusiveRange(start.height, full.height));

    await tester.pumpAndSettle();
    expect(opening(tester), full);
    expect(tester.getRect(find.byKey(page)), full);
    expect(find.text('Face'), findsNothing);
  });

  testWidgets('goes back into the button, also after the screen turned', (
    tester,
  ) async {
    final navigator = await pump(tester);
    await tester.tap(find.byKey(button));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(800, 400);
    await tester.pumpAndSettle();

    navigator.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final last = opening(tester);
    expect(last.left, closeTo(start.left, 3));
    expect(last.top, closeTo(start.top, 6));
    expect(last.height, closeTo(start.height, 12));
    await tester.pumpAndSettle();
    expect(find.byKey(page), findsNothing);
  });

  testWidgets('keeps the state of the page it opens', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(button));
    await tester.pump();
    await tester.pump();
    final early = tester.state(find.byKey(page));
    await tester.pumpAndSettle();
    expect(identical(tester.state(find.byKey(page)), early), isTrue);
  });

  testWidgets('fades away when its button is on another tab', (tester) async {
    final tab = ValueNotifier(0);
    addTearDown(tab.dispose);
    final navigator = await pump(tester, tab: tab);
    await tester.tap(find.byKey(button));
    await tester.pumpAndSettle();

    navigator.pop();
    tab.value = 1;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(opening(tester), full);
    await tester.pumpAndSettle();
    expect(find.byKey(page), findsNothing);
  });

  testWidgets('only fades when the device asks for less motion', (
    tester,
  ) async {
    await pump(tester, still: true);
    await tester.tap(find.byKey(button));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(opening(tester), full);
    await tester.pumpAndSettle();
  });

  test('without a button the page slides in', () {
    expect(
      AppTransitions.expandFrom<void>(null, const SizedBox()),
      isNot(isA<ExpandRoute<void>>()),
    );
  });
}
