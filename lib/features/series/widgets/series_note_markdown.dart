import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/navigation/external_links.dart';

class SeriesNoteMarkdown extends StatelessWidget {
  /// A list level is 28 pixels wide, so a phone has no room for more.
  static const int maxNesting = 10;

  final String data;
  final bool selectable;

  /// How images draw; by default those from the web load and any other shows its alt text.
  final MarkdownImageBuilder? imageBuilder;

  const SeriesNoteMarkdown({
    super.key,
    required this.data,
    this.selectable = true,
    this.imageBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bodyStyle = AppTypography.sans(
      color: c.text,
      fontSize: 13.5,
      height: 1.5,
    );

    final nesting = _NestingLimit(bodyStyle, selectable: selectable);

    return MarkdownBody(
      data: data,
      selectable: selectable,
      softLineBreak: true,
      imageBuilder:
          imageBuilder ??
          (uri, title, alt) => ExternalLinks.isAllowed(uri)
              ? Image.network(
                  uri.toString(),
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                )
              : alt == null || alt.trim().isEmpty
              ? const SizedBox.shrink()
              : Text(alt, style: bodyStyle.copyWith(color: c.textMuted)),
      builders: {'ul': nesting, 'ol': nesting, 'blockquote': nesting},
      onTapLink: (text, href, title) {
        final uri = ExternalLinks.parse(href);
        if (uri != null) ExternalLinks.open(uri);
      },
      styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
        p: bodyStyle,
        pPadding: const EdgeInsets.only(bottom: 6),
        a: bodyStyle.copyWith(
          color: c.accent,
          fontWeight: FontWeight.w600,
          decoration: TextDecoration.underline,
          decorationColor: c.accent,
        ),
        strong: bodyStyle.copyWith(fontWeight: FontWeight.w700),
        em: bodyStyle.copyWith(fontStyle: FontStyle.italic),
        del: bodyStyle.copyWith(
          decoration: TextDecoration.lineThrough,
          color: c.textMuted,
        ),
        h1: AppTypography.display(
          color: c.text,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
        h2: AppTypography.display(
          color: c.text,
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
        h3: AppTypography.display(
          color: c.text,
          fontSize: 15,
          fontWeight: FontWeight.bold,
        ),
        h4: bodyStyle.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
        h5: bodyStyle.copyWith(fontWeight: FontWeight.w700),
        h6: bodyStyle.copyWith(
          color: c.textMuted,
          fontWeight: FontWeight.w700,
        ),
        code: TextStyle(
          fontFamily: 'monospace',
          fontSize: 12.5,
          color: c.text,
          backgroundColor: c.surfaceRaised,
        ),
        codeblockDecoration: BoxDecoration(
          color: c.surfaceRaised,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: c.border),
        ),
        codeblockPadding: const EdgeInsets.all(10),
        blockquote: bodyStyle.copyWith(color: c.textMuted),
        blockquoteDecoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: c.accent.withValues(alpha: 0.7),
              width: 3,
            ),
          ),
        ),
        blockquotePadding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
        listBullet: bodyStyle.copyWith(color: c.textMuted),
        horizontalRuleDecoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.border, width: 1)),
        ),
        tableBorder: TableBorder.all(color: c.border, width: 1),
        tableHead: bodyStyle.copyWith(fontWeight: FontWeight.w700),
        tableBody: bodyStyle,
        checkbox: TextStyle(color: c.accent),
      ),
    );
  }
}

/// Draws lists and quotes as usual up to [SeriesNoteMarkdown.maxNesting] levels. One that goes
/// deeper becomes a single text.
class _NestingLimit extends MarkdownElementBuilder {
  _NestingLimit(this._style, {required this.selectable});

  static const _inline = {'a', 'code', 'del', 'em', 'img', 'input', 'strong', 'sup'};

  final TextStyle _style;
  final bool selectable;
  int _level = 0;
  String? _flattened;

  @override
  void visitElementBefore(element) {
    _level++;
    // Footnotes can sit directly in each other, with one list around them all.
    var footnotes = -1;
    var items = [element];
    while (items.isNotEmpty) {
      footnotes++;
      items = [
        for (final item in items)
          for (final node in item.children ?? const [])
            if (_ifSameType(element, node) case final inner?
                when inner.tag == 'li')
              inner,
      ];
    }
    final levels = max(_level, _level - 1 + footnotes);
    if (levels <= SeriesNoteMarkdown.maxNesting) return;

    // A loop, since `textContent` calls itself once a level and can run out of stack.
    final text = StringBuffer();
    var atLineStart = true;
    void write(String part) {
      if (part.isEmpty) return;
      text.write(part);
      atLineStart = part.endsWith('\n');
    }

    final rest = [...?element.children?.reversed];
    while (rest.isNotEmpty) {
      final node = rest.removeLast();
      final inner = _ifSameType(element, node);
      if (inner == null) {
        write(node.textContent);
        continue;
      }
      if (!atLineStart && !_inline.contains(inner.tag)) write('\n');
      if (inner.tag == 'img') write(inner.attributes['alt'] ?? '');
      rest.addAll(inner.children?.reversed ?? const []);
    }
    _flattened = '$text';
    element.children?.clear();
  }

  /// Without this, HTML directly in a quote would disappear.
  @override
  Widget visitText(text, TextStyle? preferredStyle) =>
      Text.rich(TextSpan(text: text.text, style: preferredStyle));

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    _level--;
    final text = _flattened;
    if (text == null) return null;
    _flattened = null;
    return selectable
        ? SelectableText(text, style: _style)
        : Text(text, style: _style);
  }

  /// Stands in for `is Element`: the package that declares it is not a direct dependency.
  static T? _ifSameType<T extends Object>(T like, Object other) =>
      other is T ? other : null;
}
