import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

class MbSpinner extends StatefulWidget {
  final double size;
  final double? strokeWidth;
  final Color? color;
  final Color? trackColor;
  final double? value;

  const MbSpinner({
    super.key,
    this.size = 24.0,
    this.strokeWidth,
    this.color,
    this.trackColor,
    this.value,
  });

  @override
  State<MbSpinner> createState() => _MbSpinnerState();
}

class _MbSpinnerState extends State<MbSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1350),
  );

  bool _visible = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = Visibility.of(context);
    _turnOrStop();
  }

  @override
  void didUpdateWidget(covariant MbSpinner oldWidget) {
    super.didUpdateWidget(oldWidget);
    _turnOrStop();
  }

  /// A hidden tab keeps its animations running, so a ring in one made the app draw every frame.
  void _turnOrStop() {
    final turns = widget.value == null && _visible;
    if (turns == _controller.isAnimating) return;
    turns ? _controller.repeat() : _controller.stop();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.colors.accent;
    final trackColor =
        widget.trackColor ??
        (widget.value != null ? context.colors.surfaceRaised : null);
    final strokeWidth =
        widget.strokeWidth ?? (widget.size * 0.11).clamp(2.0, 3.8);

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _MbSpinnerPainter(
            progress: widget.value ?? _controller.value,
            isDeterminate: widget.value != null,
            color: color,
            trackColor: trackColor,
            strokeWidth: strokeWidth,
          ),
        ),
      ),
    );
  }
}

class _MbSpinnerPainter extends CustomPainter {
  final double progress;
  final bool isDeterminate;
  final Color color;
  final Color? trackColor;
  final double strokeWidth;

  const _MbSpinnerPainter({
    required this.progress,
    required this.isDeterminate,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height) - strokeWidth;
    if (side <= 0) return;

    final center = Offset(size.width / 2.0, size.height / 2.0);
    final rect = Rect.fromCenter(center: center, width: side, height: side);
    final cornerRadius = (side * 0.24).clamp(3.0, 10.0);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(cornerRadius));

    final basePath = Path()..addRRect(rrect);
    final metrics = basePath.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final metric = metrics.first;
    final totalLength = metric.length;

    if (trackColor != null) {
      final trackPaint = Paint()
        ..color = trackColor!
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth;
      canvas.drawRRect(rrect, trackPaint);
    }

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = strokeWidth;

    if (isDeterminate) {
      final clampedProgress = progress.clamp(0.0, 1.0);
      if (clampedProgress > 0.0) {
        final straightTopHalf = (rect.width - 2 * cornerRadius) / 2.0;
        final startOffset = straightTopHalf.clamp(0.0, totalLength);
        final sweepLength = clampedProgress * totalLength;
        final path = _extractSubPath(
          metric,
          totalLength,
          startOffset,
          sweepLength,
        );
        canvas.drawPath(path, strokePaint);
      }
      return;
    }

    final t = progress;
    final rotation = t * 2 * math.pi;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    canvas.translate(-center.dx, -center.dy);

    final sweepSine = (math.sin(t * 2 * math.pi - (math.pi / 2)) + 1.0) / 2.0;
    final sweepLength = totalLength * (0.30 + 0.55 * sweepSine);
    final startOffset = (t * 1.35 * totalLength) % totalLength;

    final sweepPath = _extractSubPath(
      metric,
      totalLength,
      startOffset,
      sweepLength,
    );
    canvas.drawPath(sweepPath, strokePaint);
    canvas.restore();
  }

  Path _extractSubPath(
    PathMetric metric,
    double totalLength,
    double start,
    double length,
  ) {
    if (totalLength <= 0 || length <= 0) return Path();
    final clampedLength = length.clamp(0.0, totalLength);
    final normalizedStart = start % totalLength;
    final end = normalizedStart + clampedLength;

    if (end <= totalLength) {
      return metric.extractPath(normalizedStart, end);
    } else {
      final p1 = metric.extractPath(normalizedStart, totalLength);
      final p2 = metric.extractPath(0.0, end - totalLength);
      return Path()
        ..addPath(p1, Offset.zero)
        ..addPath(p2, Offset.zero);
    }
  }

  @override
  bool shouldRepaint(covariant _MbSpinnerPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.isDeterminate != isDeterminate;
  }
}
