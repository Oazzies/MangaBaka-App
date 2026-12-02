import 'package:flutter_test/flutter_test.dart';

import 'rules/file_size_rule.dart';
import 'support/guard.dart';

void main() {
  test('files and libraries stay within their size', () {
    expectGuard(fileSizeRule);
  });

  group('fixture', () {
    String lines(int n) => List.filled(n, 'final a = 1;').join('\n');

    test('catches a long file and a long library, not generated parts', () {
      final found = runFixture(fileSizeRule, {
        'lib/long.dart': lines(301),
        'lib/lib.dart':
            "part 'lib_a.dart';\npart 'lib_b.dart';\npart 'lib.g.dart';\n"
            '${lines(200)}',
        'lib/lib_a.dart': "part of 'lib.dart';\n${lines(299)}",
        'lib/lib_b.dart': "part of 'lib.dart';\n${lines(199)}",
        'lib/lib.g.dart': lines(900),
        'test/ok_test.dart': lines(300),
      });
      expect(
        found.map((v) => '${v.path} ${v.kind} ${v.measure}'),
        unorderedEquals(['lib/long.dart file 301', 'lib/lib.dart library 703']),
      );
    });

    test('honours a file excuse', () {
      const ok = 'file-size-ok';
      final found = runFixture(fileSizeRule, {
        'lib/table.dart': '// $ok: a generated lookup table\n${lines(400)}',
      });
      expect(found, isEmpty);
    });
  });
}
