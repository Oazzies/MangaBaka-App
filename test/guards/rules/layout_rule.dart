import '../support/guard.dart';

/// The only place layout may read orientation, platform or raw breakpoints.
const layoutHome = 'lib/core/layout/';

final layoutRule = GuardRule(
  id: 'layout',
  doc: 'docs/LAYOUT.md#width-classes',
  summary:
      'Layout follows width classes, never orientation or platform. Read '
      'WidthClass and the named values in $layoutHome'
      'breakpoints.dart (docs/LAYOUT.md#breakpoints) instead of comparing a '
      'width with a number, checking orientation, or asking Platform in UI.',
  check: _check,
);

final _orientation = RegExp(
  r'\bOrientation\.(portrait|landscape)\b|\borientationOf\(|'
  r'\bOrientationBuilder\b|\.orientation\b',
);

final _width = r'[\w.]*[wW]idth\b';
final _number = r'\d+(?:\.\d+)?';
final _compare = r'(?:<=|>=|<|>)';
final _widthLiteral = RegExp(
  '$_width\\s*$_compare\\s*($_number)|($_number)\\s*$_compare\\s*$_width',
);

/// Below this a compared number is a guard value (0, 1, a padding), not a breakpoint.
const _smallestBreakpoint = 300;

final _platform = RegExp(
  r'\bPlatform\.is(Android|IOS|Windows|MacOS|Linux|Fuchsia)\b|'
  r'\bdefaultTargetPlatform\b',
);

bool isUiFile(String path) =>
    path == 'lib/main.dart' ||
    path.startsWith('lib/desktop/') ||
    path.contains('/screens/') ||
    path.contains('/widgets/');

List<Violation> _check(SourceTree tree) {
  final files = tree.dart('lib').where((f) => !f.path.startsWith(layoutHome));
  return [
    ...scanLines(
      files,
      rule: layoutRule.id,
      patterns: {'orientation': _orientation},
    ),
    ...scanLines(
      files,
      rule: layoutRule.id,
      patterns: {'width-literal': _widthLiteral},
      where: (m) =>
          double.parse(m.group(1) ?? m.group(2)!) >= _smallestBreakpoint,
    ),
    ...scanLines(
      files.where((f) => isUiFile(f.path)),
      rule: layoutRule.id,
      patterns: {'platform': _platform},
    ),
  ];
}
