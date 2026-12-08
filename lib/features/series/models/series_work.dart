import 'package:mangabaka_app/core/utils/json_utils.dart';

class SeriesWork {
  final String id;
  final int? seriesId;
  final String? seriesTitle;
  final String subTitle;
  final String countType;
  final String releaseDate;
  final String sequenceString;
  final int pages;
  final String? imageUrl;
  final String? priceString;

  SeriesWork({
    required this.id,
    this.seriesId,
    this.seriesTitle,
    required this.subTitle,
    required this.countType,
    required this.releaseDate,
    required this.sequenceString,
    required this.pages,
    this.imageUrl,
    this.priceString,
  });

  // v1 nests image sizes as `{x1}`, v2 as plain strings; a hard cast on either fails the row.
  static Map? _first(Object? list) =>
      list is List && list.isNotEmpty && list.first is Map
      ? list.first as Map
      : null;

  static String? _sized(Object? size, String key) => switch (size) {
    final String url => url,
    final Map nested => nested[key]?.toString(),
    _ => null,
  };

  factory SeriesWork.fromJson(Map<String, dynamic> json) {
    final image = _first(json['images'])?['image'];
    final img = image is Map
        ? (_sized(image['x250'], 'x1') ??
              _sized(image['x150'], 'x1') ??
              _sized(image['raw'], 'url'))
        : null;

    String? price;
    if (_first(json['price']) case final p?) {
      price = '${p['value']} ${p['iso_code']?.toString().toUpperCase()}';
    }

    final seriesTitle = _first(json['collections'])?['title']?.toString();

    final sid = json['series_id'];
    final int? seriesId = sid is num
        ? sid.toInt()
        : (sid is String ? int.tryParse(sid) : null);

    return SeriesWork(
      id: json['id']?.toString() ?? '',
      seriesId: seriesId,
      seriesTitle: seriesTitle,
      subTitle: json['sub_title']?.toString() ?? '',
      countType: json['count_type']?.toString() ?? '',
      releaseDate: json['release_date']?.toString() ?? '',
      sequenceString: json['sequence_string']?.toString() ?? '',
      pages: JsonUtils.toDouble(json['pages'])?.toInt() ?? 0,
      imageUrl: img,
      priceString: price,
    );
  }
}
