import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/features/profile/models/profile_block.dart';
import 'package:mangabaka_app/features/profile/models/profile_block_data.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_blocks_view.dart';

class ProfileHeatmapBlock extends StatelessWidget {
  final ActivityHeatmapBlock block;
  final ProfileBlockOptions options;

  /// The last column's day; today when null.
  final DateTime? today;

  const ProfileHeatmapBlock({
    super.key,
    required this.block,
    required this.options,
    this.today,
  });

  @override
  Widget build(BuildContext context) {
    final rails = options.rails;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        rails.heading(
          context,
          block.title ??
              LocalizationService().translate('profile_block_activity_heatmap'),
          onViewAll: options.onOpenActivity,
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: rails.gutter),
          child: ActivityHeatmap(days: block.days, today: today),
        ),
      ],
    );
  }
}

/// A year of days as weeks of seven, Monday on top, the newest week on the right. Narrower than a
/// year at a readable cell size, it keeps the newest weeks that fit.
class ActivityHeatmap extends StatelessWidget {
  static const int _yearWeeks = 53;
  static const double _minStep = 11;
  static const double _maxStep = 18;

  /// Cell gap as a share of a cell.
  static const double _gap = 0.22;

  final List<HeatmapDay> days;
  final DateTime? today;

  const ActivityHeatmap({super.key, required this.days, this.today});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final now = today ?? DateTime.now();
    final end = DateTime(now.year, now.month, now.day);
    return DerivedLayoutBuilder<int>(
      derive: (constraints) => math
          .min(_yearWeeks, (constraints.maxWidth / _minStep).floor())
          .clamp(1, _yearWeeks),
      builder: (context, weeks) => Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: weeks * _maxStep),
          child: AspectRatio(
            aspectRatio: (weeks * (1 + _gap) - _gap) / (7 * (1 + _gap) - _gap),
            child: CustomPaint(
              painter: _HeatmapPainter(
                days: days,
                end: end,
                weeks: weeks,
                empty: c.surfaceRaised,
                fill: c.accent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeatmapPainter extends CustomPainter {
  final List<HeatmapDay> days;
  final DateTime end;
  final int weeks;
  final Color empty;
  final Color fill;

  _HeatmapPainter({
    required this.days,
    required this.end,
    required this.weeks,
    required this.empty,
    required this.fill,
  });

  static const List<double> _levels = [0.3, 0.5, 0.75, 1];

  late final Map<DateTime, int> counts = {
    for (final d in days) d.date: d.count,
  };

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.height / (7 + 6 * ActivityHeatmap._gap);
    final step = cell * (1 + ActivityHeatmap._gap);
    final radius = Radius.circular(cell * 0.22);
    final max = counts.values.fold(0, math.max);
    final lastMonday = end.subtract(Duration(days: end.weekday - 1));
    final paint = Paint();
    for (var w = 0; w < weeks; w++) {
      final monday = DateTime(
        lastMonday.year,
        lastMonday.month,
        lastMonday.day - 7 * (weeks - 1 - w),
      );
      for (var d = 0; d < 7; d++) {
        final day = DateTime(monday.year, monday.month, monday.day + d);
        if (day.isAfter(end)) break;
        final count = counts[day] ?? 0;
        paint.color = count == 0 || max == 0
            ? empty
            : fill.withValues(
                alpha:
                    _levels[((count / max) * _levels.length).ceil().clamp(
                          1,
                          _levels.length,
                        ) -
                        1],
              );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * step, d * step, cell, cell),
            radius,
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_HeatmapPainter old) =>
      !listEquals(old.days, days) ||
      old.end != end ||
      old.weeks != weeks ||
      old.empty != empty ||
      old.fill != fill;
}
