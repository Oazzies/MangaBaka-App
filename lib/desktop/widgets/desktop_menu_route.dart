import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A desktop menu as a root-navigator route, so Escape, the mouse Back button and route changes
/// close it like any popup and it never outlives the page that opened it.
class DesktopMenuRoute extends PopupRoute<void> {
  /// The anchor's global rect, read on every build; null once the anchor is gone.
  final Rect? Function() anchor;
  final Widget Function(BuildContext context, Rect anchor) builder;

  /// For a fixed anchor that cannot follow the window as it resizes.
  final bool closeOnResize;

  @override
  final String? barrierLabel;

  DesktopMenuRoute({
    required this.anchor,
    required this.builder,
    required this.barrierLabel,
    this.closeOnResize = false,
  });

  /// Closes any open menu, for navigation that does not go through the root navigator.
  static void closeAll(BuildContext context) {
    Navigator.maybeOf(
      context,
      rootNavigator: true,
    )?.popUntil((route) => route is! DesktopMenuRoute);
  }

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration => Duration.zero;

  void close() {
    if (isActive) navigator?.removeRoute(this);
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => _DesktopMenuScope(route: this);
}

class _DesktopMenuScope extends StatefulWidget {
  final DesktopMenuRoute route;

  const _DesktopMenuScope({required this.route});

  @override
  State<_DesktopMenuScope> createState() => _DesktopMenuScopeState();
}

class _DesktopMenuScopeState extends State<_DesktopMenuScope> {
  Size? _openedAt;
  bool _closing = false;

  void _closeAfterFrame() {
    if (_closing) return;
    _closing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.route.close());
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent) widget.route.close();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    _openedAt ??= size;
    final rect = widget.route.anchor();
    if (rect == null || (widget.route.closeOnResize && size != _openedAt)) {
      _closeAfterFrame();
      return const SizedBox.shrink();
    }
    return Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
      },
      child: Actions(
        actions: {
          DismissIntent: CallbackAction<DismissIntent>(
            onInvoke: (_) {
              widget.route.close();
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: Stack(
            children: [
              // Scrolling under an open menu would leave it pointing at nothing.
              Positioned.fill(
                child: Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerSignal: _onPointerSignal,
                  onPointerPanZoomStart: (_) => widget.route.close(),
                ),
              ),
              widget.route.builder(context, rect),
            ],
          ),
        ),
      ),
    );
  }
}
