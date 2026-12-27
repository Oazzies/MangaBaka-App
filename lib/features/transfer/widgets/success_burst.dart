import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

/// A check that pops in with a ring of status-coloured dots flying off it, once.
class SuccessBurst extends StatefulWidget {
  /// Without this it is a warning and nothing flies.
  final bool isComplete;

  const SuccessBurst({super.key, required this.isComplete});

  @override
  State<SuccessBurst> createState() => _SuccessBurstState();
}

class _SuccessBurstState extends State<SuccessBurst>
    with SingleTickerProviderStateMixin {
  static const double _size = 180;
  static const _states = [
    'reading',
    'completed',
    'considering',
    'paused',
    'dropped',
  ];

  late final AnimationController _controller;
  late final Animation<double> _pop;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    _pop = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.45, curve: AppMotion.overshoot),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = widget.isComplete ? c.accent : c.warning;
    return SizedBox.square(
      dimension: _size,
      child: CustomPaint(
        painter: widget.isComplete
            ? _BurstPainter(
                progress: _controller,
                colors: [for (final s in _states) c.forState(s)],
              )
            : null,
        child: Center(
          child: ScaleTransition(
            scale: _pop,
            child: Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: Icon(
                widget.isComplete
                    ? Icons.check_rounded
                    : Icons.priority_high_rounded,
                size: 48,
                color: c.on(color),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter({required this.progress, required this.colors})
    : super(repaint: progress);

  final Animation<double> progress;
  final List<Color> colors;

  static const int _dots = 15;

  @override
  void paint(Canvas canvas, Size size) {
    final t = const Interval(
      0.15,
      1,
      curve: Curves.easeOutCubic,
    ).transform(progress.value);
    if (t == 0 || t == 1) return;
    final center = size.center(Offset.zero);
    for (var i = 0; i < _dots; i++) {
      final angle = i * 2 * math.pi / _dots;
      final reach = size.width / 2 * (i.isEven ? 1 : 0.78);
      final distance = 40 + (reach - 40) * t;
      canvas.drawCircle(
        center + Offset.fromDirection(angle, distance),
        (i.isEven ? 5 : 3.5) * (1 - t),
        Paint()..color = colors[i % colors.length],
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.colors != colors;
}
