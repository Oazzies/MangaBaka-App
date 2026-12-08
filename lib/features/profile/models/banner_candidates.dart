import 'package:mangabaka_app/features/series/models/series_cover.dart';

/// `banner_image_id` takes "a series image (cover or banner)", and an image needs an id to be sent.
const _bannerTypes = ['banner', 'volume'];

/// [allowedRatings] empty allows every rating, as the content preferences setting does.
List<SeriesCover> bannerCandidates(
  List<SeriesCover> images, {
  required Iterable<String> allowedRatings,
}) {
  final allowed = allowedRatings.where((r) => r.isNotEmpty).toSet();
  return [
    for (final type in _bannerTypes)
      for (final i in images)
        if (i.type == type &&
            i.id != null &&
            i.url != null &&
            (allowed.isEmpty || allowed.contains(i.contentRating)))
          i,
  ];
}
