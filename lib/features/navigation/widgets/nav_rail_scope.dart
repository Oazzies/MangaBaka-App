import 'package:flutter/widgets.dart';

/// Marks content shown beside [MainNavRail], which already carries the settings button.
class NavRailScope extends InheritedWidget {
  const NavRailScope({super.key, required super.child});

  static bool isPresent(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NavRailScope>() != null;

  @override
  bool updateShouldNotify(NavRailScope oldWidget) => false;
}
