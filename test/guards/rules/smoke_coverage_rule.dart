import '../support/guard.dart';

/// Holds the route table and the list of screens it cannot reach.
const smokeRouteTable = 'test/smoke/support/smoke_routes.dart';

final smokeCoverageRule = GuardRule(
  id: 'smoke-coverage',
  doc: 'docs/TESTING.md#smoke-sweep',
  summary:
      'Every screen class is in the smoke route table ($smokeRouteTable), '
      'or in its list of unreachable screens with a reason.',
  check: _check,
);

final _screenClass = RegExp(r'\bclass\s+([A-Z]\w*Screen)\b');

List<Violation> _check(SourceTree tree) {
  final table = tree.file(smokeRouteTable)?.codeText ?? '';
  final out = <Violation>[];
  for (final file in tree.dart('lib')) {
    for (var i = 0; i < file.bare.length; i++) {
      for (final m in _screenClass.allMatches(file.bare[i])) {
        final name = m.group(1)!;
        if (RegExp('\\b$name\\b').hasMatch(table)) continue;
        if (file.excused(smokeCoverageRule.id, i)) continue;
        out.add(
          Violation(
            file.path,
            'not-smoked',
            '$name is neither routed nor listed as unreachable',
            line: i + 1,
          ),
        );
      }
    }
  }
  return out;
}
