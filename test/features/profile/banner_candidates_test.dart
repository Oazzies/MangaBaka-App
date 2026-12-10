import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/profile/models/banner_candidates.dart';
import 'package:mangabaka_app/features/series/models/series_cover.dart';

SeriesCover _image(int id, String type, {String rating = 'safe'}) =>
    SeriesCover(
      id: id,
      type: type,
      url: 'https://img.example/$id.jpg',
      contentRating: rating,
    );

void main() {
  test('only banners and covers, banners first, as banner_image_id takes', () {
    final images = [
      for (final (i, type) in const [
        'volume',
        'chapter',
        'banner',
        'other',
        'audiobook',
        'season',
        'volume_back',
      ].indexed)
        _image(i, type),
    ];
    expect(
      [
        for (final i in bannerCandidates(images, allowedRatings: const []))
          i.type,
      ],
      ['banner', 'volume'],
    );
  });

  test('an image without an id, or of a hidden rating, is not offered', () {
    final images = [
      SeriesCover(type: 'banner', url: 'https://img.example/x.jpg'),
      _image(1, 'banner', rating: 'erotica'),
      _image(2, 'volume'),
    ];
    expect(
      [
        for (final i in bannerCandidates(
          images,
          allowedRatings: const ['safe'],
        ))
          i.id,
      ],
      [2],
    );
  });
}
