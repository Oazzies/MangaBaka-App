import '../support/guard.dart';

const featureFolders = {
  'controllers',
  'models',
  'screens',
  'services',
  'widgets',
};

final featureFoldersRule = GuardRule(
  id: 'feature-folders',
  doc: 'ARCHITECTURE.md#feature-folders',
  summary:
      'A feature holds only the folders ${featureFolders.join(', ')} '
      '(subfolders inside them are fine) and no files at its root.',
  check: _check,
);

List<Violation> _check(SourceTree tree) {
  final out = <Violation>[];
  for (final feature in tree.children('lib/features')) {
    final root = 'lib/features/$feature';
    if (!tree.isDirectory(root)) continue;
    for (final entry in tree.children(root)) {
      final path = '$root/$entry';
      if (tree.isDirectory(path)) {
        if (featureFolders.contains(entry)) continue;
        // Weighted by its files, so a stray folder cannot grow while it waits to be moved.
        final files = tree.files(path).where((p) => p.endsWith('.dart')).length;
        if (files == 0) continue;
        out.add(
          Violation(path, 'folder', '$files Dart file(s)', measure: files),
        );
      } else if (path.endsWith('.dart')) {
        final file = tree.file(path);
        if (file == null || file.fileExcused(featureFoldersRule.id)) continue;
        out.add(Violation(path, 'root-file', 'a file at the feature root'));
      }
    }
  }
  return out;
}
