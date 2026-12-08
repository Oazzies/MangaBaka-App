import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/features/collections/screens/work_detail_screen.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';

class WorkTapTarget extends StatelessWidget {
  final SeriesWork work;
  final Widget child;
  final String? originSeriesId;
  final String? originCollectionId;

  const WorkTapTarget({
    super.key,
    required this.work,
    required this.child,
    this.originSeriesId,
    this.originCollectionId,
  });

  @override
  Widget build(BuildContext context) {
    if (work.id.isEmpty) return child;
    return MbTappable(
      pressedScale: 0.985,
      onTap: () => WorkDetailScreen.open(
        context,
        id: work.id,
        initial: work,
        originSeriesId: originSeriesId,
        originCollectionId: originCollectionId,
      ),
      child: child,
    );
  }
}
