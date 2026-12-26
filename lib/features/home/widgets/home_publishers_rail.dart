import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/features/home/services/publisher_covers.dart';
import 'package:mangabaka_app/features/home/widgets/home_rail.dart';
import 'package:mangabaka_app/features/home/widgets/publisher_showcase_card.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';
import 'package:mangabaka_app/features/publisher/screens/publisher_detail_screen.dart';

/// A discovery extra: it disappears on failure or an empty result rather than showing an error.
class HomePublishersRail extends StatelessWidget {
  final List<Publisher> publishers;
  final PublisherCovers covers;
  final bool loading;
  final VoidCallback? onViewAll;

  const HomePublishersRail({
    super.key,
    required this.publishers,
    required this.covers,
    this.loading = false,
    this.onViewAll,
  });

  static const int _skeletonCount = 4;
  static const double _width = PublisherShowcaseCard.width;

  @override
  Widget build(BuildContext context) {
    final skeleton = loading && publishers.isEmpty;
    if (!skeleton && publishers.isEmpty) return const SizedBox.shrink();
    return HomeRailFrame(
      title: LocalizationService().translate('popular_publishers'),
      onViewAll: onViewAll,
      height: PublisherShowcaseCard.heightOf(context, _width),
      itemWidth: _width,
      skeleton: skeleton,
      itemCount: skeleton ? _skeletonCount : publishers.length,
      itemBuilder: (context, i) => SizedBox(
        width: _width,
        child: skeleton
            ? const PublisherShowcaseSkeleton(radius: AppConstants.cardRadius)
            : MbEntrance(
                index: i,
                child: MbTappable(
                  pressedScale: 0.97,
                  onTap: () => PublisherDetailScreen.open(
                    context,
                    id: publishers[i].id,
                    publisher: publishers[i],
                  ),
                  child: PublisherShowcaseCard(
                    publisher: publishers[i],
                    covers: covers,
                    upNext: publishers.skip(i + 1).take(2),
                    radius: AppConstants.cardRadius,
                  ),
                ),
              ),
      ),
    );
  }
}
