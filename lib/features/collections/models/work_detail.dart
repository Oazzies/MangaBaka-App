import 'package:mangabaka_app/core/utils/json_utils.dart';
import 'package:mangabaka_app/features/collections/models/edition.dart';
import 'package:mangabaka_app/features/series/models/series_collection.dart';
import 'package:mangabaka_app/features/series/models/series_link.dart';

class WorkIdentifier {
  final String name;
  final String value;

  const WorkIdentifier({required this.name, required this.value});
}

/// `GET /v1/works/{id}/full` (`V1_Work_Full`).
class WorkDetail {
  final String id;
  final String seriesId;
  final String seriesTitle;
  final String seriesContentRating;
  final String sequence;
  final String subTitle;
  final String releaseDate;
  final int? pages;
  final String? coverUrl;
  final String? coverRating;
  final List<WorkIdentifier> identifiers;
  final List<String> prices;
  final (double, double)? trimMm;
  final String chapters;
  final String partOfVolume;
  final String revision;
  final String note;
  final String description;
  final List<SeriesLink> links;
  final List<SeriesCollection> collections;
  final List<Edition> editions;

  const WorkDetail({
    required this.id,
    required this.seriesId,
    this.seriesTitle = '',
    this.seriesContentRating = '',
    this.sequence = '',
    this.subTitle = '',
    this.releaseDate = '',
    this.pages,
    this.coverUrl,
    this.coverRating,
    this.identifiers = const [],
    this.prices = const [],
    this.trimMm,
    this.chapters = '',
    this.partOfVolume = '',
    this.revision = '',
    this.note = '',
    this.description = '',
    this.links = const [],
    this.collections = const [],
    this.editions = const [],
  });

  /// The collection's title is in the language this work was published in.
  String get collectionTitle =>
      collections.isNotEmpty && collections.first.title.isNotEmpty
      ? collections.first.title
      : seriesTitle;

  static String _text(Object? value) => value?.toString().trim() ?? '';

  static List<Map<String, dynamic>> _maps(Object? list) => list is List
      ? list.whereType<Map>().map((m) => m.cast<String, dynamic>()).toList()
      : const [];

  static String _price(Map<String, dynamic> p) {
    final value = JsonUtils.toDouble(p['value']);
    final code = _text(p['iso_code']).toUpperCase();
    if (value == null || code.isEmpty) return '';
    final amount = value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(2);
    return '$amount $code';
  }

  static (double, double)? _trim(Object? trim) {
    if (trim is! Map) return null;
    final w = JsonUtils.toDouble(trim['w_mm']);
    final h = JsonUtils.toDouble(trim['h_mm']);
    return w == null || h == null || w <= 0 || h <= 0 ? null : (w, h);
  }

  factory WorkDetail.fromJson(Map<String, dynamic> json) {
    final images = _maps(json['images']);
    final image =
        images.where((i) => i['type'] == 'volume').firstOrNull ??
        images.firstOrNull;
    final imageMap = image?['image'];
    final cover = imageMap is Map
        ? JsonUtils.getCover({'cover': imageMap})
        : '';
    final series = json['series'] is Map ? json['series'] as Map : const {};
    final description = json['description'];
    final collectionMaps = _maps(json['collections']);
    final editions = <String, Edition>{};
    for (final c in collectionMaps) {
      final e = c['edition'];
      if (e is! Map) continue;
      final edition = Edition.fromJson(e.cast<String, dynamic>());
      if (edition.id.isNotEmpty && edition.name.isNotEmpty) {
        editions.putIfAbsent(edition.id, () => edition);
      }
    }

    return WorkDetail(
      id: _text(json['id']),
      seriesId: _text(json['series_id']),
      seriesTitle: _text(series['title']),
      seriesContentRating: _text(series['content_rating']),
      sequence: _text(json['sequence_string']),
      subTitle: _text(json['sub_title']),
      releaseDate: _text(json['release_date']),
      pages: JsonUtils.toDouble(json['pages'])?.toInt(),
      coverUrl: cover.isEmpty ? null : cover,
      coverRating: image == null ? null : _text(image['content_rating']),
      identifiers: [
        for (final i in _maps(json['identifiers']))
          if (_text(i['id']).isNotEmpty)
            WorkIdentifier(name: _text(i['name']), value: _text(i['id'])),
      ],
      prices: [
        for (final p in _maps(json['price']))
          if (_price(p) case final s when s.isNotEmpty) s,
      ],
      trimMm: _trim(json['trim']),
      chapters: _text(json['inc_chapters']),
      partOfVolume: _text(json['part_of_volume']),
      revision: _text(json['revision']),
      note: _text(json['note']),
      description: description is Map ? _text(description['desc']) : '',
      links: [
        for (final l in _maps(json['links']))
          if (_text(l['link']).isNotEmpty)
            SeriesLink(
              id: '',
              url: _text(l['link']),
              name: '',
              nameDisplay: '',
              type: _text(l['type']),
              language: l['language']?.toString(),
            ),
      ],
      collections: collectionMaps.map(SeriesCollection.fromJson).toList(),
      editions: editions.values.toList(),
    );
  }
}
