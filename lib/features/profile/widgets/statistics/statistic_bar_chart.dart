import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/beside_or_below.dart';

typedef StatisticBar = ({num value, String axis, String semantics});

/// Bars from a shared baseline under a [header] for one of them: the one the pointer is on, or
/// else the [picked] one.
class StatisticBarChart extends StatefulWidget {
  static const double height = 150;
  static const double _maxBarWidth = 44;

  final List<StatisticBar> bars;
  final int picked;
  final ValueChanged<int> onPicked;
  final Widget Function(int shown) header;

  const StatisticBarChart({
    super.key,
    required this.bars,
    required this.picked,
    required this.onPicked,
    required this.header,
  });

  @override
  State<StatisticBarChart> createState() => _StatisticBarChartState();
}

class _StatisticBarChartState extends State<StatisticBarChart> {
  int? _pointedAt;

  @override
  Widget build(BuildContext context) {
    final bars = widget.bars;
    final top = bars.fold<num>(0, (top, b) => math.max(top, b.value));
    final pointedAt = _pointedAt;
    final shown = pointedAt != null && pointedAt < bars.length
        ? pointedAt
        : widget.picked;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        widget.header(shown),
        const SizedBox(height: 16),
        SizedBox(
          height: StatisticBarChart.height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, bar) in bars.indexed)
                Expanded(
                  child: _Bar(
                    bar: bar,
                    share: top == 0 ? 0 : bar.value / top,
                    selected: i == shown,
                    onPicked: () => widget.onPicked(i),
                    onPointer: (on) =>
                        setState(() => _pointedAt = on ? i : null),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  /// Keeps an empty or tiny bar visible on the baseline.
  static const double _minShare = 0.025;
  static const double _axisHeight = 15;

  final StatisticBar bar;
  final double share;
  final bool selected;
  final VoidCallback onPicked;
  final ValueChanged<bool> onPointer;

  const _Bar({
    required this.bar,
    required this.share,
    required this.selected,
    required this.onPicked,
    required this.onPointer,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      label: bar.semantics,
      onTap: onPicked,
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => onPointer(true),
        onExit: (_) => onPointer(false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPicked,
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: AnimatedFractionallySizedBox(
                    duration: AppMotion.base,
                    curve: AppMotion.enter,
                    alignment: Alignment.bottomCenter,
                    heightFactor: math.max(share, _minShare),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: StatisticBarChart._maxBarWidth,
                        ),
                        child: AnimatedContainer(
                          duration: AppMotion.fast,
                          decoration: BoxDecoration(
                            color: bar.value <= 0
                                ? c.surfaceRaised
                                : c.accent.withValues(
                                    alpha: selected ? 1 : 0.4,
                                  ),
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: _axisHeight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    bar.axis,
                    maxLines: 1,
                    // Twelve share a phone's width; the header names the picked one at full size.
                    textScaler: TextScaler.noScaling,
                    style: AppTypography.sans(
                      color: selected ? c.text : c.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The picked bar's figure, with an optional switch beside it.
class StatisticChartHeader extends StatelessWidget {
  final String value;
  final String label;
  final Widget? trailing;

  const StatisticChartHeader({
    super.key,
    required this.value,
    required this.label,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final figure = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          maxLines: 1,
          style: AppTypography.display(color: c.text, fontSize: 28),
        ),
        const SizedBox(height: 2),
        Text(
          label.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.displayLabel(color: c.textMuted, fontSize: 11),
        ),
      ],
    );
    final trailing = this.trailing;
    if (trailing == null) return figure;
    return BesideOrBelow(
      minBodyWidth: 130,
      alignTop: true,
      body: figure,
      trailing: trailing,
    );
  }
}
