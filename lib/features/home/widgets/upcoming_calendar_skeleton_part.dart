part of 'upcoming_calendar.dart';

class _StripSkeleton extends StatelessWidget {
  const _StripSkeleton();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: UpcomingDayStrip.heightOf(context),
    child: ListView.builder(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.horizontalPadding,
      ),
      itemExtent: UpcomingDayStrip.extentOf(context),
      itemBuilder: (context, i) => const Padding(
        padding: EdgeInsets.only(right: UpcomingDayStrip.gap),
        child: MbSkeleton(radius: AppConstants.denseRadius),
      ),
    ),
  );
}

class _ListSkeleton extends StatelessWidget {
  final int columns;

  const _ListSkeleton({required this.columns});

  static const int _perDay = 4;

  @override
  Widget build(BuildContext context) {
    final header = _DayHeader.heightOf(context);
    final row = UpcomingReleaseRow.heightOf(context) + _Layout.gap;
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.horizontalPadding,
      ),
      itemExtentBuilder: (i, _) => i % (_perDay + 1) == 0 ? header : row,
      itemBuilder: (context, i) => i % (_perDay + 1) == 0
          ? Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 10),
              child: MbSkeleton.line(
                context,
                fontSize: _DayHeader._size,
                widthFactor: 0.4,
              ),
            )
          : Padding(
              padding: const EdgeInsets.only(bottom: _Layout.gap),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var c = 0; c < columns; c++) ...[
                    if (c > 0) const SizedBox(width: _Layout.gap),
                    const Expanded(child: UpcomingReleaseRowSkeleton()),
                  ],
                ],
              ),
            ),
    );
  }
}
