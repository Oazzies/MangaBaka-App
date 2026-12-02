import 'package:flutter_test/flutter_test.dart';

import 'rules/l10n_rule.dart';
import 'support/guard.dart';

void main() {
  test('user visible strings are translated keys', () {
    expectGuard(l10nRule);
  });

  group('fixture', () {
    const strings = '{"strings": {"home": "Home"}}';

    test(
      'catches a missing key, a literal Text and a localeless DateFormat',
      () {
        final found = runFixture(l10nRule, {
          englishStrings: strings,
          'lib/features/x/widgets/w.dart': '''
final a = l10n.translate('home');
final b = l10n.translate('no_such_key');
const c = Text('Hello there');
final d = DateFormat('yMMMd').format(now);
final e = DateFormat.yMMMd().format(now);
''',
        });
        expect(
          found.map((v) => '${v.line} ${v.kind}'),
          unorderedEquals([
            '2 missing-key',
            '3 literal-text',
            '4 date-format-locale',
            '5 date-format-locale',
          ]),
        );
      },
    );

    test('allows symbols, interpolation, a locale and an excuse', () {
      const ok = 'l10n-ok';
      final found = runFixture(l10nRule, {
        englishStrings: strings,
        'lib/features/x/widgets/w.dart':
            '''
const a = Text('•');
final b = Text('\${count}');
final c = DateFormat('yMMMd', locale).format(now);
final d = DateFormat.yMMMd(
  locale,
).format(now);
// $ok: the brand name is never translated
const e = Text('MangaBaka');
''',
      });
      expect(found, isEmpty);
    });
  });
}
