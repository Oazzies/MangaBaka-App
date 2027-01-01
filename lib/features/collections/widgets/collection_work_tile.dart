import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';

/// Tiles as tall as their cover and text, whatever the text size.
class CollectionWorkGridDelegate
    extends SliverGridDelegateWithMaxCrossAxisExtent {
  final double textHeight;

  const CollectionWorkGridDelegate({required this.textHeight})
    : super(maxCrossAxisExtent: 156, mainAxisSpacing: 18, crossAxisSpacing: 14);

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) {
    final base = super.getLayout(constraints) as SliverGridRegularTileLayout;
    final height =
        base.childCrossAxisExtent / CollectionWorkTile.coverRatio + textHeight;
    return SliverGridRegularTileLayout(
      crossAxisCount: base.crossAxisCount,
      mainAxisStride: height + mainAxisSpacing,
      crossAxisStride: base.crossAxisStride,
      childMainAxisExtent: height,
      childCrossAxisExtent: base.childCrossAxisExtent,
      reverseCrossAxis: base.reverseCrossAxis,
    );
  }

  @override
  bool shouldRelayout(CollectionWorkGridDelegate oldDelegate) =>
      oldDelegate.textHeight != textHeight || super.shouldRelayout(oldDelegate);
}

class CollectionWorkTile extends StatelessWidget {
  static const double coverRatio = 2 / 3;
  static const double _gap = 8;

  final SeriesWork work;

  const CollectionWorkTile({super.key, required this.work});

  /// Three lines: the number, the date and the price.
  static double textHeight(BuildContext context) =>
      _gap + MediaQuery.textScalerOf(context).scale(1) * 55;

  @override
  Widget build(BuildContext context) {
    final label = work.sequenceString.isNotEmpty
        ? '${LocalizationService().translate('abbr_volume')} ${work.sequenceString}'
        : (work.subTitle.isNotEmpty ? work.subTitle : work.countType);
    final cover = work.imageUrl;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: coverRatio,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: cover != null && cover.isNotEmpty
                ? WidgetUtils.networkImage(
                    url: cover,
                    fit: BoxFit.cover,
                    memCacheWidth: 300,
                  )
                : ColoredBox(
                    color: context.colors.surfaceRaised,
                    child: Icon(
                      Icons.book_outlined,
                      color: context.colors.textMuted,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: _gap),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.display(
            color: context.colors.text,
            fontSize: 13,
          ),
        ),
        if (work.releaseDate.isNotEmpty)
          Text(
            work.releaseDate,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.sans(
              color: context.colors.textMuted,
              fontSize: 12,
            ),
          ),
        if (work.priceString != null)
          Text(
            work.priceString!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.sans(
              color: context.colors.textMuted,
              fontSize: 12,
            ),
          ),
      ],
    );
  }
}
