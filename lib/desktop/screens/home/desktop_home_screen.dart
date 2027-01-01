import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/network/backend_health_service.dart';
import 'package:mangabaka_app/core/network/retry_on_recovery.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/home/desktop_home_extra_rails.dart';
import 'package:mangabaka_app/desktop/screens/home/desktop_home_widgets.dart';
import 'package:mangabaka_app/desktop/screens/home/desktop_trending_board.dart';
import 'package:mangabaka_app/desktop/screens/home/desktop_upcoming_rail.dart';
import 'package:mangabaka_app/desktop/shell/desktop_shell.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/home/controllers/home_feed_controller.dart';
import 'package:mangabaka_app/features/home/models/home_layout.dart';
import 'package:mangabaka_app/features/home/screens/home_navigation.dart';
import 'package:mangabaka_app/features/home/screens/upcoming_works_screen.dart';
import 'package:mangabaka_app/features/home/services/home_extras_service.dart';
import 'package:mangabaka_app/features/stacks/widgets/home_stacks_rail.dart';
import 'package:mangabaka_app/features/home/widgets/home_empty_state.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/news/services/news_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/publisher/services/publisher_search_service.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_status_controller.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';
import 'package:mangabaka_app/features/stacks/widgets/stacks_grid.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

part 'desktop_home_rails_part.dart';

class DesktopHomeScreen extends StatefulWidget {
  static final GlobalKey<DesktopHomeScreenState> stateKey =
      GlobalKey<DesktopHomeScreenState>();

  const DesktopHomeScreen({super.key});

  @override
  State<DesktopHomeScreen> createState() => DesktopHomeScreenState();
}

class DesktopHomeScreenState extends State<DesktopHomeScreen>
    implements DesktopRefreshable {
  late final HomeFeedController _feed;
  late final HomeNavigation _go = HomeNavigation(context, _feed);
  final ValueNotifier<DesktopUpcomingView> _upcomingView = ValueNotifier(
    const DesktopUpcomingView(),
  );

  /// Only used when the window is too narrow to dock the rail beside the feed.
  bool _upcomingOpen = false;

  /// Built the first time it opens, so a closed sidebar costs no widgets.
  bool _upcomingBuilt = false;

  @override
  void initState() {
    super.initState();
    final auth = getIt<ProfileAuthService>();
    final library = getIt<LibraryService>();
    _feed = HomeFeedController(
      auth: auth,
      library: library,
      onStacksShown: getIt<StackStatusController>().request,
      extras: HomeExtrasService(
        auth: auth,
        library: library,
        series: getIt<SeriesService>(),
        news: getIt<NewsService>(),
        stacks: getIt<StackService>(),
        publishers: getIt<PublisherSearchService>(),
      ),
    )..start();
  }

  @override
  void dispose() {
    _feed.dispose();
    _upcomingView.dispose();
    super.dispose();
  }

  @override
  Future<void> refresh() => _feed.refresh();

  static const double _railMinWidth = 1100;
  static const double _railWidth = 320;

  @override
  Widget build(BuildContext context) {
    return RetryOnRecovery(
      status: getIt<BackendHealthService>().status,
      retry: _feed.retryFailed,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          LocalizationService(),
          SettingsManager(),
          _feed,
        ]),
        builder: (context, _) {
          final l10n = LocalizationService();
          final upcoming = HomeLayout.stored().shows(HomeSection.upcoming);

          return DerivedLayoutBuilder<bool>(
            derive: (constraints) =>
                upcoming && constraints.maxWidth >= _railMinWidth,
            // The feed keeps one tree position either side of the breakpoint, so
            // crossing it never rebuilds the rails or loses the scroll offset.
            builder: (context, showRail) => Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DesktopPageHeader(
                        title: l10n.translate('home'),
                        // With the rail shown, the window controls float over it, not over this header.
                        reserveWindowControls: !showRail,
                        actions: [
                          if (upcoming && !showRail)
                            DesktopIconButton(
                              icon: Icons.event_note_rounded,
                              filled: _upcomingOpen,
                              tooltip: l10n.translate('upcoming_releases'),
                              onPressed: () => setState(() {
                                _upcomingOpen = !_upcomingOpen;
                                _upcomingBuilt = true;
                              }),
                            ),
                          DesktopIconButton(
                            icon: Icons.tune_rounded,
                            filled: true,
                            tooltip: l10n.translate('home_customize'),
                            onPressed: _go.customize,
                          ),
                          DesktopIconButton(
                            icon: Icons.refresh_rounded,
                            filled: true,
                            tooltip: '${l10n.translate('refresh')}  (Ctrl+R)',
                            onPressed: refresh,
                          ),
                        ],
                      ),
                      Expanded(
                        child: _withUpcomingOverlay(
                          _feedList(),
                          docked: showRail || !upcoming,
                        ),
                      ),
                    ],
                  ),
                ),
                if (showRail)
                  Container(
                    width: _railWidth,
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(color: context.colors.border),
                      ),
                    ),
                    child: _upcomingRail(),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _feedList() {
    final visible = HomeLayout.stored().visible;
    return ListView(
      padding: const EdgeInsets.only(bottom: 48),
      children: [
        if (!visible.any(_feed.isAvailable))
          HomeEmptyState(onCustomize: _go.customize),
        for (final section in visible) ..._section(section),
      ],
    );
  }
}
