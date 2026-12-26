import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_day_label.dart';

/// The release days in a row. It follows [current] and keeps that day in view.
class UpcomingDayStrip extends StatefulWidget {
  final List<DateTime?> days;
  final ValueNotifier<int> current;
  final ValueChanged<int> onTap;

  const UpcomingDayStrip({
    super.key,
    required this.days,
    required this.current,
    required this.onTap,
  });

  static const double _dayWidth = 56;
  static const double gap = 8;

  static double _growth(BuildContext context) =>
      (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 1.6);

  static double heightOf(BuildContext context) => 64 * _growth(context);

  /// A day and the gap after it.
  static double extentOf(BuildContext context) =>
      _dayWidth * _growth(context) + gap;

  @override
  State<UpcomingDayStrip> createState() => _UpcomingDayStripState();
}

class _UpcomingDayStripState extends State<UpcomingDayStrip> {
  final ScrollController _scroll = ScrollController();
  double _extent = 0;

  @override
  void initState() {
    super.initState();
    widget.current.addListener(_reveal);
  }

  @override
  void didUpdateWidget(UpcomingDayStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.current != widget.current) {
      oldWidget.current.removeListener(_reveal);
      widget.current.addListener(_reveal);
    }
  }

  @override
  void dispose() {
    widget.current.removeListener(_reveal);
    _scroll.dispose();
    super.dispose();
  }

  void _reveal() {
    if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) return;
    final position = _scroll.position;
    final centred =
        widget.current.value * _extent +
        AppConstants.horizontalPadding +
        _extent / 2 -
        position.viewportDimension / 2;
    _scroll.animateTo(
      centred.clamp(position.minScrollExtent, position.maxScrollExtent),
      duration: AppMotion.base,
      curve: AppMotion.enter,
    );
  }

  @override
  Widget build(BuildContext context) {
    _extent = UpcomingDayStrip.extentOf(context);
    return SizedBox(
      height: UpcomingDayStrip.heightOf(context),
      child: ListView.builder(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppConstants.horizontalPadding,
        ),
        itemExtent: _extent,
        itemCount: widget.days.length,
        itemBuilder: (context, i) => Padding(
          padding: const EdgeInsets.only(right: UpcomingDayStrip.gap),
          child: ValueListenableBuilder<int>(
            valueListenable: widget.current,
            builder: (context, current, _) => _DayButton(
              day: widget.days[i],
              selected: i == current,
              onTap: () => widget.onTap(i),
            ),
          ),
        ),
      ),
    );
  }
}

class _DayButton extends StatelessWidget {
  final DateTime? day;
  final bool selected;
  final VoidCallback onTap;

  const _DayButton({
    required this.day,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final day = this.day;
    final strong = selected ? c.onAccent : c.text;
    final soft = selected ? c.onAccent : c.textMuted;

    Text label(String text) => Text(
      text.toUpperCase(),
      maxLines: 1,
      style: AppTypography.displayLabel(color: soft, fontSize: 10),
    );

    return Semantics(
      button: true,
      selected: selected,
      child: MbTappable(
        pressedScale: 0.94,
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.emphasized,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? c.accent : c.surface,
            borderRadius: BorderRadius.circular(AppConstants.denseRadius),
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: day == null
                  ? label(LocalizationService().translate('upcoming_tba'))
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        label(UpcomingDayLabel.relative(day, short: true)),
                        Text(
                          '${day.day}',
                          style: AppTypography.display(
                            color: strong,
                            fontSize: 19,
                            height: 1.15,
                          ),
                        ),
                        label(UpcomingDayLabel.month(day)),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
