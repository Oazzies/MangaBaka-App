import '../support/guard.dart';

final importDirectionRule = GuardRule(
  id: 'import-direction',
  doc: 'ARCHITECTURE.md#dependency-direction',
  summary:
      'Dependencies point one way: core <- features <- desktop <- app. '
      'lib/core imports none of the others; inside a feature only screens/ '
      'may import lib/desktop; only lib/app and main.dart import lib/app.',
  check: _check,
);

final _directive = RegExp(
  r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

enum Layer { core, features, desktop, app }

Layer? layerOf(String path) {
  if (path == 'lib/main.dart' || path.startsWith('lib/app/')) return Layer.app;
  if (path.startsWith('lib/desktop/')) return Layer.desktop;
  if (path.startsWith('lib/features/')) return Layer.features;
  if (path.startsWith('lib/core/') || path.startsWith('lib/shared/')) {
    return Layer.core;
  }
  return null;
}

bool _allowed(String from, Layer source, Layer target) {
  if (source == Layer.app) return true;
  if (target == Layer.app) return false;
  return switch (source) {
    Layer.core => target == Layer.core,
    Layer.features =>
      target != Layer.desktop ||
          RegExp(r'^lib/features/[^/]+/screens/').hasMatch(from),
    Layer.desktop => true,
    Layer.app => true,
  };
}

List<Violation> _check(SourceTree tree) {
  final out = <Violation>[];
  for (final file in tree.dart('lib')) {
    final source = layerOf(file.path);
    if (source == null) continue;
    for (final m in _directive.allMatches(file.codeText)) {
      final target = resolveUri(file.path, m.group(1)!);
      final targetLayer = target == null ? null : layerOf(target);
      if (targetLayer == null || _allowed(file.path, source, targetLayer)) {
        continue;
      }
      final line = file.lineOf(m.start + m.group(0)!.indexOf(m.group(1)!));
      if (file.excused(importDirectionRule.id, line)) continue;
      out.add(
        Violation(
          file.path,
          '${source.name}-imports-${targetLayer.name}',
          target!,
          line: line + 1,
        ),
      );
    }
  }
  return out;
}
