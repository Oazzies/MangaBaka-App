import 'package:flutter_test/flutter_test.dart';

import 'rules/layout_rule.dart';
import 'support/guard.dart';

void main() {
  test('layout reads width classes, not orientation or platform', () {
    expectGuard(layoutRule);
  });

  group('fixture', () {
    test('catches orientation, width literals and platform checks in UI', () {
      final found = runFixture(layoutRule, {
        'lib/features/x/widgets/a.dart': '''
final o = MediaQuery.orientationOf(context) == Orientation.landscape;
final compact = constraints.maxWidth < 600;
final wide = 1100 <= size.width;
final android = Platform.isAndroid;
''',
        'lib/features/x/services/s.dart': 'final w = Platform.isWindows;',
      });
      expect(
        found.map((v) => '${v.line} ${v.kind}'),
        unorderedEquals([
          '1 orientation',
          '1 orientation',
          '2 width-literal',
          '3 width-literal',
          '4 platform',
        ]),
      );
    });

    test('ignores small numbers, strings, its home folder and excuses', () {
      const ok = 'layout-ok';
      final found = runFixture(layoutRule, {
        'lib/features/x/widgets/a.dart':
            '''
final visible = width > 0;
const label = 'width < 600';
// $ok: the camera preview really rotates with the device
final o = MediaQuery.orientationOf(context);
''',
        'lib/core/layout/width_class.dart': 'final c = width < 600;',
      });
      expect(found, isEmpty);
    });
  });
}
