import '../support/guard.dart';

const themeHome = 'lib/core/theme/';

/// The picker renders the colour space itself (white to hue, clear to black).
const colourPickerFiles = {
  'lib/features/appearance/widgets/mb_color_picker.dart',
  'lib/features/appearance/widgets/color_picker_controls.dart',
};

final themeRule = GuardRule(
  id: 'theme',
  doc: 'lib/core/theme/README.md',
  summary:
      'A colour literal is invisible to every theme but the one it was picked '
      'on. Use context.colors.<token>, or FixedColors for content over '
      'imagery.',
  check: _check,
);

final _patterns = {
  'colour-literal': RegExp(r'\bColor\(0x'),
  'colors-white-black': RegExp(r'\bColors\.(white|black)\w*'),
  'color-from-argb': RegExp(r'\bColor\.from(ARGB|RGBO)\('),
};

List<Violation> _check(SourceTree tree) => scanLines(
  tree
      .dart('lib')
      .where(
        (f) =>
            !f.path.startsWith(themeHome) &&
            !colourPickerFiles.contains(f.path),
      ),
  rule: themeRule.id,
  patterns: _patterns,
);
