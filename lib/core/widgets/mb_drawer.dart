import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/fixed_colors.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/adaptive_sheet.dart';

part 'mb_half_drawer_part.dart';

/// Slides [builder] up from the bottom edge until it fills the screen. Pulling down on any part
/// that doesn't scroll closes it. A dialog on desktop.
Future<T?> showMbDrawer<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) => Navigator.of(context).push(
  _DrawerRoute<T>(
    capturedThemes: InheritedTheme.capture(
      from: context,
      to: Navigator.of(context).context,
    ),
    builder: builder,
    asDialog: prefersDialogSheet(context, tall: true),
  ),
);

/// Opens halfway up, or all the way on a phone on its side. It grows when its list is scrolled, its
/// top is pulled up, or on [MbHalfDrawer.expand].
Future<T?> showMbHalfDrawer<T>({
  required BuildContext context,
  required Widget Function(BuildContext context, MbHalfDrawer drawer) builder,
}) => Navigator.of(context).push(
  _DrawerRoute<T>(
    capturedThemes: InheritedTheme.capture(
      from: context,
      to: Navigator.of(context).context,
    ),
    isDismissible: true,
    builder: (context) => _HalfDrawer(builder: builder),
    isHalf: true,
  ),
);

/// What the content of a half-height drawer needs from it.
abstract interface class MbHalfDrawer {
  /// For the drawer's main list, which then also moves the drawer.
  ScrollController get scroll;

  void expand();
}

class MbDrawer {
  const MbDrawer._();

  static bool isInside(BuildContext context) => _scope(context) != null;

  static bool isDialog(BuildContext context) =>
      _scope(context)?.isDialog ?? false;

  static _DrawerScope? _scope(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_DrawerScope>();
}

class _DrawerScope extends InheritedWidget {
  const _DrawerScope({required this.isDialog, required super.child});

  final bool isDialog;

  @override
  bool updateShouldNotify(_DrawerScope oldWidget) => false;
}

class _DrawerRoute<T> extends PopupRoute<T> {
  _DrawerRoute({
    required this.builder,
    required this.capturedThemes,
    this.isHalf = false,
    this.isDismissible = false,
    this.asDialog = false,
  });

  final WidgetBuilder builder;
  final CapturedThemes capturedThemes;
  final bool isHalf;
  final bool isDismissible;
  final bool asDialog;

  /// Follows the finger one to one once the drawer has been pulled.
  Curve _curve = AppMotion.enter;

  @override
  Duration get transitionDuration => AppMotion.slow;

  @override
  Duration get reverseTransitionDuration => AppMotion.base;

  @override
  Color get barrierColor => FixedColors.dim.withValues(alpha: 0.55);

  @override
  bool get barrierDismissible => isDismissible;

  @override
  String get barrierLabel => LocalizationService().translate('close');

  void drag(double delta, double height) {
    _curve = Curves.linear;
    controller!.value -= delta / height;
  }

  /// Asks first, so a drawer that is busy stays where it is.
  Future<void> release(double velocity) async {
    final controller = this.controller!;
    final from = controller.value;
    if (velocity > _flingVelocity || (velocity >= 0 && from < 0.65)) {
      await navigator?.maybePop();
      if (!isActive || controller.status == AnimationStatus.reverse) return;
    }
    if (from < 1) {
      _curve = Split(from, endCurve: AppMotion.enter);
      controller.forward();
    }
  }

  static const double _flingVelocity = 700;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => capturedThemes.wrap(
    _DrawerScope(
      isDialog: asDialog,
      child: asDialog
          ? _DialogFrame(child: Builder(builder: builder))
          : SafeArea(
              bottom: false,
              left: false,
              right: false,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: isHalf
                    ? Builder(builder: builder)
                    : _FullDrawer(
                        route: this,
                        child: Builder(builder: builder),
                      ),
              ),
            ),
    ),
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (asDialog) {
      final curved = animation.drive(CurveTween(curve: AppMotion.enter));
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: curved.drive(Tween(begin: 0.97, end: 1)),
          child: child,
        ),
      );
    }
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) => FractionalTranslation(
        translation: Offset(0, 1 - _curve.transform(animation.value)),
        child: child,
      ),
      child: child,
    );
  }
}

class _DialogFrame extends StatelessWidget {
  const _DialogFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760, maxHeight: 820),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Material(
          color: context.colors.background,
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(AppConstants.largeRadius),
          child: child,
        ),
      ),
    ),
  );
}

const _topRadius = BorderRadius.vertical(
  top: Radius.circular(AppConstants.largeRadius),
);

class _FullDrawer extends StatelessWidget {
  const _FullDrawer({required this.route, required this.child});

  final _DrawerRoute<Object?> route;
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onVerticalDragUpdate: (d) =>
        route.drag(d.primaryDelta ?? 0, context.size?.height ?? 1),
    onVerticalDragEnd: (d) => route.release(d.primaryVelocity ?? 0),
    child: Material(
      color: context.colors.background,
      clipBehavior: Clip.antiAlias,
      borderRadius: _topRadius,
      child: Stack(fit: StackFit.expand, children: [child, const _Handle()]),
    ),
  );
}

class _Handle extends StatelessWidget {
  const _Handle();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: context.colors.textMuted.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    ),
  );
}
