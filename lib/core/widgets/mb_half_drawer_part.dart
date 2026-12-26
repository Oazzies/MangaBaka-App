part of 'mb_drawer.dart';

class _HalfDrawer extends StatefulWidget {
  const _HalfDrawer({required this.builder});

  final Widget Function(BuildContext context, MbHalfDrawer drawer) builder;

  @override
  State<_HalfDrawer> createState() => _HalfDrawerState();
}

class _HalfDrawerState extends State<_HalfDrawer> implements MbHalfDrawer {
  static const double _half = 0.56;

  final DraggableScrollableController _size = DraggableScrollableController();
  late ScrollController _scroll;
  bool _closing = false;

  @override
  ScrollController get scroll => _scroll;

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
    if (velocity.abs() > _DrawerRoute._flingVelocity) {
      _moveTo(velocity < 0 ? 1 : (size > _half + 0.05 ? _half : 0));
    } else {
      _moveTo(
        size < _half * 0.65
            ? 0
            : size < (_half + 1) / 2
            ? _half
            : 1,
      );
    }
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
    return NotificationListener<DraggableScrollableNotification>(
      onNotification: _onSize,
      child: DraggableScrollableSheet(
        controller: _size,
        expand: false,
        initialChildSize: _half,
        minChildSize: 0,
        snap: true,
        snapSizes: const [_half],
        builder: (context, scroll) {
          _scroll = scroll;
          return GestureDetector(
            onVerticalDragUpdate: _drag,
            onVerticalDragEnd: _release,
            child: Material(
              color: context.colors.background,
              clipBehavior: Clip.antiAlias,
              borderRadius: _topRadius,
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
          );
        },
      ),
    );
  }
}
