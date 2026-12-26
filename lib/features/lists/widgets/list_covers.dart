import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_cover.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';

/// The first covers of a list, fanned out like a hand of cards.
class ListCovers extends StatelessWidget {
  static const int _shown = 3;
  static const double _cover = 44;
  static const double _step = 14;
  static const double width = _cover + _step * (_shown - 1);
  static const double height = _cover * 1.5;

  final List<LibraryEntry> entries;
  final IconData emptyIcon;

  const ListCovers({
    super.key,
    required this.entries,
    this.emptyIcon = Icons.format_list_bulleted_rounded,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final covers = [
      for (final e in entries)
        if (e.series.coverUrl.isNotEmpty) e.series,
    ].take(_shown).toList();
    final decode = WidgetUtils.decodeWidth(context, _cover);
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          for (var i = _shown - 1; i >= 0; i--)
            Positioned(
              left: _step * i,
              top: 3.0 * i,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: c.background, width: 1.5),
                ),
                child: i < covers.length
                    ? MbCover(
                        key: ValueKey(covers[i].id),
                        url: covers[i].coverUrl,
                        width: _cover - 3,
                        height: height - 3 - 6.0 * i,
                        radius: 7,
                        memCacheWidth: decode,
                        blurred: WidgetUtils.isRatingBlurred(
                          covers[i].contentRating,
                        ),
                      )
                    : Container(
                        width: _cover - 3,
                        height: height - 3 - 6.0 * i,
                        decoration: BoxDecoration(
                          color: Color.lerp(
                            c.surfaceRaised,
                            c.background,
                            i / _shown,
                          ),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: i == 0
                            ? Icon(emptyIcon, size: 18, color: c.textMuted)
                            : null,
                      ),
              ),
            ),
        ],
      ),
    );
  }
}
