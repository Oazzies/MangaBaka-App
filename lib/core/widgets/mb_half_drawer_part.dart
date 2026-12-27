part of 'mb_drawer.dart';

class _HalfDrawer extends StatefulWidget {
  const _HalfDrawer({required this.builder});

  final Widget Function(BuildContext context, MbHalfDrawer drawer) builder;

  @override
  State<_HalfDrawer> createState() => _HalfDrawerState();
}

class _HalfDrawerState extends State<_HalfDrawer> implements MbHalfDrawer {
  double _rest = 0;
  final DraggableScrollableController _size = DraggableScrollableController();
  late ScrollController _scroll;
  bool _closing = false;

  @override
  ScrollController get scroll => _scroll;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Half a phone on its side would hold nothing, so there it opens all the way.
    final rest = isShortScreen(context) ? 1.0 : 0.56;
    if (rest == _rest) return;
    _rest = rest;
    if (rest < 1) return;
    // One that was moved by hand keeps its size when the phone turns.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _closing || !_size.isAttached) return;
      if (_size.size < rest) _size.jumpTo(rest);
    });
  }

  @override
  void dispose() {
    _size.dispose();
    super.dispose();
  }

  @override
  void expand() => _moveTo(1);

  void _moveTo(double size) {
    if (!_size.isAttached) return;
    _size.animateTo(size, duration: AppMotion.base, curve: AppMotion.enter);
  }

  void _drag(DragUpdateDetails details) {
    if (!_size.isAttached) return;
    final delta = _size.pixelsToSize(details.primaryDelta ?? 0);
    _size.jumpTo((_size.size - delta).clamp(0.0, 1.0));
  }

  void _release(DragEndDetails details) {
    if (!_size.isAttached) return;
    final velocity = details.primaryVelocity ?? 0;
    final size = _size.size;
    final rest = _rest;
    if (velocity.abs() > _DrawerRoute._flingVelocity) {
      _moveTo(velocity < 0 ? 1 : (rest < 1 && size > rest + 0.05 ? rest : 0));
    } else {
      _moveTo(
        size < rest * 0.65
            ? 0
            : size < (rest + 1) / 2
            ? rest
            : 1,
      );
    }
  }

  /// Pulled below its rest, the content slides out of view instead of being squeezed.
  BoxConstraints _unsqueezed(BuildContext context, BoxConstraints box) {
    final screen = MediaQuery.sizeOf(context).height;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final least = math.min(screen, screen * _rest + keyboard);
    return BoxConstraints.tightFor(
      width: box.maxWidth,
      height: math.max(box.maxHeight, least),
    );
  }

  bool _onSize(DraggableScrollableNotification n) {
    if (n.extent <= n.minExtent && !_closing) {
      _closing = true;
      Navigator.of(context).maybePop();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final rest = _rest;
    return NotificationListener<DraggableScrollableNotification>(
      onNotification: _onSize,
      child: DraggableScrollableSheet(
        controller: _size,
        expand: false,
        initialChildSize: rest,
        minChildSize: 0,
        snap: true,
        snapSizes: rest < 1 ? [rest] : null,
        builder: (context, scroll) {
          _scroll = scroll;
          return GestureDetector(
            onVerticalDragUpdate: _drag,
            onVerticalDragEnd: _release,
            child: Material(
              color: context.colors.background,
              clipBehavior: Clip.antiAlias,
              borderRadius: _topRadius,
              child: ConstraintsTransformBox(
                constraintsTransform: (box) => _unsqueezed(context, box),
                alignment: Alignment.topCenter,
                clipBehavior: Clip.hardEdge,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: MediaQuery.viewInsetsOf(context).bottom,
                      ),
                      child: widget.builder(context, this),
                    ),
                    const _Handle(),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
