import 'dart:async';
import 'dart:io';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/features/stacks/screens/my_stacks_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stack_detail_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stacks_hub_screen.dart';
import 'package:mangabaka_app/features/stacks/screens/stacks_list_screen.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/library/desktop_library_screen.dart';
import 'package:mangabaka_app/desktop/shell/desktop_shell.dart';
import 'package:mangabaka_app/features/browse/screens/mix_screen.dart';
import 'package:mangabaka_app/features/browse/utils/browse_navigation.dart';
import 'package:mangabaka_app/features/deeplinks/deep_link_registrar.dart';
import 'package:mangabaka_app/features/deeplinks/deep_link_target.dart';
import 'package:mangabaka_app/features/deeplinks/services/share_intent_channel.dart';
import 'package:mangabaka_app/features/deeplinks/services/shared_text_route.dart';
import 'package:mangabaka_app/features/home/screens/discovery_queue_screen.dart';
import 'package:mangabaka_app/features/lists/screens/library_lists_screen.dart';
import 'package:mangabaka_app/features/navigation/models/nav_destinations.dart';
import 'package:mangabaka_app/features/navigation/screens/main_screen.dart';
import 'package:mangabaka_app/features/profile/screens/statistics_screen.dart';
import 'package:mangabaka_app/features/publisher/screens/publisher_detail_screen.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/features/source_lookup/models/source_link.dart';
import 'package:mangabaka_app/features/source_lookup/models/source_lookup_exception.dart';
import 'package:mangabaka_app/features/source_lookup/services/source_lookup_service.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

/// Schemes: AndroidManifest.xml and both Info.plists; Windows and Linux register at init.
/// Only Android claims https://mangabaka.org links, once the site serves assetlinks.json.
class DeepLinkService {
  static final _logger = LoggingService.logger;
  static const _scheme = 'mangabaka';

  static const _readyPoll = Duration(milliseconds: 500);
  static const _readyAttempts = 60;

  static String get subtextKey =>
      Platform.isAndroid ? 'open_links_subtext' : 'open_links_subtext_scheme';

  final AppLinks _appLinks = AppLinks();
  final SourceLookupService _sourceLookup;
  final ShareIntentChannel _share;
  StreamSubscription<Uri>? _sub;
  Timer? _readyTimer;

  DeepLinkService({
    required SourceLookupService sourceLookup,
    ShareIntentChannel? shareChannel,
  }) : _sourceLookup = sourceLookup,
       _share = shareChannel ?? ShareIntentChannel();

  Future<void> init() async {
    if (Platform.isWindows) await DeepLinkRegistrar.registerWindows(_scheme);
    if (Platform.isLinux) await DeepLinkRegistrar.registerLinux(_scheme);

    try {
      final initial = await _appLinks.getInitialLink();
      if (initial != null) _handle(initial);
    } catch (e) {
      _logger.warning('DeepLinkService: failed to read initial link: $e');
    }

    _sub = _appLinks.uriLinkStream.listen(
      _handle,
      onError: (e) => _logger.warning('DeepLinkService: link stream error: $e'),
    );

    if (Platform.isAndroid) await initShares();
  }

  /// Runs inside bootstrap: a failure here would keep the app on its splash screen.
  @visibleForTesting
  Future<void> initShares() async {
    try {
      _share.listen(handleSharedText);
      final shared = await _share.takeInitialShare();
      if (shared != null) handleSharedText(shared);
    } catch (e, st) {
      _logger.warning('DeepLinkService: launch share dropped', e, st);
    }
  }

  /// A share is an explicit request to this app, so the open-links toggle does not apply.
  void handleSharedText(String text) {
    final SharedTextRoute route;
    try {
      route = SharedTextRoute.of(text);
    } catch (e, st) {
      _logger.warning('DeepLinkService: shared text unreadable', e, st);
      return;
    }
    _logger.info('DeepLinkService: handling share as ${route.runtimeType}');
    switch (route) {
      case SharedDeepLink(:final target):
        _whenReady((ctx) => _open(ctx, target));
      case SharedSourceLink(:final link):
        _whenReady((_) => _openSourceLink(link));
      case SharedNothing():
        _whenReady((ctx) => _showError(ctx, 'share_no_link'));
    }
  }

  void dispose() {
    _share.dispose();
    _sub?.cancel();
    _sub = null;
    _readyTimer?.cancel();
    _readyTimer = null;
  }

  void _handle(Uri uri) {
    // Query strings can carry an OAuth code or state; the path is enough to debug with.
    final shown = '${uri.scheme}://${uri.host}${uri.path}';
    // The OAuth redirect arrives on the same stream; the sign-in flow owns it.
    if (!DeepLinkTarget.isOurs(uri)) {
      _logger.fine('DeepLinkService: ignoring ${uri.scheme} link');
      return;
    }
    if (!SettingsManager().openLinksInApp) {
      _logger.fine('DeepLinkService: ignoring link (toggle off): $shown');
      return;
    }
    _logger.info('DeepLinkService: handling link: $shown');

    final target = DeepLinkTarget.parse(uri);
    if (target == null) {
      _logger.fine('DeepLinkService: no handler for link: $shown');
      _whenReady(
        (ctx) => AppSnackBar.show(
          ctx,
          LocalizationService().translate('deep_link_unsupported'),
          isError: true,
        ),
      );
      return;
    }
    _whenReady((ctx) => _open(ctx, target));
  }

  bool get _shellReady =>
      MainScreen.mainScreenKey.currentState != null ||
      DesktopShell.current != null;

  /// Cold-start links arrive before the shell exists, though the navigator does.
  void _whenReady(void Function(BuildContext context) action) {
    var attempts = 0;
    void attempt() {
      final context = AppConstants.navigatorKey.currentContext;
      if (context != null && context.mounted && _shellReady) {
        _readyTimer = null;
        action(context);
        return;
      }
      if (++attempts >= _readyAttempts) {
        _readyTimer = null;
        _logger.warning(
          'DeepLinkService: app never became ready; link dropped',
        );
        return;
      }
      _readyTimer = Timer(_readyPoll, attempt);
    }

    _readyTimer?.cancel(); // a newer link replaces one still waiting
    attempt();
  }

  void _open(BuildContext context, DeepLinkTarget target) {
    switch (target) {
      case SeriesTarget(:final id):
        _openSeries(id);
      case PublisherTarget(:final id):
        PublisherDetailScreen.open(context, id: id);
      case PublisherListTarget():
        BrowseNavigation.showPublishers(context);
      case TabTarget(:final index):
        Navigator.of(context).popUntil((route) => route.isFirst);
        MainScreen.setTabIndex(index);
      case SearchTarget(:final query, :final filters):
        BrowseNavigation.search(context, query, filters);
      case DiscoverTarget():
        Navigator.of(
          context,
        ).push(AppTransitions.slideRight(const DiscoveryQueueScreen()));
      case MixTarget():
        Navigator.of(
          context,
        ).push(AppTransitions.slideRight(const MixScreen()));
      case StatsTarget():
        Navigator.of(
          context,
        ).push(AppTransitions.slideRight(const StatisticsScreen()));
      case StackHubTarget():
        StacksHubScreen.open(context);
      case StackListTarget():
        StacksListScreen.open(context, const StacksListSource.newest());
      case StackTarget(:final id):
        StackDetailScreen.open(context, id: id);
      case MyStacksTarget():
        MyStacksScreen.open(context);
      case MyListsTarget():
        _openLists(context);
    }
  }

  /// On desktop, lists live in the library page; elsewhere they are their own screen.
  void _openLists(BuildContext context) {
    if (!DesktopLayout.isActive(context)) {
      LibraryListsScreen.open(context);
      return;
    }
    Navigator.of(context).popUntil((route) => route.isFirst);
    MainScreen.setTabIndex(NavTabs.library);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => DesktopLibraryScreen.stateKey.currentState?.openLists(),
    );
  }

  Future<void> _openSeries(String seriesId) async {
    _logger.info('DeepLinkService: opening series $seriesId');
    final context = AppConstants.navigatorKey.currentContext;
    if (context == null || !context.mounted) {
      _logger.warning('DeepLinkService: no context available for navigation');
      return;
    }

    try {
      final series = await getIt<SeriesService>().fetchSeries(seriesId);
      if (!context.mounted) return;
      _pushSeries(context, series);
    } catch (e) {
      _logger.warning('DeepLinkService: failed to open series $seriesId: $e');
      final ctx = AppConstants.navigatorKey.currentContext;
      if (ctx != null && ctx.mounted) {
        AppSnackBar.show(
          ctx,
          LocalizationService().translate('deep_link_failed'),
          isError: true,
        );
      }
    }
  }

  Future<void> _openSourceLink(SourceLink link) async {
    _logger.info('DeepLinkService: resolving shared $link');
    try {
      final series = await _sourceLookup.resolve(link);
      final context = AppConstants.navigatorKey.currentContext;
      if (context == null || !context.mounted) return;
      _pushSeries(context, series);
    } catch (e) {
      _logger.info('DeepLinkService: shared $link did not open: $e');
      final context = AppConstants.navigatorKey.currentContext;
      if (context == null || !context.mounted) return;
      _showError(
        context,
        e is SourceLookupException
            ? e.failure.messageKey
            : ErrorMessages.keyFor(e),
      );
    }
  }

  void _pushSeries(BuildContext context, Series series) {
    Navigator.of(
      context,
      rootNavigator: true,
    ).push(AppTransitions.slideUp(SeriesDetailScreen(series: series)));
  }

  void _showError(BuildContext context, String key) => AppSnackBar.show(
    context,
    LocalizationService().translate(key),
    isError: true,
  );
}
