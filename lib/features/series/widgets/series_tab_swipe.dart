import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/features/series/widgets/series_segmented_control.dart';

class SeriesTabSwipe extends StatefulWidget {
  final String selectedTab;
  final ValueChanged<String> onTabChanged;
  final Widget child;

  const SeriesTabSwipe({
    super.key,
    required this.selectedTab,
    required this.onTabChanged,
    required this.child,
  });

  @override
  State<SeriesTabSwipe> createState() => _SeriesTabSwipeState();
}

class _SeriesTabSwipeState extends State<SeriesTabSwipe>
    with SingleTickerProviderStateMixin {
  static const _tabs = SeriesSegmentedControl.tabs;
  static const double _flingVelocity = 400;
  static const double _commitFraction = 0.25;
  static const double _edgeResistance = 0.3;

  late final AnimationController _offset = AnimationController.unbounded(
    vsync: this,
  );
  double _width = 0;

  int get _index =>
      _tabs.indexOf(widget.selectedTab).clamp(0, _tabs.length - 1);

  @override
  void dispose() {
    _offset.dispose();
    super.dispose();
  }

  void _onStart(DragStartDetails _) {
    _offset.stop();
    _width = context.size?.width ?? 0;
  }

  void _onUpdate(DragUpdateDetails details) {
    final delta = details.primaryDelta ?? 0;
    final next = _offset.value + delta;
    final pastEdge =
        (next > 0 && _index == 0) || (next < 0 && _index == _tabs.length - 1);
    _offset.value += pastEdge ? delta * _edgeResistance : delta;
  }

  Future<void> _onEnd(DragEndDetails details) async {
    final velocity = details.primaryVelocity ?? 0;
    final dx = _offset.value;
    final int step;
    if (velocity.abs() > _flingVelocity) {
      step = velocity < 0 ? 1 : -1;
    } else if (_width > 0 && dx.abs() > _width * _commitFraction) {
      step = dx < 0 ? 1 : -1;
    } else {
      step = 0;
    }

    final target = _index + step;
    if (step == 0 || target < 0 || target >= _tabs.length) {
      _settle();
      return;
    }

    await _offset.animateTo(
      -step * _width,
      duration: AppMotion.fast,
      curve: AppMotion.exit,
    );
    if (!mounted) return;
    widget.onTabChanged(_tabs[target]);
    _offset.value = step * _width;
    _offset.animateTo(0, duration: AppMotion.base, curve: AppMotion.enter);
  }

  void _settle() {
    _offset.animateTo(0, duration: AppMotion.fast, curve: AppMotion.enter);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // A narrow desktop window also gets this layout; mouse and trackpad drags must not flip tabs.
      supportedDevices: const {
        PointerDeviceKind.touch,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
      },
      onHorizontalDragStart: _onStart,
      onHorizontalDragUpdate: _onUpdate,
      onHorizontalDragEnd: _onEnd,
      onHorizontalDragCancel: _settle,
      child: AnimatedBuilder(
        animation: _offset,
        builder: (context, child) =>
            Transform.translate(offset: Offset(_offset.value, 0), child: child),
        child: widget.child,
      ),
    );
  }
}
