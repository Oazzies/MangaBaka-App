import '../support/guard.dart';

final responsiveRule = GuardRule(
  id: 'responsive',
  doc: 'docs/LAYOUT.md#resize-rules',
  summary:
      'The app stays smooth while its window resizes: nothing lays out '
      'hidden pages, rebuilds a subtree per frame, or re-decodes images as '
      'the width moves.',
  check: _check,
);

final _patterns = <String, (RegExp, String)>{
  'indexed-stack': (
    RegExp(r'\b(IndexedStack|Offstage)\('),
    'lays out hidden children every frame: use ActivePageStack',
  ),
  'layout-builder': (
    RegExp(r'\b(LayoutBuilder|SliverLayoutBuilder)\('),
    'rebuilds its subtree every frame of a resize: use DerivedLayoutBuilder '
        'for a decision, or layout-time geometry',
  ),
  'media-query-of': (
    RegExp(r'MediaQuery\.of\('),
    'depends on every aspect of the window: use sizeOf, textScalerOf, '
        'devicePixelRatioOf',
  ),
  'live-decode-width': (
    RegExp(
      r'\b(?:memC|c)acheWidth:(?!\s*WidgetUtils\.decodeWidth)\s*[^,\n]*[wW]idth',
    ),
    're-decodes the image whenever the width moves: use '
        'WidgetUtils.decodeWidth or a fixed width',
  ),
  'runtime-blur': (
    RegExp(r'\b(ImageFiltered|BackdropFilter)\('),
    're-rasterised every frame the area resizes: downsample instead',
  ),
  'intrinsic': (
    RegExp(r'\b(IntrinsicHeight|IntrinsicWidth)\('),
    'lays its subtree out twice',
  ),
  'animated-size-widget': (
    RegExp(r'\bAnimatedSize\('),
    'animates every frame its child follows the window: change size '
        'instantly, or excuse a child whose size does not follow the width',
  ),
  'shrink-wrap': (
    RegExp(r'shrinkWrap:\s*true'),
    'lays out every item of the list',
  ),
};

final _animatedContainer = RegExp(r'\bAnimatedContainer\(');
final _fixedNumber = RegExp(r'^\d+(\.\d+)?$');

List<Violation> _check(SourceTree tree) {
  final files = tree.dart('lib');
  return [
    for (final MapEntry(key: kind, value: (pattern, why)) in _patterns.entries)
      ...scanLines(
        files,
        rule: responsiveRule.id,
        patterns: {kind: pattern},
        detail: (_, m) => '${m.group(0)} $why',
      ),
    for (final file in files) ..._animatedSizes(file),
  ];
}

/// An AnimatedContainer sized by the window animates on every frame of a resize.
Iterable<Violation> _animatedSizes(SourceFile file) sync* {
  for (final m in _animatedContainer.allMatches(file.bareText)) {
    final line = file.lineOf(m.start);
    for (final arg in callArguments(file.bareText, m.end - 1)) {
      final colon = arg.indexOf(':');
      if (colon <= 0) continue;
      final name = arg.substring(0, colon).trim();
      final value = arg.substring(colon + 1).trim();
      if (!const {'width', 'height', 'constraints'}.contains(name)) continue;
      if (_fixedNumber.hasMatch(value)) continue;
      if (file.excused(responsiveRule.id, line)) continue;
      yield Violation(
        file.path,
        'animated-size',
        'AnimatedContainer($name: $value): size it with a SizedBox outside',
        line: line + 1,
      );
    }
  }
}
