part of 'home_trending_banner.dart';

/// The covers themselves, blown up from a few pixels, turning into each other with the slides.
class _Backdrop extends StatelessWidget {
  final String url;
  final String next;
  final double progress;

  const _Backdrop({
    required this.url,
    required this.next,
    required this.progress,
  });

  static const double _strength = 0.5;

  @override
  Widget build(BuildContext context) {
    final base = context.colors.background;
    Widget cover(String url, double share) => WidgetUtils.networkImage(
      url: url,
      memCacheWidth: 24,
      opacity: _strength * share,
      errorWidget: const SizedBox.shrink(),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        cover(url, 1 - progress),
        if (progress > 0) cover(next, progress),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                base.withValues(alpha: 0.8),
                base.withValues(alpha: 0.3),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The text on the left, over the dots, and the cover on the right; wide slides add the synopsis.
class _SlideFrame extends StatelessWidget {
  final Widget text;
  final Widget cover;
  final Widget? synopsis;

  const _SlideFrame({required this.text, required this.cover, this.synopsis});

  static const double _wideFrom = 520;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(HomeTrendingBanner._inset),
    child: DerivedLayoutBuilder<bool>(
      derive: (constraints) => constraints.maxWidth >= _wideFrom,
      builder: (context, wide) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 6,
            child: Padding(
              padding: const EdgeInsets.only(bottom: _Dots.height + 8),
              child: text,
            ),
          ),
          if (wide) ...[
            const SizedBox(width: 24),
            Expanded(flex: 5, child: synopsis ?? const SizedBox.shrink()),
            const SizedBox(width: 24),
          ] else
            const SizedBox(width: 14),
          AspectRatio(aspectRatio: 2 / 3, child: cover),
        ],
      ),
    ),
  );
}

class _Slide extends StatelessWidget {
  final Series series;
  final int rank;

  const _Slide({required this.series, required this.rank});

  @override
  Widget build(BuildContext context) => MbTappable(
    pressedScale: 0.98,
    onTap: () => Navigator.of(
      context,
    ).push(AppTransitions.slideUp(SeriesDetailScreen(series: series))),
    child: _SlideFrame(
      text: _text(context),
      synopsis: series.description.isEmpty
          ? null
          : Text(
              series.description,
              overflow: TextOverflow.fade,
              style: AppTypography.sans(
                color: context.colors.textMuted,
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
      cover: MbCover(
        url: series.coverUrl,
        width: double.infinity,
        height: double.infinity,
        radius: 12,
        memCacheWidth: WidgetUtils.decodeWidth(
          context,
          HomeTrendingBanner._coverWidth,
        ),
        blurred: WidgetUtils.isRatingBlurred(series.contentRating),
      ),
    ),
  );

  Widget _text(BuildContext context) {
    final c = context.colors;
    final title = series.getDisplayTitle(
      SettingsManager().defaultTitleLanguage,
    );
    final rating = double.tryParse(series.rating) ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '#$rank',
          maxLines: 1,
          style: AppTypography.display(
            color: c.accent,
            fontSize: 34,
            height: 1,
          ),
        ),
        const SizedBox(height: 10),
        Flexible(
          child: Text(
            title.toUpperCase(),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.display(
              color: c.text,
              fontSize: 19,
              height: 1.15,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          SeriesLabels.summary(series),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.sans(
            color: c.textMuted,
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        if (rating > 0) ...[
          const SizedBox(height: 6),
          MbRatingStars(rating: rating, outOf: 100),
        ],
      ],
    );
  }
}

/// Follows the finger: the long dot hands over as one page gives way to the next.
class _Dots extends StatelessWidget {
  final int count;

  /// Where the banner stands between the first and past the last of [count].
  final double at;

  const _Dots({required this.count, required this.at});

  static const double height = 5;
  static const double _grown = 15;

  @override
  Widget build(BuildContext context) {
    final idle = context.colors.text.withValues(alpha: 0.25);
    return Row(
      children: [
        for (var i = 0; i < count; i++) _dot(context, idle, _nearness(i)),
      ],
    );
  }

  double _nearness(int i) {
    final away = (at - i).abs();
    return math.max(0.0, 1 - math.min(away, count - away));
  }

  Widget _dot(BuildContext context, Color idle, double near) => Container(
    width: height + _grown * near,
    height: height,
    margin: const EdgeInsets.only(right: 5),
    decoration: BoxDecoration(
      color: Color.lerp(idle, context.colors.accent, near),
      borderRadius: BorderRadius.circular(height),
    ),
  );
}

class _SlideSkeleton extends StatelessWidget {
  const _SlideSkeleton();

  @override
  Widget build(BuildContext context) => _SlideFrame(
    text: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const MbSkeleton(width: 54, height: 32),
        const SizedBox(height: 12),
        MbSkeleton.line(context, fontSize: 19, widthFactor: 0.95),
        MbSkeleton.line(context, fontSize: 19, widthFactor: 0.7),
        const SizedBox(height: 8),
        MbSkeleton.line(context, fontSize: 12.5, widthFactor: 0.6),
      ],
    ),
    synopsis: Column(
      children: [
        for (final width in const [1.0, 0.94, 0.98, 0.9, 1.0, 0.6])
          MbSkeleton.line(
            context,
            fontSize: 12.5,
            widthFactor: width,
            lineHeight: 1.45,
          ),
      ],
    ),
    cover: const MbSkeleton(radius: 12),
  );
}
