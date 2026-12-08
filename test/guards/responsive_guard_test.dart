import 'package:flutter_test/flutter_test.dart';

import 'rules/responsive_rule.dart';
import 'support/guard.dart';

void main() {
  test('lib follows the resize rules', () {
    expectGuard(responsiveRule);
  });

  group('fixture', () {
    test('catches each resize hazard', () {
      final found = runFixture(responsiveRule, {
        'lib/features/x/widgets/w.dart': '''
final a = IndexedStack(children: pages);
final b = LayoutBuilder(builder: build);
final c = MediaQuery.of(context).size;
final d = Image(memCacheWidth: (width * dpr).round());
final e = BackdropFilter(filter: blur);
final f = IntrinsicHeight(child: row);
final g = ListView(shrinkWrap: true);
final h = AnimatedContainer(
  duration: d,
  width: available / 2,
);
final i = AnimatedSize(duration: d, child: grid);
final j = Image.asset(a, cacheWidth: (width * dpr).round());
''',
      });
      expect(
        found.map((v) => '${v.line} ${v.kind}'),
        unorderedEquals([
          '1 indexed-stack',
          '2 layout-builder',
          '3 media-query-of',
          '4 live-decode-width',
          '5 runtime-blur',
          '6 intrinsic',
          '7 shrink-wrap',
          '8 animated-size',
          '12 animated-size-widget',
          '13 live-decode-width',
        ]),
      );
    });

    test('allows the safe forms and an excuse', () {
      const ok = 'responsive-ok';
      final found = runFixture(responsiveRule, {
        'lib/features/x/widgets/w.dart':
            '''
final a = DerivedLayoutBuilder(builder: build);
final b = MediaQuery.sizeOf(context);
final c = Image(memCacheWidth: WidgetUtils.decodeWidth(width, dpr));
final d = AnimatedContainer(duration: d, width: 48);
final f = Image.asset(a, cacheWidth: 96);
// $ok: a fixed-width panel
final g = AnimatedSize(duration: d, child: body);
// $ok: a two-item list inside a dialog
final e = ListView(
  shrinkWrap: true,
);
''',
      });
      expect(found, isEmpty);
    });
  });
}
