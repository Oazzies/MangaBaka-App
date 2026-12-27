import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';

/// A number that runs to its new value.
class CountUp extends StatelessWidget {
  final int value;
  final TextStyle style;

  const CountUp({super.key, required this.value, required this.style});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: value.toDouble()),
    duration: AppMotion.slow,
    curve: AppMotion.enter,
    builder: (_, n, _) => Text(
      '${n.round()}',
      semanticsLabel: '$value',
      style: style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    ),
  );
}
