import 'package:flutter_test/flutter_test.dart';

import 'rules/import_direction_rule.dart';
import 'support/guard.dart';

void main() {
  test('imports follow the dependency direction', () {
    expectGuard(importDirectionRule);
  });

  group('fixture', () {
    test('catches imports against the direction', () {
      final found = runFixture(importDirectionRule, {
        'lib/core/a.dart':
            "import 'package:mangabaka_app/features/x/models/m.dart';\n"
            "import '../desktop/d.dart';",
        'lib/features/x/widgets/w.dart':
            "import 'package:mangabaka_app/desktop/d.dart';\n"
            "export '../../../main.dart';",
        'lib/desktop/d.dart': "import 'package:mangabaka_app/app/root.dart';",
      });
      expect(
        found.map((v) => '${v.path}:${v.line} ${v.kind}'),
        unorderedEquals([
          'lib/core/a.dart:1 core-imports-features',
          'lib/core/a.dart:2 core-imports-desktop',
          'lib/features/x/widgets/w.dart:1 features-imports-desktop',
          'lib/features/x/widgets/w.dart:2 features-imports-app',
          'lib/desktop/d.dart:1 desktop-imports-app',
        ]),
      );
    });

    test('allows the direction, screens to desktop, and an excuse', () {
      const ok = 'import-direction-ok';
      final found = runFixture(importDirectionRule, {
        'lib/features/x/screens/s.dart':
            "import 'package:mangabaka_app/desktop/d.dart';\n"
            "import 'package:mangabaka_app/core/c.dart';\n"
            "import 'package:flutter/material.dart';",
        'lib/desktop/d.dart':
            "import 'package:mangabaka_app/features/x/models/m.dart';",
        'lib/app/root.dart': "import 'package:mangabaka_app/desktop/d.dart';",
        'lib/core/c.dart':
            '// $ok: moves to lib/app with the composition root\n'
            "import 'package:mangabaka_app/features/x/models/m.dart';",
        'lib/core/comment.dart':
            "// import 'package:mangabaka_app/desktop/d.dart';",
      });
      expect(found, isEmpty);
    });
  });
}
