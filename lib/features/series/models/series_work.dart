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

  /// `paperback`, `hardcover`, `digital`…
  final String medium;
  final String edition;
  final String publisher;
  final String isbn;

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
    this.medium = '',
    this.edition = '',
    this.publisher = '',
    this.isbn = '',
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

    final collection = _first(json['collections']);
    final seriesTitle = collection?['title']?.toString();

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
      medium: collection?['medium']?.toString().toLowerCase() ?? '',
      edition: _nameOf(collection?['edition']),
      publisher: _nameOf(collection?['publisher']),
      isbn: _isbn(json['identifiers']),
    );
  }

  static String _nameOf(Object? value) =>
      value is Map ? value['name']?.toString() ?? '' : '';

  static String _isbn(Object? identifiers) {
    if (identifiers is! List) return '';
    for (final i in identifiers.whereType<Map>()) {
      if (i['name'] == 'isbn') return i['id']?.toString() ?? '';
    }
    return '';
  }
}
