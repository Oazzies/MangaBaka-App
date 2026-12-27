import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/core/widgets/design/mb_badge.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/news/widgets/news_cover.dart';
import 'package:mangabaka_app/features/series/models/series.dart';

/// What is on a news card, in the look of Home's: beside the cover of its series, or above a row of
/// covers when it is about several. The phone and desktop screens each draw their own surface.
class NewsCard extends StatelessWidget {
  final News news;
  final bool Function(String seriesId) inLibrary;

  /// False on a feed of one kind, where every card would say the same.
  final bool showKind;

  final Widget Function(Series series, {required bool alone}) coverBuilder;

  /// Stands in for the last [hidden] series.
  final Widget Function(List<Series> all, int hidden) moreBuilder;

  const NewsCard({
    super.key,
    required this.news,
    required this.inLibrary,
    required this.showKind,
    required this.coverBuilder,
    required this.moreBuilder,
  });

  static const double _coverWidth = 72;
  static const double _minSlot = 64;

  @override
  Widget build(BuildContext context) =>
      news.series.length > 1 ? _aboveCovers() : _besideCover();

  Widget _besideCover() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final series in news.series) ...[
        SizedBox(width: _coverWidth, child: coverBuilder(series, alone: true)),
        const SizedBox(width: 12),
      ],
      Expanded(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: news.series.isEmpty ? 0 : _coverWidth * 1.5,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _NewsTitle(news.title),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _NewsSource(news: news, showKind: showKind),
              ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _aboveCovers() {
    final all = [
      ...news.series.where((s) => inLibrary(s.id)),
      ...news.series.where((s) => !inLibrary(s.id)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _NewsTitle(news.title),
        const SizedBox(height: 10),
        DerivedLayoutBuilder<int>(
          derive: (constraints) =>
              NewsCoverRow.slotsFor(constraints.maxWidth, minWidth: _minSlot),
          builder: (context, slots) {
            final shown = all.length <= slots ? all.length : slots - 1;
            return NewsCoverRow(
              slots: slots,
              children: [
                for (final series in all.take(shown))
                  coverBuilder(series, alone: false),
                if (shown < all.length) moreBuilder(all, all.length - shown),
              ],
            );
          },
        ),
        const SizedBox(height: 10),
        _NewsSource(news: news, showKind: showKind),
      ],
    );
  }
}

class _NewsTitle extends StatelessWidget {
  final String title;

  const _NewsTitle(this.title);

  @override
  Widget build(BuildContext context) => Text(
    title,
    maxLines: 5,
    overflow: TextOverflow.ellipsis,
    style: AppTypography.sans(
      color: context.colors.text,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.3,
    ),
  );
}

class _NewsSource extends StatelessWidget {
  final News news;
  final bool showKind;

  const _NewsSource({required this.news, required this.showKind});

  @override
  Widget build(BuildContext context) {
    final kind = switch (news.kind) {
      NewsKind.news => null,
      NewsKind.review => 'news_review',
      NewsKind.releases => 'news_releases',
    };
    return Row(
      children: [
        if (showKind && kind != null) ...[
          MbBadge(label: LocalizationService().translate(kind)),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
            [news.source, news.author].where((s) => s.isNotEmpty).join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.sans(
              color: context.colors.textMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

/// The size of a cover, with how many series it stands for.
class NewsMoreTile extends StatelessWidget {
  final int count;

  const NewsMoreTile({super.key, required this.count});

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 2 / 3,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.surfaceRaised,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        child: Text(
          '+$count',
          style: AppTypography.display(
            color: context.colors.text,
            fontSize: 16,
          ),
        ),
      ),
    ),
  );
}
