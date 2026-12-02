import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'baseline.dart';
import 'source_scanner.dart';

export 'source_scanner.dart';

/// One rule broken once. [measure] is 1 for an occurrence, or a size for rules that cap one.
class Violation {
  final String path;
  final String kind;

  /// 1-based; null when the whole file or folder is the problem.
  final int? line;
  final String detail;
  final int measure;

  const Violation(
    this.path,
    this.kind,
    this.detail, {
    this.line,
    this.measure = 1,
  });

  String get location => line == null ? path : '$path:$line';

  @override
  String toString() => '$location ($kind): $detail';
}

class GuardRule {
  /// The baseline file name and the excuse marker, `// <id>-ok: <why>`.
  final String id;

  /// Where the rule is explained, e.g. `docs/LAYOUT.md#resize-rules`.
  final String doc;

  final String summary;

  final List<Violation> Function(SourceTree tree) check;

  const GuardRule({
    required this.id,
    required this.doc,
    required this.summary,
    required this.check,
  });
}

/// Set to shrink baselines to what the code now has. It never adds an entry.
bool get updatingBaselines =>
    Platform.environment['UPDATE_GUARD_BASELINES'] == '1';

/// The repo check: fails on a new violation and on a baseline entry that no longer applies.
void expectGuard(GuardRule rule) {
  final found = rule.check(SourceTree.disk);
  final baseline = Baseline.load(rule.id);
  final verdict = Ratchet(found, baseline);
  if (updatingBaselines) {
    baseline.shrinkTo(verdict.measured).save();
    if (verdict.added.isEmpty) return;
  }
  if (verdict.isClean) return;
  fail(verdict.describe(rule));
}

/// For fixture tests: runs [rule] over an in-memory tree.
List<Violation> runFixture(GuardRule rule, Map<String, String> files) =>
    rule.check(SourceTree.memory(files));

/// Like [scanLines], over the whole file, for patterns that span a line break.
List<Violation> scanText(
  Iterable<SourceFile> files, {
  required String rule,
  required String kind,
  required RegExp pattern,
  bool bare = true,
  bool Function(RegExpMatch match)? where,
  String Function(RegExpMatch match)? detail,
}) {
  final out = <Violation>[];
  for (final file in files) {
    for (final match in pattern.allMatches(
      bare ? file.bareText : file.codeText,
    )) {
      if (where != null && !where(match)) continue;
      final line = file.lineOf(match.start);
      if (file.excused(rule, line)) continue;
      out.add(
        Violation(
          file.path,
          kind,
          detail?.call(match) ?? file.lines[line].trim(),
          line: line + 1,
        ),
      );
    }
  }
  return out;
}

/// Applies a line-pattern check to every file, honouring excuses.
List<Violation> scanLines(
  Iterable<SourceFile> files, {
  required String rule,
  required Map<String, RegExp> patterns,
  bool bare = true,
  bool Function(RegExpMatch match)? where,
  String Function(String kind, RegExpMatch match)? detail,
}) {
  final out = <Violation>[];
  for (final file in files) {
    final view = bare ? file.bare : file.code;
    for (var i = 0; i < view.length; i++) {
      for (final MapEntry(key: kind, value: pattern) in patterns.entries) {
        for (final match in pattern.allMatches(view[i])) {
          if (where != null && !where(match)) continue;
          if (file.excused(rule, i)) continue;
          out.add(
            Violation(
              file.path,
              kind,
              detail?.call(kind, match) ?? file.lines[i].trim(),
              line: i + 1,
            ),
          );
        }
      }
    }
  }
  return out;
}
