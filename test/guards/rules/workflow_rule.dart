import 'package:yaml/yaml.dart';

import '../support/guard.dart';

const workflowsDir = '.github/workflows';

final workflowRule = GuardRule(
  id: 'workflow',
  doc: 'CONTRIBUTING.md#ci',
  summary:
      'Workflows pin every action to a full commit SHA with its version in a '
      'comment, never trigger on pull_request_target, declare permissions on '
      'every job, and never set MANGABAKA_ALLOW_DEBUG_SIGNING.',
  check: _check,
);

final _pinned = RegExp(r'^[^@\s]+@[0-9a-f]{40}$');
final _versionComment = RegExp(r'#\s*v?\d');

List<Violation> _check(SourceTree tree) => [
  for (final path in tree.files(workflowsDir))
    if (path.endsWith('.yml') || path.endsWith('.yaml'))
      ..._Workflow(path, tree.read(path)!).check(),
];

class _Workflow {
  final String path;
  final List<String> lines;
  final String text;
  final out = <Violation>[];

  _Workflow(this.path, String raw)
    : text = raw.replaceAll('\r\n', '\n'),
      lines = raw.replaceAll('\r\n', '\n').split('\n');

  List<Violation> check() {
    _debugSigning();
    final YamlNode root;
    try {
      root = loadYamlNode(text, sourceUrl: Uri.file(path));
    } on YamlException catch (e) {
      _add('parse', e.message, e.span?.start.line ?? 0);
      return out;
    }
    if (root is! YamlMap) {
      _add('parse', 'not a mapping', 0);
      return out;
    }
    _triggers(_get(root, 'on'));
    final jobs = _get(root, 'jobs');
    if (jobs is YamlMap) {
      for (final MapEntry(key: name, value: job) in jobs.nodes.entries) {
        if (job is! YamlMap) continue;
        final line = (name as YamlNode).span.start.line;
        if (_get(job, 'permissions') == null) {
          _add(
            'job-permissions',
            'job "${name.value}" has no permissions',
            line,
          );
        }
        _uses(_get(job, 'uses'));
        final steps = _get(job, 'steps');
        if (steps is YamlList) {
          for (final step in steps.nodes) {
            if (step is YamlMap) _uses(_get(step, 'uses'));
          }
        }
      }
    }
    return out;
  }

  void _triggers(YamlNode? on) {
    final names = switch (on) {
      YamlScalar() => [on],
      YamlList() => on.nodes,
      YamlMap() => on.nodes.keys.cast<YamlNode>(),
      _ => <YamlNode>[],
    };
    for (final node in names) {
      if (node.value == 'pull_request_target') {
        _add(
          'pull-request-target',
          'runs fork code with secrets and a write token',
          node.span.start.line,
        );
      }
    }
  }

  void _uses(YamlNode? node) {
    if (node is! YamlScalar || node.value is! String) return;
    final value = node.value as String;
    if (value.startsWith('./')) return;
    final line = node.span.start.line;
    final pinned = value.startsWith('docker://')
        ? value.contains('@sha256:')
        : _pinned.hasMatch(value);
    if (!pinned) {
      _add('unpinned-action', '$value: pin it to a full commit SHA', line);
    } else if (!_versionComment.hasMatch(lines[line])) {
      _add('version-comment', '$value: add "# vX.Y.Z" after the SHA', line);
    }
  }

  void _debugSigning() {
    for (var i = 0; i < lines.length; i++) {
      final content = lines[i].split(RegExp(r'(^|\s)#')).first;
      if (content.contains('MANGABAKA_ALLOW_DEBUG_SIGNING')) {
        _add(
          'debug-signing',
          'a release must never sign with the debug key',
          i,
        );
      }
    }
  }

  /// [line] is 0-based. The excuse sits on the line or one of the two above.
  void _add(String kind, String detail, int line) {
    final marker = excuseMarker(workflowRule.id);
    for (var j = line; j >= 0 && j >= line - 2; j--) {
      if (j < lines.length && marker.hasMatch(lines[j])) return;
    }
    out.add(Violation(path, kind, detail, line: line + 1));
  }

  static YamlNode? _get(YamlMap map, String key) {
    for (final MapEntry(key: k, value: v) in map.nodes.entries) {
      if ((k is YamlNode ? k.value : k) == key) return v;
    }
    return null;
  }
}
