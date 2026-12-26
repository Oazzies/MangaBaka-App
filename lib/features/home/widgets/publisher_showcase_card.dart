import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_skeleton.dart';
import 'package:mangabaka_app/features/home/services/publisher_covers.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';
import 'package:mangabaka_app/features/publisher/utils/format_count.dart';
import 'package:mangabaka_app/features/publisher/widgets/publisher_logo.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/utils/series_labels.dart';

part 'publisher_showcase_frame_part.dart';

/// A publisher shown by the covers of its best known series. The rail it is in makes it tappable.
class PublisherShowcaseCard extends StatefulWidget {
  final Publisher publisher;
  final PublisherCovers covers;

  /// The publishers of the next cards, whose covers are fetched along.
  final Iterable<Publisher> upNext;

  final double radius;

  /// The card's own colour, which the covers fade into.
  final Color? color;

  const PublisherShowcaseCard({
    super.key,
    required this.publisher,
    required this.covers,
    this.upNext = const [],
    required this.radius,
    this.color,
  });

  static const double width = 244;

  static double heightOf(BuildContext context, double width) =>
      width / _Frame.stripRatio + _Frame.bodyHeight(context);

  @override
  State<PublisherShowcaseCard> createState() => _PublisherShowcaseCardState();
}

class _PublisherShowcaseCardState extends State<PublisherShowcaseCard> {
  List<Series>? _covers;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(PublisherShowcaseCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.publisher.id != widget.publisher.id) _load();
  }

  Future<void> _load() async {
    final id = widget.publisher.id;
    _covers = widget.covers.peek(id);
    final loading = _covers == null ? widget.covers.load(id) : null;
    for (final next in widget.upNext) {
      widget.covers.load(next.id);
    }
    if (loading == null) return;
    final covers = await loading;
    if (mounted && widget.publisher.id == id) setState(() => _covers = covers);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final publisher = widget.publisher;
    final count = publisher.seriesCount;
    final meta = [
      if (publisher.topMediaType case final type?) SeriesLabels.type(type),
      if (count != null)
        LocalizationService()
            .translate('publisher_series_count')
            .replaceAll('{count}', formatCount(count)),
    ].where((part) => part.isNotEmpty).join(' · ');
    return _Frame(
      radius: widget.radius,
      fill: widget.color ?? c.surface,
      slot: _slot,
      logo: PublisherLogoView(publisher: publisher, size: _Frame.logoSize),
      name: Text(
        publisher.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.sans(
          color: c.text,
          fontSize: _Frame.nameSize,
          fontWeight: FontWeight.w700,
          height: _Frame.line,
        ),
      ),
      meta: Text(
        meta,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.sans(
          color: c.textMuted,
          fontSize: _Frame.metaSize,
          fontWeight: FontWeight.w500,
          height: _Frame.line,
        ),
      ),
    );
  }

  Widget _slot(BuildContext context, int i) {
    final covers = _covers;
    if (covers == null) return const MbSkeleton(radius: 0);
    final color = context.colors.surfaceRaised;
    if (i >= covers.length) return ColoredBox(color: color);
    return ColoredBox(
      color: color,
      child: WidgetUtils.networkImage(
        url: covers[i].coverUrl,
        memCacheWidth: WidgetUtils.decodeWidth(context, 76),
        blurred: WidgetUtils.isRatingBlurred(covers[i].contentRating),
        errorWidget: const SizedBox.shrink(),
      ),
    );
  }
}
