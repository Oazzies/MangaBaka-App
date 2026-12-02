import 'dart:io';

import 'dart_lexer.dart';

/// Repo-relative, forward slashes.
String normalizePath(String path) {
  final posix = path.replaceAll(r'\', '/');
  return posix.startsWith('./') ? posix.substring(2) : posix;
}

/// The repo path a directive's URI points at, or null outside this package.
String? resolveUri(String from, String uri) {
  const package = 'package:mangabaka_app/';
  if (uri.startsWith(package)) return 'lib/${uri.substring(package.length)}';
  if (uri.contains(':')) return null;
  final segments = from.split('/')..removeLast();
  for (final s in uri.split('/')) {
    if (s == '..') {
      if (segments.isNotEmpty) segments.removeLast();
    } else if (s != '.') {
      segments.add(s);
    }
  }
  return segments.join('/');
}

bool isGeneratedDart(String path) =>
    path.endsWith('.g.dart') ||
    path.endsWith('.freezed.dart') ||
    path.endsWith('.mocks.dart');

/// One file as a guard sees it, line by line, in three views of the same columns.
class SourceFile {
  final String path;
  final String text;

  SourceFile(this.path, String text) : text = text.replaceAll('\r\n', '\n');

  late final List<String> lines = _split(text);

  /// Comments blanked out; string literals intact.
  late final List<String> code = _split(_stripped.code);

  /// Comments and string contents blanked out, quotes kept.
  late final List<String> bare = _split(_stripped.bare);

  late final StrippedSource _stripped = stripDart(text);

  /// The whole file with comments blanked, for patterns that span lines.
  String get codeText => _stripped.code;

  String get bareText => _stripped.bare;

  /// Only the literal characters of strings; everything else is blank.
  String get literalText => _stripped.literal;

  int get lineCount =>
      lines.isNotEmpty && lines.last.isEmpty ? lines.length - 1 : lines.length;

  bool get isPart =>
      RegExp(r'^\s*part\s+of\b', multiLine: true).hasMatch(codeText);

  /// 0-based line of a character offset.
  int lineOf(int offset) => '\n'.allMatches(text.substring(0, offset)).length;

  /// `// <rule>-ok: <why>` on the line, or above it within three code lines.
  bool excused(String rule, int index) {
    final marker = excuseMarker(rule);
    var codeLines = 0;
    for (var j = index; j >= 0; j--) {
      final line = lines[j];
      if (marker.hasMatch(line)) return true;
      final isComment = line.trimLeft().startsWith('//');
      if (!isComment && j != index && ++codeLines > 3) break;
    }
    return false;
  }

  /// A marker anywhere in the file excuses a rule that judges the file as a whole.
  bool fileExcused(String rule) => lines.any(excuseMarker(rule).hasMatch);

  static List<String> _split(String s) => s.split('\n');
}

/// The reason is mandatory: a bare `<rule>-ok:` excuses nothing.
RegExp excuseMarker(String rule) =>
    RegExp('(//|#)\\s*${RegExp.escape(rule)}-ok:\\s*\\S');

/// Every file a guard may look at, from disk or from a fixture map.
abstract class SourceTree {
  SourceTree();

  factory SourceTree.memory(Map<String, String> files) = _MemoryTree;

  static final SourceTree disk = _DiskTree();

  /// Every file path under [dir], recursively, sorted.
  List<String> files(String dir);

  String? read(String path);

  bool exists(String path) => read(path) != null;

  final Map<String, SourceFile> _parsed = {};

  SourceFile? file(String path) {
    final cached = _parsed[path];
    if (cached != null) return cached;
    final text = read(path);
    if (text == null) return null;
    return _parsed[path] = SourceFile(path, text);
  }

  /// Hand-written Dart files under [dir].
  List<SourceFile> dart(String dir) => [
    for (final path in files(dir))
      if (path.endsWith('.dart') && !isGeneratedDart(path)) file(path)!,
  ];

  /// Names of the files and folders directly inside [dir].
  Set<String> children(String dir) {
    final prefix = dir.endsWith('/') ? dir : '$dir/';
    return {
      for (final path in files(dir))
        path.substring(prefix.length).split('/').first,
    };
  }

  bool isDirectory(String path) => files(path).isNotEmpty;
}

class _MemoryTree extends SourceTree {
  final Map<String, String> _files;

  _MemoryTree(Map<String, String> files)
    : _files = {for (final e in files.entries) normalizePath(e.key): e.value};

  @override
  List<String> files(String dir) {
    final prefix = dir.endsWith('/') ? dir : '$dir/';
    return _files.keys.where((p) => p.startsWith(prefix)).toList()..sort();
  }

  @override
  String? read(String path) => _files[normalizePath(path)];
}

class _DiskTree extends SourceTree {
  final Map<String, List<String>> _listings = {};

  @override
  List<String> files(String dir) => _listings[dir] ??= () {
    final d = Directory(dir);
    if (!d.existsSync()) return <String>[];
    return d
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => normalizePath(f.path))
        .toList()
      ..sort();
  }();

  @override
  String? read(String path) {
    final f = File(path);
    return f.existsSync() ? f.readAsStringSync() : null;
  }
}

/// [open] is the index of a call's `(`; returns its top-level arguments, trimmed.
List<String> callArguments(String code, int open) {
  final args = <String>[];
  var depth = 0;
  var start = open + 1;
  for (var i = open; i < code.length; i++) {
    final c = code[i];
    if (c == '(' || c == '[' || c == '{') depth++;
    if (c == ')' || c == ']' || c == '}') {
      depth--;
      if (depth == 0) {
        final last = code.substring(start, i).trim();
        if (last.isNotEmpty) args.add(last);
        return args;
      }
    }
    if (c == ',' && depth == 1) {
      args.add(code.substring(start, i).trim());
      start = i + 1;
    }
  }
  return args;
}
