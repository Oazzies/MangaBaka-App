import 'package:mangabaka_app/features/series/models/series_titles.dart';

enum ProfileBannerSource { series, upload }

/// Which part of the banner image fills the 4:1 box; `zoom` below 100 shows more of it.
class ProfileBannerFrame {
  final int x;
  final int y;
  final int zoom;

  const ProfileBannerFrame({this.x = 50, this.y = 50, this.zoom = 100});

  static const centered = ProfileBannerFrame();

  factory ProfileBannerFrame.fromJson(Object? json) {
    if (json is! Map) return centered;
    return ProfileBannerFrame(
      x: _int(json['x']) ?? centered.x,
      y: _int(json['y']) ?? centered.y,
      zoom: _int(json['zoom']) ?? centered.zoom,
    );
  }

  Map<String, dynamic> toJson() => {'x': x, 'y': y, 'zoom': zoom};

  @override
  bool operator ==(Object other) =>
      other is ProfileBannerFrame &&
      other.x == x &&
      other.y == y &&
      other.zoom == zoom;

  @override
  int get hashCode => Object.hash(x, y, zoom);
}

class ProfileBannerSeries {
  final int id;
  final String canonicalUrl;
  final SeriesTitles titles;
  final String type;
  final String contentRating;

  const ProfileBannerSeries({
    required this.id,
    required this.canonicalUrl,
    required this.titles,
    required this.type,
    required this.contentRating,
  });

  static ProfileBannerSeries? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = _int(json['id']);
    if (id == null) return null;
    return ProfileBannerSeries(
      id: id,
      canonicalUrl: json['canonical_url']?.toString() ?? '',
      titles: SeriesTitles.fromJson(json.cast<String, dynamic>()),
      type: json['type']?.toString() ?? '',
      contentRating: json['content_rating']?.toString() ?? '',
    );
  }
}

class ProfileBanner {
  final ProfileBannerSource source;
  final int? imageId;
  final int? seriesId;
  final String url;

  /// [url] cropped to the frame by wsrv.nl.
  final String croppedUrl;

  /// Null for an upload: the API rates only catalog images.
  final String? contentRating;
  final int width;
  final int height;
  final ProfileBannerSeries? series;

  const ProfileBanner({
    required this.source,
    this.imageId,
    this.seriesId,
    required this.url,
    required this.croppedUrl,
    this.contentRating,
    required this.width,
    required this.height,
    this.series,
  });

  /// Null for no banner, and for a source this version does not know.
  static ProfileBanner? fromJson(Object? json) {
    if (json is! Map) return null;
    final source = switch (json['source']) {
      'series' => ProfileBannerSource.series,
      'upload' => ProfileBannerSource.upload,
      _ => null,
    };
    final url = json['url']?.toString() ?? '';
    if (source == null || url.isEmpty) return null;
    final cropped = json['cropped_url']?.toString() ?? '';
    final rating = json['content_rating']?.toString();
    return ProfileBanner(
      source: source,
      imageId: _int(json['image_id']),
      seriesId: _int(json['series_id']),
      url: url,
      croppedUrl: cropped.isEmpty ? url : cropped,
      contentRating: (rating == null || rating.isEmpty) ? null : rating,
      width: _int(json['width']) ?? 0,
      height: _int(json['height']) ?? 0,
      series: ProfileBannerSeries.fromJson(json['series']),
    );
  }

  /// [contentPreferences] is the allow-list setting; empty allows every rating.
  bool allowedBy(Iterable<String> contentPreferences) {
    final rating = contentRating;
    if (rating == null) return true;
    final allowed = contentPreferences.where((r) => r.isNotEmpty).toSet();
    return allowed.isEmpty || allowed.contains(rating);
  }

  /// wsrv.nl takes `w` and `output` on top of the crop it was given.
  String sizedUrl(int width) {
    final uri = Uri.tryParse(croppedUrl);
    if (uri == null || !uri.hasQuery) return croppedUrl;
    return '$croppedUrl&w=$width&output=webp';
  }
}

int? _int(Object? value) => switch (value) {
  final num n => n.toInt(),
  final String s => int.tryParse(s.trim()),
  _ => null,
};
