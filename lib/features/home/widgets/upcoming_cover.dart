import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/design/mb_cover.dart';
import 'package:mangabaka_app/features/home/models/upcoming_data.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';

/// The best cover known for a work, or a book where there is none, marked when in the library.
class UpcomingCover extends StatelessWidget {
  final UpcomingData data;
  final SeriesWork work;
  final double width;
  final double radius;

  /// False where the card already says the series is in the library.
  final bool markLibrary;

  const UpcomingCover({
    super.key,
    required this.data,
    required this.work,
    required this.width,
    this.radius = 14,
    this.markLibrary = true,
  });

  @override
  Widget build(BuildContext context) {
    final cover = _cover(context);
    if (!markLibrary || !data.isInLibrary(work)) return cover;
    final inset = width < 100 ? 4.0 : 6.0;
    return Stack(
      children: [
        cover,
        Positioned(
          top: inset,
          right: inset,
          child: const UpcomingLibraryMark(),
        ),
      ],
    );
  }

  Widget _cover(BuildContext context) {
    final url = data.coverFor(work);
    if (url == null) {
      return Container(
        width: width,
        height: width * 1.5,
        decoration: BoxDecoration(
          color: context.colors.surfaceRaised,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Icon(
          Icons.book_outlined,
          size: 20,
          color: context.colors.textMuted,
        ),
      );
    }
    return MbCover(
      url: url,
      width: width,
      radius: radius,
      memCacheWidth: WidgetUtils.decodeWidth(context, width),
      blurred: WidgetUtils.isRatingBlurred(
        data.seriesOf(work)?.contentRating ?? '',
      ),
    );
  }
}

class UpcomingLibraryMark extends StatelessWidget {
  const UpcomingLibraryMark({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: context.colors.accent,
      borderRadius: BorderRadius.circular(7),
    ),
    child: Icon(
      Icons.bookmark_rounded,
      size: 13,
      color: context.colors.onAccent,
    ),
  );
}
