part of 'series_hover_preview.dart';

class _SeriesPreviewOverlay extends StatefulWidget {
  final Series? initialSeries;
  final String seriesId;
  final SeriesService seriesService;

  const _SeriesPreviewOverlay({
    required this.initialSeries,
    required this.seriesId,
    required this.seriesService,
  });

  @override
  State<_SeriesPreviewOverlay> createState() => _SeriesPreviewOverlayState();
}

class _SeriesPreviewOverlayState extends State<_SeriesPreviewOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  Series? _series;
  String _synopsis = '';

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 60),
    );
    final curved = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
    _fade = curved;
    _scale = Tween<double>(begin: 0.96, end: 1.0).animate(curved);
    _animController.forward();

    if (widget.initialSeries case final series?) _show(series);
    _loadFullSeriesIfNeeded();
  }

  void _show(Series series) {
    _series = series;
    _synopsis = _SeriesPreviewCard.synopsisOf(series);
  }

  /// v2 lists send a description but no genres.
  bool get _isIncomplete {
    final series = _series;
    return series == null || series.description.isEmpty || series.genres.isEmpty;
  }

  Future<void> _loadFullSeriesIfNeeded() async {
    final seriesService = widget.seriesService;
    final cached = seriesService.cache[widget.seriesId];
    if (cached != null) {
      if (mounted && _isIncomplete) {
        setState(() => _show(cached));
      }
      return;
    }

    if (_isIncomplete) {
      try {
        final fetched = await seriesService.fetchSeries(widget.seriesId);
        if (mounted) {
          setState(() => _show(fetched));
        }
      } catch (e, st) {
        // Fall back to initial series if fetch fails
        LoggingService.logger.fine(
          'Hover preview prefetch failed for series ${widget.seriesId}',
          e,
          st,
        );
      }
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final series = _series;
    if (series == null) return const SizedBox.shrink();

    // Follows the pointer by relayout alone: the card is neither rebuilt nor measured per move.
    return IgnorePointer(
      child: CustomSingleChildLayout(
        delegate: _PreviewPlacement(
          SeriesHoverPreviewController.instance.mousePosition,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: DefaultTextStyle(
            style: AppTypography.sans(
              color: context.colors.text,
            ).copyWith(decoration: TextDecoration.none),
            child: FadeTransition(
              opacity: _fade,
              child: ScaleTransition(
                scale: _scale,
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: _SeriesPreviewCard(
                    series: series,
                    synopsis: _synopsis,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewPlacement extends SingleChildLayoutDelegate {
  final ValueListenable<Offset> mouse;

  _PreviewPlacement(this.mouse) : super(relayout: mouse);

  static const double width = 230;
  static const double _cursorOffset = 18;
  static const double _edge = 12;
  static const double _bottomMargin = 16;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tightFor(width: width).copyWith(
        maxHeight: math.max(200.0, constraints.maxHeight - 2 * _edge),
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final pos = mouse.value;
    final maxLeft = math.max(_edge, size.width - width - _edge);
    final flipLeft = pos.dx + _cursorOffset + width > size.width - 20;
    final left = (flipLeft
            ? pos.dx - _cursorOffset - width
            : pos.dx + _cursorOffset)
        .clamp(_edge, maxLeft);
    final maxTop = math.max(
      _edge,
      size.height - childSize.height - _bottomMargin,
    );
    final top = (pos.dy - 100).clamp(_edge, maxTop);
    return Offset(left, top);
  }

  @override
  bool shouldRelayout(_PreviewPlacement oldDelegate) =>
      oldDelegate.mouse != mouse;
}
