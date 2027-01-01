import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/mock_series_data.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/navigation/unsaved_changes.dart';
import 'package:mangabaka_app/core/network/backend_health_banner.dart';
import 'package:mangabaka_app/core/network/backend_health_service.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/widgets/design/mb_nav.dart';
import 'package:mangabaka_app/core/widgets/selector_builder.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/shell/desktop_shell.dart';
import 'package:mangabaka_app/features/browse/screens/browse_screen.dart';
import 'package:mangabaka_app/features/home/screens/home_screen.dart';
import 'package:mangabaka_app/features/library/screens/library_screen.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/library/widgets/sync_progress_overlay.dart';
import 'package:mangabaka_app/features/library/widgets/waiting/edit_notices.dart';
import 'package:mangabaka_app/features/navigation/models/nav_destinations.dart';
import 'package:mangabaka_app/features/navigation/widgets/main_nav_rail.dart';
import 'package:mangabaka_app/features/navigation/widgets/nav_rail_scope.dart';
import 'package:mangabaka_app/features/navigation/widgets/tab_navigator.dart';
import 'package:mangabaka_app/features/news/screens/news_screen.dart';
import 'package:mangabaka_app/features/profile/screens/profile_screen.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

class MainScreen extends StatefulWidget {
  static final GlobalKey<MainScreenState> mainScreenKey =
      GlobalKey<MainScreenState>();

  MainScreen({Key? key}) : super(key: key ?? mainScreenKey);

  static void setTabIndex(int index) {
    final desktop = DesktopShell.current;
    if (desktop != null) {
      desktop.switchTo(index);
      return;
    }
    mainScreenKey.currentState?._openTab(index);
  }

  /// As a tap in the menu: pages with unsaved changes are asked first.
  static void pickTab(int index) {
    final desktop = DesktopShell.current;
    if (desktop != null) {
      desktop.select(index);
      return;
    }
    mainScreenKey.currentState?._onItemTapped(index);
  }

  /// Back for input the system back gesture does not cover, such as Escape.
  static bool popOpenScreen() {
    final navigator =
        mainScreenKey.currentState?._contentNavigatorKey.currentState;
    if (navigator == null || !navigator.canPop()) return false;
    navigator.maybePop();
    return true;
  }

  @override
  State<MainScreen> createState() => MainScreenState();
}

class MainScreenState extends State<MainScreen> {
  static final _logger = LoggingService.logger;

  static const double _tabletWidth = 600;

  late int _selectedIndex;

  /// Cached once so [IndexedStack] never recreates its children.
  late final List<Widget> _pages;

  /// Moves the navigator between layouts, so a rotation keeps the screens opened in a tab.
  final _tabNavigatorKey = GlobalKey();
  final GlobalKey<NavigatorState> _contentNavigatorKey =
      GlobalKey<NavigatorState>();
  late final Widget _syncOverlay;

  /// Rebuilding the nested route on a tab change would drop its pushed stack.
  late final ValueNotifier<int> _selectedIndexNotifier;

  @override
  void initState() {
    super.initState();
    _selectedIndex = SettingsManager().defaultStartPage.index;
    _selectedIndexNotifier = ValueNotifier<int>(_selectedIndex);
    _pages = [
      const HomeScreen(),
      LibraryScreen(key: LibraryScreen.libraryScreenKey),
      _browsePage(),
      const NewsScreen(),
      const ProfileScreen(),
    ];
    _syncOverlay = SyncProgressOverlay(
      libraryService: getIt<LibraryService>(),
      openTab: _selectedIndexNotifier,
    );
    _logger.info('MainScreen initialized with tab index: $_selectedIndex');
    if (_selectedIndex == NavTabs.browse) _autoFocusBrowseSearch();
  }

  bool _precached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precached) return;
    _precached = true;
    // Decoded now: decoding on first paint made the settings preview pop in.
    precacheImage(
      AssetImage(mockSeries222.coverUrl),
      context,
    ).catchError((_) {});
  }

  @override
  void dispose() {
    _selectedIndexNotifier.dispose();
    super.dispose();
  }

  /// ExcludeSemantics on Windows: the web view triggers an accessibility warning.
  Widget _browsePage() {
    final browse = BrowseScreen(key: BrowseScreen.browseScreenKey);
    if (!Platform.isWindows) return browse;
    return ExcludeSemantics(child: browse);
  }

  void _onItemTapped(int index) =>
      UnsavedChanges.askThen(_contentNavigatorKey.currentState, () {
        if (mounted) _openTab(index);
      });

  void _openTab(int index) {
    _contentNavigatorKey.currentState?.popUntil((route) => route.isFirst);
    if (_selectedIndex == index) return;
    _logger.info('Tab switched to: $index');
    setState(() => _selectedIndex = index);
    _selectedIndexNotifier.value = index;
    if (index == NavTabs.browse) _autoFocusBrowseSearch();
  }

  void _autoFocusBrowseSearch() {
    if (!SettingsManager().autoFocusBrowseSearch) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      BrowseScreen.browseScreenKey.currentState?.enterSearchMode();
    });
  }

  @override
  Widget build(BuildContext context) {
    return EditNotices(
      edits: getIt<LibraryService>().waitingEdits,
      child: ListenableBuilder(
        listenable: LocalizationService(),
        builder: (context, _) => SelectorBuilder(
          listenable: SettingsManager(),
          select: () => SettingsManager().landscapeAppBarPosition,
          builder: (context, position) => _layout(context, position),
        ),
      ),
    );
  }

  Widget _layout(BuildContext context, LandscapeAppBarPosition position) {
    final l10n = LocalizationService();

    if (DesktopLayout.isActive(context)) {
      return DesktopShell(
        initialIndex: _selectedIndex,
        onIndexChanged: (index) {
          _selectedIndex = index;
          _selectedIndexNotifier.value = index;
        },
      );
    }

    final isTablet = MediaQuery.sizeOf(context).width >= _tabletWidth;

    if (!isTablet) return _bottomBarLayout(l10n);
    return _tabletLayout(l10n, position);
  }

  Widget _tabletLayout(
    LocalizationService l10n,
    LandscapeAppBarPosition position,
  ) {
    switch (position) {
      case LandscapeAppBarPosition.bottom:
        return _bottomBarLayout(l10n);

      case LandscapeAppBarPosition.right:
        return _railLayout(l10n, NavRailSide.right);

      case LandscapeAppBarPosition.left:
        return _railLayout(l10n, NavRailSide.left);
    }
  }

  Widget _railLayout(LocalizationService l10n, NavRailSide side) {
    final rail = MainNavRail(
      selectedIndex: _selectedIndex,
      onDestinationSelected: _onItemTapped,
      l10n: l10n,
      side: side,
    );
    final content = Expanded(
      child: MediaQuery.removePadding(
        context: context,
        removeLeft: side == NavRailSide.left,
        removeRight: side == NavRailSide.right,
        child: NavRailScope(child: _withHealthBanner(_tabContent())),
      ),
    );

    return Material(
      color: context.colors.background,
      child: Row(
        children: side == NavRailSide.left
            ? [rail, const NavRailDivider(), content]
            : [content, const NavRailDivider(), rail],
      ),
    );
  }

  // Not a Scaffold: the tab and screen scaffolds below must stay root ones to show snack bars.
  Widget _bottomBarLayout(LocalizationService l10n) {
    return Material(
      color: context.colors.background,
      child: _withHealthBanner(_tabContent(bottomBar: _bottomNav(l10n))),
    );
  }

  Widget _bottomNav(LocalizationService l10n) => MbBottomNav(
    selectedIndex: _selectedIndex,
    onDestinationSelected: _onItemTapped,
    destinations: navDestinations(l10n),
  );

  Widget _tabContent({Widget? bottomBar}) {
    return TabNavigator(
      key: _tabNavigatorKey,
      navigatorKey: _contentNavigatorKey,
      selectedIndex: _selectedIndexNotifier,
      pages: _pages,
      overlay: _syncOverlay,
      bottomBar: bottomBar,
    );
  }

  Widget _withHealthBanner(Widget child) =>
      BelowHealthBanner(health: getIt<BackendHealthService>(), child: child);
}
