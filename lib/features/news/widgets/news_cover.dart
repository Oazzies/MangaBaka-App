import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_cover.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

/// As wide as its slot, with the series' name under it when [named].
class NewsCover extends StatelessWidget {
  final Series series;
  final bool inLibrary;
  final bool named;
  final VoidCallback onTap;

  const NewsCover({
    super.key,
    required this.series,
    required this.inLibrary,
    required this.onTap,
    this.named = false,
  });

  static const double _decodeWidth = 100;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final title = series.getDisplayTitle(
      SettingsManager().defaultTitleLanguage,
    );
    return Semantics(
      button: true,
      label: title,
      excludeSemantics: true,
      onTap: onTap,
      child: MbTappable(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            NewsLibraryMark(
              show: inLibrary,
              child: AspectRatio(
                aspectRatio: 2 / 3,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: ColoredBox(
                    color: c.surfaceRaised,
                    child: WidgetUtils.networkImage(
                      url: series.coverUrl,
                      memCacheWidth: WidgetUtils.decodeWidth(
                        context,
                        _decodeWidth,
                      ),
                      blurred: WidgetUtils.isRatingBlurred(
                        series.contentRating,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (named) ...[
              const SizedBox(height: 6),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.sans(
                  color: c.textMuted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  height: 1.25,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The calendar's bookmark, over the corner of [child].
class NewsLibraryMark extends StatelessWidget {
  final bool show;
  final double inset;
  final Widget child;

  const NewsLibraryMark({
    super.key,
    required this.show,
    required this.child,
    this.inset = 4,
  });

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      child,
      if (show)
        Positioned(
          top: inset,
          right: inset,
          child: const UpcomingLibraryMark(),
        ),
    ],
  );
}

/// Equal slots side by side, filled from the left.
class NewsCoverRow extends StatelessWidget {
  final int slots;
  final List<Widget> children;

  const NewsCoverRow({super.key, required this.slots, required this.children});

  static const double gap = 8;

  static int slotsFor(double width, {required double minWidth}) =>
      ((width + gap) / (minWidth + gap)).floor().clamp(1, 12);

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < slots; i++) ...[
        if (i > 0) const SizedBox(width: gap),
        Expanded(
          child: i < children.length ? children[i] : const SizedBox.shrink(),
        ),
      ],
    ],
  );
}
