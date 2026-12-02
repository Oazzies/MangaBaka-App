import 'dart:convert';

import '../support/guard.dart';

const englishStrings = 'assets/lang/en.json';

final l10nRule = GuardRule(
  id: 'l10n',
  doc: 'CONTRIBUTING.md#translations',
  summary:
      'Every user visible string is a key in $englishStrings, read with '
      "translate('key'); no literal Text('words'); DateFormat gets the "
      'current locale.',
  check: _check,
);

final _translate = RegExp(r"""\btranslate(?:Or)?\(\s*'([^'$\\]+)'""");
final _textCall = RegExp(r'''\bText\(\s*r?(['"])''');
final _interpolation = RegExp(r'\$\w+');
final _words = RegExp(r'[A-Za-z]{2,}');
final _dateFormat = RegExp(r'\bDateFormat(\.\w+)?\(');

List<Violation> _check(SourceTree tree) {
  final keys = _keys(tree);
  final files = tree.dart('lib');
  final id = l10nRule.id;
  return [
    ...scanText(
      files,
      rule: id,
      kind: 'missing-key',
      pattern: _translate,
      bare: false,
      where: (m) => !keys.contains(m.group(1)),
      detail: (m) => "'${m.group(1)}' is not in $englishStrings",
    ),
    for (final file in files) ..._literalTexts(file),
    for (final file in files) ..._dateFormats(file),
  ];
}

Set<String> _keys(SourceTree tree) {
  final json = tree.read(englishStrings);
  if (json == null) return const {};
  final decoded = jsonDecode(json) as Map<String, Object?>;
  final strings = decoded['strings'] as Map<String, Object?>? ?? const {};
  return strings.keys.toSet();
}

/// The bare view finds where the literal ends; the literal view says what it reads.
Iterable<Violation> _literalTexts(SourceFile file) sync* {
  final bare = file.bareText;
  for (final m in _textCall.allMatches(bare)) {
    final quote = m.group(1)!;
    final open = m.end - 1;
    final delimiter = bare.startsWith(quote * 3, open) ? quote * 3 : quote;
    final start = open + delimiter.length;
    final end = bare.indexOf(delimiter, start);
    if (end < 0) continue;
    final text = file.literalText.substring(start, end);
    if (!_words.hasMatch(text.replaceAll(_interpolation, ''))) continue;
    final line = file.lineOf(m.start);
    if (file.excused(l10nRule.id, line)) continue;
    yield Violation(
      file.path,
      'literal-text',
      '"${text.trim()}" is not translated',
      line: line + 1,
    );
  }
}

/// `DateFormat(pattern, locale)` and `DateFormat.yMd(locale)`: one argument more than the pattern.
Iterable<Violation> _dateFormats(SourceFile file) sync* {
  for (final m in _dateFormat.allMatches(file.bareText)) {
    final args = callArguments(file.bareText, m.end - 1);
    final needed = m.group(1) == null ? 2 : 1;
    if (args.length >= needed) continue;
    final line = file.lineOf(m.start);
    if (file.excused(l10nRule.id, line)) continue;
    yield Violation(
      file.path,
      'date-format-locale',
      file.lines[line].trim(),
      line: line + 1,
    );
  }
}
