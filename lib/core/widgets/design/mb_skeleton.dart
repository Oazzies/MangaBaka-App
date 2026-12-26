import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

/// A block in the shape of content that has not loaded yet. All blocks breathe on one clock,
/// each a little later the further it is from the top left, so a wave runs down the page.
class MbSkeleton extends StatelessWidget {
  final double? width;
  final double? height;
  final double radius;

  const MbSkeleton({super.key, this.width, this.height, this.radius = 6});

  /// A line of text of [fontSize], centred in the height the text itself would take.
  static Widget line(
    BuildContext context, {
    required double fontSize,
    double widthFactor = 1,
    double lineHeight = 1.25,
  }) {
    final glyphs = MediaQuery.textScalerOf(context).scale(fontSize);
    return SizedBox(
      height: glyphs * lineHeight,
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: widthFactor,
        heightFactor: 0.72 / lineHeight,
        child: const MbSkeleton(radius: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      width: width,
      height: height,
      child: _PulsingBlock(
        color: c.surfaceRaised,
        crest: Color.lerp(c.surfaceRaised, c.text, 0.16)!,
        radius: radius,
        moves:
            TickerMode.valuesOf(context).enabled &&
            !MediaQuery.disableAnimationsOf(context),
      ),
    );
  }
}

class _PulsingBlock extends LeafRenderObjectWidget {
  final Color color;
  final Color crest;
  final double radius;
  final bool moves;

  const _PulsingBlock({
    required this.color,
    required this.crest,
    required this.radius,
    required this.moves,
  });

  @override
  _RenderPulsingBlock createRenderObject(BuildContext context) =>
      _RenderPulsingBlock(color, crest, radius, moves);

  @override
  void updateRenderObject(BuildContext context, _RenderPulsingBlock block) =>
      block.update(color, crest, radius, moves);
}

/// Repaints only: a page of skeletons rebuilds and lays out nothing while it waits.
class _RenderPulsingBlock extends RenderBox {
  Color _color;
  Color _crest;
  double _radius;
  bool _moves;

  _RenderPulsingBlock(this._color, this._crest, this._radius, this._moves);

  /// Kept from the first paint, so a scrolling block does not change its beat.
  double? _delay;

  void update(Color color, Color crest, double radius, bool moves) {
    if (moves != _moves) {
      _moves = moves;
      if (attached) _follow();
    }
    _color = color;
    _crest = crest;
    _radius = radius;
    markNeedsPaint();
  }

  void _follow() {
    _SkeletonClock.instance.removeListener(markNeedsPaint);
    if (_moves) _SkeletonClock.instance.addListener(markNeedsPaint);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _follow();
  }

  @override
  void detach() {
    _SkeletonClock.instance.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.isTight
      ? constraints.smallest
      : constraints.constrain(
          Size(
            constraints.hasBoundedWidth ? constraints.maxWidth : 0,
            constraints.hasBoundedHeight ? constraints.maxHeight : 0,
          ),
        );

  @override
  void paint(PaintingContext context, Offset offset) {
    var color = _color;
    if (_moves) {
      final at = _delay == null ? localToGlobal(Offset.zero) : Offset.zero;
      final delay = _delay ??= _SkeletonClock.delayAt(at);
      final glow = _SkeletonClock.instance.glow(delay);
      color = Color.lerp(_color, _crest, glow)!;
    }
    context.canvas.drawRRect(
      RRect.fromRectAndRadius(offset & size, Radius.circular(_radius)),
      Paint()..color = color,
    );
  }
}

/// Runs only while a skeleton is on screen.
class _SkeletonClock extends ChangeNotifier {
  static final _SkeletonClock instance = _SkeletonClock();

  static const double _period = 1.7;

  /// The part of a beat a block is lit for; it rests for the remainder.
  static const double _lit = 0.62;

  /// Beats per logical pixel to the right and down.
  static const Offset _travel = Offset(0.0007, 0.00055);

  late final Ticker _ticker = Ticker(_tick, debugLabel: 'skeleton');
  double _beat = 0;

  static double delayAt(Offset at) => at.dx * _travel.dx + at.dy * _travel.dy;

  double glow(double delay) {
    final phase = (_beat - delay) % 1.0;
    if (phase >= _lit) return 0;
    final up = 1 - (phase / _lit * 2 - 1).abs();
    return Curves.easeInOut.transform(up);
  }

  void _tick(Duration elapsed) {
    _beat = elapsed.inMicroseconds / Duration.microsecondsPerSecond / _period;
    notifyListeners();
  }

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    if (!_ticker.isActive) _ticker.start();
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners && _ticker.isActive) _ticker.stop();
  }
}
