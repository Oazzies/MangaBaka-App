import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/shell/desktop_shell.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_cover_card.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/desktop/widgets/series_hover_preview.dart';
import 'package:mangabaka_app/features/browse/widgets/results/load_more_footer.dart';
import 'package:mangabaka_app/features/news/controllers/news_feed_controller.dart';
import 'package:mangabaka_app/features/news/models/news.dart';
import 'package:mangabaka_app/features/news/widgets/news_columns_sliver.dart';
import 'package:mangabaka_app/features/news/services/news_service.dart';
import 'package:mangabaka_app/features/series/services/series_list_deps.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/core/navigation/external_links.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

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

  static const double _minColumnWidth = 380;

  late final NewsFeedController _newsFeed;
  final ScrollController _scroll = ScrollController();

  /// Null shows every source.
  String? _source;

  @override
  void initState() {
    super.initState();
    _newsFeed = NewsFeedController(service: getIt<NewsService>())
      ..addListener(_onFeedChanged);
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

  List<News> get _news => _newsFeed.items;

  void _onFeedChanged() {
    if (!mounted) return;
    setState(() {});
    _checkFillAfterFrame();
  }

  /// A page, or a source filter, that does not fill the window leaves nothing to scroll.
  void _checkFillAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onScroll();
    });
  }

  @override
  Future<void> refresh() => _newsFeed.refresh();

  void _setSource(String? source) {
    setState(() => _source = source);
    _checkFillAfterFrame();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    if (p.pixels >= p.maxScrollExtent - 600) _newsFeed.loadMore();
  }

  List<News> get _visible => _source == null
      ? _news
      : _news.where((n) => n.source == _source).toList();

  /// Keyed by title: editions of one work are separate series, but repeating a name reads as a bug.
  List<(Series, int)> _mentioned() {
    final counts = <String, (Series, int)>{};
    for (final n in _news) {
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
      listenable: Listenable.merge([LocalizationService(), SettingsManager()]),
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

  Widget _feed(LocalizationService l10n, {required bool showAside}) {
    final sources = <String>{for (final n in _news) n.source}
      ..removeWhere((s) => s.isEmpty);
    final visible = _visible;

    return Column(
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
        Expanded(
          child: CustomScrollView(
            controller: _scroll,
            slivers: [
              if (sources.length > 1)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      DesktopTokens.pagePadding,
                      0,
                      DesktopTokens.pagePadding,
                      18,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: DesktopSegmented<String?>(
                        value: _source,
                        segments: [
                          (null, l10n.translate('all_sources'), null),
                          for (final s in sources) (s, s, null),
                        ],
                        onChanged: _setSource,
                      ),
                    ),
                  ),
                ),
              if (visible.isEmpty &&
                  !_newsFeed.refreshing &&
                  !_newsFeed.loadingMore)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: DesktopEmptyState(
                    icon: Icons.newspaper_rounded,
                    message: l10n.translate(
                      _newsFeed.errorKey ?? 'no_results',
                    ),
                    action: _newsFeed.errorKey == null
                        ? null
                        : DesktopPillButton(
                            label: l10n.translate('retry'),
                            icon: Icons.refresh_rounded,
                            onPressed: refresh,
                          ),
                  ),
                )
              else
                _NewsMasonrySliver(
                  visible: visible,
                  minColumnWidth: _minColumnWidth,
                  prefetch: getIt<SeriesService>().prefetchSeries,
                ),
              SliverToBoxAdapter(
                child: LoadMoreFooter(
                  loading:
                      _newsFeed.loadingMore ||
                      (_newsFeed.refreshing && visible.isEmpty),
                  failed: _newsFeed.loadMoreFailed,
                  onRetry: _newsFeed.retryLoadMore,
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 40)),
            ],
          ),
        ),
      ],
    );
  }
}
