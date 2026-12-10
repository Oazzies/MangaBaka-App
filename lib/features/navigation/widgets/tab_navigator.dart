import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

/// The tab pages under one navigator, so screens opened from a tab outlive a layout change.
class TabNavigator extends StatefulWidget {
  final GlobalKey<NavigatorState> navigatorKey;
  final ValueListenable<int> selectedIndex;
  final List<Widget> pages;
  final Widget overlay;

  /// Part of the first route, so a pushed screen covers it the way a full-screen route would.
  final Widget? bottomBar;

  const TabNavigator({
    super.key,
    required this.navigatorKey,
    required this.selectedIndex,
    required this.pages,
    required this.overlay,
    this.bottomBar,
  });

  @override
  State<TabNavigator> createState() => _TabNavigatorState();
}

class _TabNavigatorState extends State<TabNavigator> {
  // Only MaterialApp's own navigator gets a HeroController; without one no Hero flies.
  final HeroController _heroes = MaterialApp.createMaterialHeroController();

  @override
  void dispose() {
    _heroes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _BottomBarScope(
      bar: widget.bottomBar,
      child: NavigatorPopHandler<Object?>(
        onPopWithResult: (_) => widget.navigatorKey.currentState?.maybePop(),
        child: HeroControllerScope(
          controller: _heroes,
          child: Navigator(
            key: widget.navigatorKey,
            onGenerateInitialRoutes: (_, _) => [
              PageRouteBuilder<void>(
                opaque: true,
                pageBuilder: (_, _, _) => _TabRoot(
                  selectedIndex: widget.selectedIndex,
                  pages: widget.pages,
                  overlay: widget.overlay,
                ),
                transitionsBuilder: (_, _, _, child) => child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabRoot extends StatelessWidget {
  final ValueListenable<int> selectedIndex;
  final List<Widget> pages;
  final Widget overlay;

  const _TabRoot({
    required this.selectedIndex,
    required this.pages,
    required this.overlay,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      body: Stack(
        children: [
          ValueListenableBuilder<int>(
            valueListenable: selectedIndex,
            builder: (_, index, _) =>
                // responsive-ok: phone and tablet only; the desktop shell has its own page stack.
                IndexedStack(index: index, children: pages),
          ),
          overlay,
        ],
      ),
      bottomNavigationBar: _BottomBarScope.barOf(context),
    );
  }
}

class _BottomBarScope extends InheritedWidget {
  final Widget? bar;

  const _BottomBarScope({required this.bar, required super.child});

  static Widget? barOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_BottomBarScope>()?.bar;

  @override
  bool updateShouldNotify(_BottomBarScope oldWidget) => bar != oldWidget.bar;
}
