import '../support/guard.dart';

final testMirrorRule = GuardRule(
  id: 'test-mirror',
  doc: 'docs/TESTING.md#test-mirroring',
  summary:
      'Every file in a controllers/ or services/ folder has a test of the '
      'same name: lib/features/<f>/**/x.dart is tested by '
      'test/features/<f>/**/x_test.dart, lib/core/** by test/core/**, '
      'lib/desktop/** by test/desktop/**.',
  check: _check,
);

final _layered = RegExp(r'/(controllers|services)/');

/// The test folder a lib file's test lives under.
String mirrorRoot(String libPath) {
  final segments = libPath.split('/');
  if (segments.length > 2 && segments[1] == 'features') {
    return 'test/features/${segments[2]}';
  }
  if (segments.length > 2) return 'test/${segments[1]}';
  return 'test';
}

List<Violation> _check(SourceTree tree) {
  final tests = <String, Set<String>>{};
  Set<String> testsUnder(String root) => tests[root] ??= {
    for (final p in tree.files(root))
      if (p.endsWith('_test.dart')) p.split('/').last,
  };

  final out = <Violation>[];
  for (final file in tree.dart('lib')) {
    if (!_layered.hasMatch(file.path) || file.isPart) continue;
    if (file.fileExcused(testMirrorRule.id)) continue;
    final name = file.path.split('/').last.replaceFirst(RegExp(r'\.dart$'), '');
    final root = mirrorRoot(file.path);
    if (testsUnder(root).contains('${name}_test.dart')) continue;
    out.add(
      Violation(file.path, 'missing-test', 'no ${name}_test.dart under $root/'),
    );
  }
  return out;
}
