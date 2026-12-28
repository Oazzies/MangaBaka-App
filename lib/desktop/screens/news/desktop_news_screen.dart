import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/navigation/external_links.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/shell/desktop_shell.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_cover_card.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/desktop/widgets/series_hover_preview.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/news/controllers/news_feed_controller.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/news/services/news_service.dart';
import 'package:mangabaka_app/features/news/widgets/news_card.dart';
import 'package:mangabaka_app/features/news/widgets/news_cover.dart';
import 'package:mangabaka_app/features/news/widgets/news_days_sliver.dart';
import 'package:mangabaka_app/features/news/widgets/news_feed_footer.dart';
import 'package:mangabaka_app/features/news/widgets/news_filter_bar.dart';
import 'package:mangabaka_app/features/news/widgets/news_series_drawer.dart';
import 'package:mangabaka_app/features/news/widgets/news_skeleton.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';

part 'desktop_news_aside_part.dart';
part 'desktop_news_cards_part.dart';

class DesktopNewsScreen extends StatefulWidget {
  static final GlobalKey<DesktopNewsScreenState> stateKey =
      GlobalKey<DesktopNewsScreenState>();

  const DesktopNewsScreen({super.key});

  @override
  State<DesktopNewsScreen> createState() => DesktopNewsScreenState();
}

class DesktopNewsScreenState extends State<DesktopNewsScreen>
    implements DesktopRefreshable {
  static const double _asideWidth = 320;
  static const double _asideMinWidth = 1100;

  static const double _minColumnWidth = 340;
  static const double _gap = 14;

  late final NewsFeedController _newsFeed;
  final ScrollController _scroll = ScrollController();
  late final SeriesPrefetch _prefetch = getIt<SeriesService>().prefetchSeries;
  (NewsKind?, bool) _shown = (null, false);

  @override
  void initState() {
    super.initState();
    _newsFeed = NewsFeedController(
      service: getIt<NewsService>(),
      library: getIt<LibraryService>(),
    )..addListener(_onFeedChanged);
    _scroll.addListener(_onScroll);
    _newsFeed.start();
  }

  @override
  void dispose() {
    _newsFeed
      ..removeListener(_onFeedChanged)
      ..dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onFeedChanged() {
    if (!mounted) return;
    final shown = (_newsFeed.kind, _newsFeed.onlyLibrary);
    if (shown != _shown) {
      _shown = shown;
      if (_scroll.hasClients) _scroll.jumpTo(0);
    }
    // A page that does not fill the window leaves nothing to scroll for the next one, and
    // placeholders fill it with nothing to scroll to.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && (_newsFeed.pending || _isNearEnd)) _newsFeed.fill();
    });
  }

  @override
  Future<void> refresh() => _newsFeed.refresh();

  bool get _isNearEnd =>
      _scroll.hasClients && _scroll.position.extentAfter <= 600;

  void _onScroll() {
    if (_isNearEnd) _newsFeed.fill();
  }

  /// Keyed by title: editions of one work are separate series, but repeating a name reads as a bug.
  List<(Series, int)> _mentioned() {
    final counts = <String, (Series, int)>{};
    for (final n in _newsFeed.unfiltered) {
      final seen = <String>{};
      for (final s in n.series) {
        final key = s.title.trim().toLowerCase();
        if (!seen.add(key)) continue;
        final prev = counts[key];
        counts[key] = (prev?.$1 ?? s, (prev?.$2 ?? 0) + 1);
      }
    }
    final list = counts.values.toList()..sort((a, b) => b.$2.compareTo(a.$2));
    return list.take(12).toList();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        LocalizationService(),
        SettingsManager(),
        _newsFeed,
      ]),
      builder: (context, _) {
        final l10n = LocalizationService();
        return DerivedLayoutBuilder<bool>(
          derive: (constraints) => constraints.maxWidth >= _asideMinWidth,
          builder: (context, showAside) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _feed(l10n, showAside: showAside)),
                if (showAside)
                  Container(
                    width: _asideWidth,
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(color: context.colors.border),
                      ),
                    ),
                    child: _NewsAsidePanel(mentioned: _mentioned()),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _feed(LocalizationService l10n, {required bool showAside}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      DesktopPageHeader(
        title: l10n.translate('news'),
        // With the aside shown, the window controls float over it, not over this header.
        reserveWindowControls: !showAside,
        actions: [
          DesktopIconButton(
            icon: Icons.refresh_rounded,
            filled: true,
            tooltip: '${l10n.translate('refresh')}  (Ctrl+R)',
            onPressed: refresh,
          ),
        ],
      ),
      Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: DesktopTokens.pagePadding,
        ),
        child: Row(
          children: [
            Flexible(
              child: DesktopSegmented<NewsKind?>(
                value: _newsFeed.kind,
                segments: [
                  for (final kind in newsKinds)
                    (kind, newsKindLabel(kind), null),
                ],
                onChanged: _newsFeed.setKind,
              ),
            ),
            const SizedBox(width: 12),
            MergeSemantics(
              child: Semantics(
                toggled: _newsFeed.onlyLibrary,
                child: DesktopPillButton(
                  label: l10n.translate('upcoming_from_library'),
                  icon: Icons.bookmark_rounded,
                  primary: _newsFeed.onlyLibrary,
                  onPressed: () =>
                      _newsFeed.setOnlyLibrary(!_newsFeed.onlyLibrary),
                ),
              ),
            ),
          ],
        ),
      ),
      SizedBox(
        height: 10,
        child: Center(
          child: _newsFeed.switching
              ? LinearProgressIndicator(
                  minHeight: 2,
                  color: context.colors.accent,
                  backgroundColor: Colors.transparent,
                )
              : null,
        ),
      ),
      Expanded(
        child: DerivedLayoutBuilder<int>(
          derive: (constraints) =>
              ((constraints.maxWidth - DesktopTokens.pagePadding * 2) /
                      _minColumnWidth)
                  .floor()
                  .clamp(1, 3),
          builder: (context, columns) => CustomScrollView(
            controller: _scroll,
            slivers: [
              if (_newsFeed.items.isEmpty && !_newsFeed.waiting)
                SliverToBoxAdapter(child: _empty(l10n))
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: DesktopTokens.pagePadding,
                  ),
                  sliver: _articles(columns),
                ),
              SliverToBoxAdapter(child: NewsFeedFooter(feed: _newsFeed)),
              const SliverToBoxAdapter(child: SizedBox(height: 40)),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _articles(int columns) => _newsFeed.waiting
      ? NewsSkeletonSliver(columns: columns, gap: _gap)
      : NewsDaysSliver(
          key: ValueKey(_newsFeed.shownFilter),
          days: _newsFeed.days,
          columns: columns,
          gap: _gap,
          cardBuilder: (news, _) =>
              _NewsCard(news: news, feed: _newsFeed, prefetch: _prefetch),
        );

  Widget _empty(LocalizationService l10n) => Padding(
    padding: const EdgeInsets.only(top: 96, bottom: 16),
    child: DesktopEmptyState(
      icon: Icons.newspaper_rounded,
      message: newsEmptyMessage(_newsFeed),
      action: _newsFeed.errorKey == null
          ? null
          : DesktopPillButton(
              label: l10n.translate('retry'),
              icon: Icons.refresh_rounded,
              onPressed: _newsFeed.retry,
            ),
    ),
  );
}
