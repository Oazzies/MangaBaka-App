import '../support/guard.dart';

/// The composition root and the screens are the boundaries that may resolve services.
bool mayUseGetIt(String path) =>
    path == 'lib/main.dart' ||
    path == 'lib/core/di/service_locator.dart' ||
    path == 'lib/core/app_bootstrap.dart' ||
    path.startsWith('lib/app/') ||
    path.startsWith('lib/desktop/screens/') ||
    RegExp(r'^lib/features/[^/]+/screens/').hasMatch(path);

/// The ambient singletons; there are to be no new ones.
const ambientSingletons = {
  'LocalizationService',
  'SettingsManager',
  'ThemeController',
};

final diRule = GuardRule(
  id: 'di',
  doc: 'ARCHITECTURE.md#dependency-injection',
  summary:
      'getIt is resolved only in the composition root, feature screens/ and '
      'lib/desktop/screens/; everything else takes its dependencies through '
      'its constructor. No new `factory X() => _instance` singletons.',
  check: _check,
);

final _getIt = RegExp(r'\bgetIt\b\s*[<.(]|\bGetIt\.(instance|I)\b');
final _singleton = RegExp(
  r'\bfactory\s+(\w+)\s*\(\s*\)\s*(?:=>\s*_\w+\s*;|\{\s*return\s+_\w+\s*;)',
);

List<Violation> _check(SourceTree tree) {
  final files = tree.dart('lib');
  return [
    ...scanLines(
      files.where((f) => !mayUseGetIt(f.path)),
      rule: diRule.id,
      patterns: {'get-it': _getIt},
    ),
    ...scanLines(
      files,
      rule: diRule.id,
      patterns: {'singleton': _singleton},
      where: (m) => !ambientSingletons.contains(m.group(1)),
    ),
  ];
}
