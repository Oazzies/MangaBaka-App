part of 'home_upcoming_rail.dart';

/// A date, a release, or with [more] the way to what the strip leaves out of [day].
typedef _Item = ({DateTime? day, UpcomingRelease? release, String? more});

class _DayTile extends StatelessWidget {
  final DateTime day;
  final String? more;
  final VoidCallback onTap;

  const _DayTile({required this.day, required this.more, required this.onTap});

  static const double _width = 64;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final more = this.more;
    final today = UpcomingDayLabel.isToday(day);

    Widget label(String text) => Text(
      text.toUpperCase(),
      maxLines: 1,
      style: AppTypography.displayLabel(
        color: today ? c.onAccent : c.accent,
        fontSize: 12,
      ),
    );

    return Align(
      alignment: Alignment.topCenter,
      child: MbTappable(
        pressedScale: 0.95,
        onTap: onTap,
        child: Container(
          width: _width,
          height: UpcomingReleaseCard.coverHeight,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: today && more == null ? c.accent : c.surface,
            borderRadius: BorderRadius.circular(AppConstants.denseRadius),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: more != null
                  ? [
                      if (more.isNotEmpty) ...[
                        Text(
                          more,
                          style: AppTypography.display(
                            color: c.text,
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 20,
                        color: c.textMuted,
                      ),
                    ]
                  : [
                      label(UpcomingDayLabel.relative(day, short: true)),
                      const SizedBox(height: 2),
                      Text(
                        '${day.day}',
                        style: AppTypography.display(
                          color: today ? c.onAccent : c.text,
                          fontSize: 32,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      label(UpcomingDayLabel.month(day)),
                    ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DaySkeleton extends StatelessWidget {
  const _DaySkeleton();

  @override
  Widget build(BuildContext context) => const Align(
    alignment: Alignment.topCenter,
    child: MbSkeleton(
      width: _DayTile._width,
      height: UpcomingReleaseCard.coverHeight,
      radius: AppConstants.denseRadius,
    ),
  );
}
