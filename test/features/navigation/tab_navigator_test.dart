import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/theme/presets/default_palette.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/features/navigation/widgets/tab_navigator.dart';

const _source = Key('source');
const _target = Key('target');

class _Page extends StatelessWidget {
  const _Page();

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topLeft,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(
            body: Center(
              child: Hero(
                tag: 'cover',
                child: SizedBox(key: _target, width: 200, height: 300),
              ),
            ),
          ),
        ),
      ),
      child: const Hero(
        tag: 'cover',
        child: SizedBox(key: _source, width: 40, height: 60),
      ),
    ),
  );
}

void main() {
  testWidgets('a screen pushed inside a tab flies its Hero', (tester) async {
    final key = GlobalKey<NavigatorState>();
    final index = ValueNotifier(0);
    addTearDown(index.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: true),
        home: TabNavigator(
          navigatorKey: key,
          selectedIndex: index,
          pages: const [_Page()],
          overlay: const SizedBox.shrink(),
        ),
      ),
    );

    await tester.tap(find.byKey(_source));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(_source), findsNothing);
    final mid = tester.getSize(find.byKey(_target));
    expect(mid.width, greaterThan(40));
    expect(mid.width, lessThan(200));

    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(_target)), const Size(200, 300));
  });
}
