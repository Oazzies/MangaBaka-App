import '../support/guard.dart';

const maxFileLines = 300;
const maxLibraryLines = 600;

final fileSizeRule = GuardRule(
  id: 'file-size',
  doc: 'ARCHITECTURE.md#file-size',
  summary:
      'Files stay at or under $maxFileLines lines, and a library with its '
      'part files at or under $maxLibraryLines. Extract a widget or a class '
      'instead of adding a part.',
  check: _check,
);

final _partDirective = RegExp(
  r'''^\s*part\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

List<Violation> _check(SourceTree tree) {
  final out = <Violation>[];
  for (final file in [...tree.dart('lib'), ...tree.dart('test')]) {
    if (file.fileExcused(fileSizeRule.id)) continue;
    final lines = file.lineCount;
    if (lines > maxFileLines) {
      out.add(
        Violation(
          file.path,
          'file',
          '$lines lines, limit $maxFileLines',
          measure: lines,
        ),
      );
    }
    if (file.isPart) continue;
    final parts = [
      for (final m in _partDirective.allMatches(file.codeText))
        resolveUri(file.path, m.group(1)!)!,
    ].where((p) => !isGeneratedDart(p));
    if (parts.isEmpty) continue;
    var total = lines;
    for (final part in parts) {
      total += tree.file(part)?.lineCount ?? 0;
    }
    if (total > maxLibraryLines) {
      out.add(
        Violation(
          file.path,
          'library',
          '$total lines with ${parts.length} part file(s), '
              'limit $maxLibraryLines',
          measure: total,
        ),
      );
    }
  }
  return out;
}
