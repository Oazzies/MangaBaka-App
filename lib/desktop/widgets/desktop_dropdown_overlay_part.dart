part of 'desktop_dropdown.dart';

class _DesktopDropdownOverlay<T> extends StatefulWidget {
  final Size targetSize;
  final Rect targetRect;
  final bool openUpward;
  final List<DesktopDropdownItem<T>> items;
  final T? selected;
  final Color backgroundColor;
  final double minWidth;
  final bool badgeMenu;

  /// Opened from the keyboard: the selected item takes focus at once.
  final bool focusItem;
  final ValueChanged<T> onSelected;

  const _DesktopDropdownOverlay({
    required this.targetSize,
    required this.targetRect,
    required this.openUpward,
    required this.items,
    required this.selected,
    required this.backgroundColor,
    required this.minWidth,
    this.badgeMenu = false,
    this.focusItem = false,
    required this.onSelected,
  });

  @override
  State<_DesktopDropdownOverlay<T>> createState() =>
      _DesktopDropdownOverlayState<T>();
}

class _DesktopDropdownOverlayState<T> extends State<_DesktopDropdownOverlay<T>>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _expandAnimation;
  final FocusNode _menuFocus = FocusNode(
    debugLabel: 'DesktopDropdownMenu',
    skipTraversal: true,
  );
  final List<FocusNode> _itemFocus = [];

  int get _initialIndex => math.max(
    0,
    widget.items.indexWhere((item) => item.value == widget.selected),
  );

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
    );
    _expandAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
    _animController.forward();
    _syncItemFocus();
    // After the route's own autofocus, which would otherwise win.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.focusItem && _itemFocus.isNotEmpty) {
        _focusAt(_initialIndex);
      } else {
        _menuFocus.requestFocus();
      }
    });
  }

  @override
  void didUpdateWidget(_DesktopDropdownOverlay<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncItemFocus();
  }

  void _syncItemFocus() {
    while (_itemFocus.length > widget.items.length) {
      final stale = _itemFocus.removeLast();
      // Its row still holds it until this frame rebuilds.
      WidgetsBinding.instance.addPostFrameCallback((_) => stale.dispose());
    }
    while (_itemFocus.length < widget.items.length) {
      _itemFocus.add(FocusNode());
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    _menuFocus.dispose();
    for (final node in _itemFocus) {
      node.dispose();
    }
    super.dispose();
  }

  void _focusAt(int index) {
    if (_itemFocus.isEmpty) return;
    final node = _itemFocus[index];
    node.requestFocus();
    final itemContext = node.context;
    if (itemContext != null) {
      Scrollable.ensureVisible(
        itemContext,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      Scrollable.ensureVisible(
        itemContext,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    }
  }

  void _move(int delta) {
    final count = _itemFocus.length;
    if (count == 0) return;
    final current = _itemFocus.indexWhere((node) => node.hasPrimaryFocus);
    _focusAt(current < 0 ? _initialIndex : (current + delta) % count);
  }

  late final Map<ShortcutActivator, VoidCallback> _keys = {
    const SingleActivator(LogicalKeyboardKey.arrowDown): () => _move(1),
    const SingleActivator(LogicalKeyboardKey.arrowUp): () => _move(-1),
    const SingleActivator(LogicalKeyboardKey.tab): () => _move(1),
    const SingleActivator(LogicalKeyboardKey.tab, shift: true): () => _move(-1),
    const SingleActivator(LogicalKeyboardKey.home): () => _focusAt(0),
    const SingleActivator(LogicalKeyboardKey.end): () =>
        _focusAt(_itemFocus.length - 1),
  };

  @override
  Widget build(BuildContext context) {
    final menuRadius = BorderRadius.circular(widget.badgeMenu ? 22 : 14);
    final screenWidth = MediaQuery.sizeOf(context).width;
    var widest = 0.0;
    for (final item in widget.items) {
      final painter = TextPainter(
        text: TextSpan(
          text: item.label,
          style: AppTypography.sans(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        maxLines: 1,
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final extras =
          (widget.badgeMenu
              ? 46.0
              : (item.icon != null || item.leading != null ? 27.0 : 0)) +
          (item.trailing != null ? 28.0 : 26.0);
      widest = math.max(widest, painter.width + extras);
      painter.dispose();
    }
    final menuWidth = math
        .max(math.max(widget.targetSize.width, widget.minWidth), widest + 40)
        .clamp(0.0, screenWidth - 24);
    final screenHeight = MediaQuery.sizeOf(context).height;
    final maxMenuHeight = math
        .max(
          160.0,
          widget.openUpward
              ? widget.targetRect.top - 4 - 16
              : screenHeight - widget.targetRect.bottom - 4 - 16,
        )
        .toDouble();
    final menuLeft = math.min(
      widget.targetRect.left,
      screenWidth - menuWidth - 12,
    );

    final menu = Stack(
      children: [
        Positioned(
          left: math.max(12.0, menuLeft),
          top: widget.openUpward ? null : widget.targetRect.bottom + 4,
          bottom: widget.openUpward
              ? (MediaQuery.sizeOf(context).height - widget.targetRect.top + 4)
              : null,
          child: Material(
            color: Colors.transparent,
            child: FadeTransition(
              opacity: _expandAnimation,
              child: SizeTransition(
                sizeFactor: _expandAnimation,
                alignment: widget.openUpward
                    ? Alignment.bottomCenter
                    : Alignment.topCenter,
                child: Container(
                  width: menuWidth,
                  constraints: BoxConstraints(maxHeight: maxMenuHeight),
                  padding: EdgeInsets.all(widget.badgeMenu ? 8 : 6),
                  decoration: BoxDecoration(
                    color: widget.backgroundColor,
                    borderRadius: menuRadius,
                    // No shadow: SizeTransition clips it to a square-edged box around the rounded menu.
                    border: Border.all(color: context.colors.border, width: 1),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(
                      widget.badgeMenu ? 16 : 10,
                    ),
                    child: SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (int i = 0; i < widget.items.length; i++)
                            DesktopDropdownRow<T>(
                              focusNode: _itemFocus[i],
                              item: widget.items[i],
                              badge: widget.badgeMenu,
                              isSelected:
                                  widget.items[i].value == widget.selected,
                              onTap: () =>
                                  widget.onSelected(widget.items[i].value),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
    return CallbackShortcuts(
      bindings: _keys,
      child: Focus(focusNode: _menuFocus, child: menu),
    );
  }
}

/// [anchor] is a rect in global coordinates.
void showDropdownMenuAt<T>(
  BuildContext context, {
  required Rect anchor,
  required List<DesktopDropdownItem<T>> items,
  required ValueChanged<T> onSelected,
  double width = 200,
}) {
  final navigator = Navigator.maybeOf(context, rootNavigator: true);
  if (navigator == null) return;
  final screen = MediaQuery.sizeOf(context);
  final left = (anchor.right - width).clamp(8.0, screen.width - width - 8);
  final target = Rect.fromLTWH(left, anchor.top, width, anchor.height);
  late final DesktopMenuRoute route;
  route = DesktopMenuRoute(
    anchor: () => target,
    closeOnResize: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    builder: (menuContext, rect) => _DesktopDropdownOverlay<T>(
      targetSize: rect.size,
      targetRect: rect,
      openUpward: false,
      items: items,
      selected: null,
      backgroundColor: menuContext.colors.surface,
      minWidth: width,
      onSelected: (value) {
        route.close();
        onSelected(value);
      },
    ),
  );
  navigator.push(route);
}
