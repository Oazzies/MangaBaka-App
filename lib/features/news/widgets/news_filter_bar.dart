import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/features/news/controllers/news_feed_controller.dart';
import 'package:mangabaka_app/features/news/models/news.dart';

/// Null is every kind.
const List<NewsKind?> newsKinds = [null, ...NewsKind.values];

String newsKindLabel(NewsKind? kind) =>
    LocalizationService().translate(switch (kind) {
      null => 'all',
      NewsKind.news => 'news',
      NewsKind.review => 'news_reviews',
      NewsKind.releases => 'news_releases',
    });

/// Only the library's news, or one kind of it, above a line that runs while another kind loads.
/// The library comes first, because the last pill does not fit beside the others on most phones.
class NewsFilterBar extends StatelessWidget {
  final NewsFeedController feed;

  const NewsFilterBar({super.key, required this.feed});

  /// A pill cut off by the edge comes into view when picked.
  void _pick(BuildContext pill, NewsKind? kind) {
    Scrollable.of(pill).position.ensureVisible(
      pill.findRenderObject()!,
      alignment: 0.5,
      duration: AppMotion.base,
      curve: AppMotion.emphasized,
    );
    feed.setKind(kind);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 6),
      _pills(context),
      SizedBox(
        height: 8,
        child: Center(
          child: feed.switching
              ? LinearProgressIndicator(
                  minHeight: 2,
                  color: context.colors.accent,
                  backgroundColor: Colors.transparent,
                )
              : null,
        ),
      ),
    ],
  );

  Widget _pills(BuildContext context) => MbPillStrip(
    pills: [
      MbPill(
        label: LocalizationService().translate('upcoming_from_library'),
        icon: Icons.bookmark_rounded,
        selected: feed.onlyLibrary,
        onTap: () => feed.setOnlyLibrary(!feed.onlyLibrary),
      ),
      SizedBox(
        height: 20,
        child: VerticalDivider(width: 1, color: context.colors.border),
      ),
      for (final kind in newsKinds)
        Builder(
          builder: (pill) => MbPill(
            label: newsKindLabel(kind),
            selected: feed.kind == kind,
            onTap: () => _pick(pill, kind),
          ),
        ),
    ],
  );
}
