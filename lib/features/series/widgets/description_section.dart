import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/markdown_utils.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';

class DescriptionSection extends StatefulWidget {
  final String description;

  final bool expandIfFits;

  const DescriptionSection({
    super.key,
    required this.description,
    this.expandIfFits = false,
  });

  @override
  State<DescriptionSection> createState() => _DescriptionSectionState();
}

class _DescriptionSectionState extends State<DescriptionSection> {
  bool expanded = false;
  final List<GestureRecognizer> _recognizers = [];
  final GlobalKey _key = GlobalKey();
  bool _fitChecked = false;

  /// Bumped to remount the size animation so the automatic expansion does not animate.
  int _epoch = 0;

  List<InlineSpan> _spans = const [];
  String? _spansText;
  ThemeData? _spansTheme;

  /// Parsing is the costly part of a rebuild, and expanding or a parent rebuild changes neither input.
  List<InlineSpan> _cachedSpans(BuildContext context) {
    final theme = Theme.of(context);
    if (_spansText == widget.description && identical(_spansTheme, theme)) {
      return _spans;
    }
    _clearRecognizers();
    _spansText = widget.description;
    _spansTheme = theme;
    return _spans = MarkdownUtils.buildTextSpans(
      text: widget.description,
      context: context,
      registerRecognizer: _recognizers.add,
    );
  }

  void _expandIfItFits() {
    if (!widget.expandIfFits || _fitChecked) return;
    _fitChecked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || expanded) return;
      final box = _key.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      final spans = _cachedSpans(context);
      final painter = TextPainter(
        text: TextSpan(
          style: DefaultTextStyle.of(context).style,
          children: spans,
        ),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: box.size.width);
      final top = box.localToGlobal(Offset.zero).dy;
      final bottom = top + painter.height + 16;
      painter.dispose();
      if (bottom <= MediaQuery.sizeOf(context).height - 24) {
        setState(() {
          expanded = true;
          _epoch++;
        });
      }
    });
  }

  void _clearRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _clearRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _expandIfItFits();

    final isLong =
        widget.description
                .trim()
                .split('\n')
                .expand((l) => l.split(' '))
                .length >
            40 ||
        widget.description.length > 400;

    final spans = _cachedSpans(context);

    return Column(
      key: _key,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSize(
          key: ValueKey(_epoch),
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          alignment: Alignment.topCenter,
          child: Stack(
            children: [
              SelectionArea(
                child: Text.rich(
                  TextSpan(children: spans),
                  maxLines: expanded ? null : 6,
                  overflow: expanded
                      ? TextOverflow.visible
                      : TextOverflow.ellipsis,
                ),
              ),
              if (isLong && !expanded)
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          context.colors.background.withValues(alpha: 0),
                          context.colors.background.withValues(alpha: 0.8),
                          context.colors.background,
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (isLong || widget.description.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              children: [
                if (isLong)
                  Expanded(
                    child: Center(
                      child: InkWell(
                        onTap: () => setState(() {
                          expanded = !expanded;
                        }),
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 10.0,
                            horizontal: 16.0,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                expanded
                                    ? LocalizationService().translate(
                                        'show_less',
                                      )
                                    : LocalizationService().translate(
                                        'show_more',
                                      ),
                                style: AppTypography.sans(
                                  color: context.colors.accent,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                expanded
                                    ? Icons.keyboard_arrow_up_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                size: 20,
                                color: context.colors.accent,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                WidgetUtils.tooltip(
                  message: LocalizationService().translate('copy_description'),
                  child: IconButton(
                    icon: const Icon(Icons.copy_rounded, size: 20),
                    padding: const EdgeInsets.all(8),
                    color: context.colors.textMuted,
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(
                          text: MarkdownUtils.normalizeDescription(
                            widget.description,
                          ),
                        ),
                      );
                      AppSnackBar.show(
                        context,
                        LocalizationService().translate('description_copied'),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
