import 'package:flutter_test/flutter_test.dart';

import 'rules/theme_rule.dart';
import 'support/guard.dart';

void main() {
  test('no hardcoded colours outside lib/core/theme', () {
    expectGuard(themeRule);
  });

  group('fixture', () {
    test('catches each kind of colour literal', () {
      final found = runFixture(themeRule, {
        'lib/features/x/widgets/w.dart': '''
const a = Color(0xFF000000);
final b = Colors.white70;
final c = Color.fromARGB(255, 0, 0, 0);
''',
      });
      expect(
        found.map((v) => '${v.line} ${v.kind}'),
        unorderedEquals([
          '1 colour-literal',
          '2 colors-white-black',
          '3 color-from-argb',
        ]),
      );
    });

    test('allows the theme folder, the picker, comments and an excuse', () {
      const ok = 'theme-ok';
      final found = runFixture(themeRule, {
        'lib/core/theme/palette.dart': 'const ink = Color(0xFF101010);',
        colourPickerFiles.first: 'final white = Colors.white;',
        'lib/features/x/widgets/w.dart':
            '// was Colors.white before the theming pass\n'
            '// $ok: the QR code must stay black on white to scan\n'
            'const qr = Colors.black;',
      });
      expect(found, isEmpty);
    });
  });
}
