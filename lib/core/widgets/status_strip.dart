import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';

/// How a set of series divides over the statuses, each in its own colour.
class StatusStrip extends StatelessWidget {
  static const _order = [
    'reading',
    'rereading',
    'plan_to_read',
    'considering',
    'paused',
    'completed',
    'dropped',
  ];

  final Map<String, int> counts;
  final double height;

  const StatusStrip({super.key, required this.counts, this.height = 5});

  static Map<String, int> count(Iterable<String> states) {
    final out = <String, int>{};
    for (final state in states) {
      out.update(state, (n) => n + 1, ifAbsent: () => 1);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shown = [
      for (final state in _order)
        if ((counts[state] ?? 0) > 0) state,
    ];
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height / 2),
        child: SizedBox(
          height: height,
          child: shown.isEmpty
              ? ColoredBox(
                  color: c.surfaceRaised,
                  child: const SizedBox.expand(),
                )
              : TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: AppMotion.slow,
                  curve: AppMotion.enter,
                  builder: (context, t, child) => Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(widthFactor: t, child: child),
                  ),
                  child: Row(
                    children: [
                      for (final (i, state) in shown.indexed) ...[
                        if (i > 0) const SizedBox(width: 2),
                        Expanded(
                          flex: counts[state]!,
                          child: ColoredBox(
                            color: c.forState(state),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
