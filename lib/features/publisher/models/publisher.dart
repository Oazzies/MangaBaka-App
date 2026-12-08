import 'dart:convert';

import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/utils/json_utils.dart';

export 'package:mangabaka_app/features/publisher/models/publisher_stats.dart';

/// Any variant may be missing; the whole object is null for publishers without artwork.
class PublisherLogo {
  final String? raw;
  final String? urlTemplate;
  final String? x150;
  final String? x250;

  const PublisherLogo({this.raw, this.urlTemplate, this.x150, this.x250});

  static PublisherLogo? fromJson(Object? json) {
    if (json is! Map) return null;
    String? read(String key) {
      final value = json[key]?.toString();
      return (value == null || value.isEmpty) ? null : value;
    }

    final logo = PublisherLogo(
      raw: read('raw'),
      urlTemplate: read('url_template'),
      x150: read('x150'),
      x250: read('x250'),
    );
    return logo.best == null ? null : logo;
  }

  String? get best => x250 ?? x150 ?? raw;

  /// The widths the image CDN serves, per `PublisherV2Logo.url_template` in the API spec.
  static const cdnWidths = [120, 180, 240, 280, 360, 480, 560, 720, 960];

  static int _cdnWidth(int pixels) =>
      cdnWidths.firstWhere((w) => w >= pixels, orElse: () => cdnWidths.last);

  static bool _isSvg(String url) =>
      (Uri.tryParse(url)?.path ?? url).toLowerCase().endsWith('.svg');

  // Same shape as the spec's url_template, for payloads that predate it; png keeps transparency.
  static String _cdnUrl(String source, int width) {
    final encoded = base64Url.encode(utf8.encode(source)).replaceAll('=', '');
    return 'https://cdn.mangabaka.org/plain/w$width/$encoded.png';
  }

  /// An SVG is served as-is at every size and parsing it janks scrolling, so it always goes
  /// through the CDN, which rasterises it.
  String? forWidth(int pixels) {
    final width = _cdnWidth(pixels);
    final template = urlTemplate;
    if (template != null) {
      return template
          .replaceAll('{width}', '$width')
          .replaceAll('{format}', 'png');
    }
    final source = pixels <= 150
        ? (x150 ?? x250 ?? raw)
        : pixels <= 250
        ? (x250 ?? x150 ?? raw)
        : (raw ?? x250 ?? x150);
    if (source == null) return null;
    return _isSvg(source) ? _cdnUrl(source, width) : source;
  }

  Map<String, dynamic> toJson() => {
    'raw': raw,
    'url_template': urlTemplate,
    'x150': x150,
    'x250': x250,
  };
}

class Publisher {
  final String id;
  final String type;
  final String subType;
  final List<PublisherAlias> aliases;
  final String? parentId;
  final String name;
  final List<PublisherLink> links;
  final Publisher? parent;
  final List<Publisher> imprints;
  final int? founded;
  final int? closed;
  final String? description;
  final String? note;

  final String? canonicalUrl;
  final PublisherLogo? logo;
  final List<String> languages;
  final String? countryOfOrigin;
  final int? seriesCount;
  final String? topMediaType;

  Publisher({
    required this.id,
    this.type = '',
    this.subType = '',
    this.aliases = const [],
    this.parentId,
    required this.name,
    this.links = const [],
    this.parent,
    this.imprints = const [],
    this.founded,
    this.closed,
    this.description,
    this.note,
    this.canonicalUrl,
    this.logo,
    this.languages = const [],
    this.countryOfOrigin,
    this.seriesCount,
    this.topMediaType,
  });

  static final RegExp _isoYear = RegExp(r'^(\d{4})-');

  /// The API sends years as ints, strings ("1990"), ISO dates ("1926-08-08", v2) or "" for unknown.
  static int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) {
      final text = value.trim();
      final match = _isoYear.firstMatch(text);
      return int.tryParse(match?.group(1) ?? text);
    }
    return null;
  }

  /// A bad alias, link or imprint costs that row, not the publisher.
  static List<T> _list<T>(Object? raw, T Function(Map<String, dynamic>) parse) {
    if (raw is! List) return const [];
    final out = <T>[];
    for (final item in raw) {
      if (item is! Map) continue;
      try {
        out.add(parse(Map<String, dynamic>.from(item)));
      } catch (e) {
        LoggingService.logger.fine('Skipping malformed publisher row: $e');
      }
    }
    return out;
  }

  factory Publisher.fromJson(Map<String, dynamic> json) {
    final parent = json['parent'];
    return Publisher(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      subType: json['sub_type']?.toString() ?? '',
      aliases: _list(json['aliases'], PublisherAlias.fromJson),
      parentId: json['parent_id']?.toString(),
      name: json['name']?.toString() ?? '',
      links: _list(json['links'], PublisherLink.fromJson),
      parent: parent is Map
          ? Publisher.fromJson(Map<String, dynamic>.from(parent))
          : null,
      imprints: _list(json['imprints'], Publisher.fromJson),
      founded: _asInt(json['founded']),
      closed: _asInt(json['closed']),
      description: json['description']?.toString(),
      note: json['note']?.toString(),
      canonicalUrl: json['canonical_url']?.toString(),
      logo: PublisherLogo.fromJson(json['logo']),
      languages: [
        if (json['languages'] case final List langs)
          for (final l in langs) l.toString(),
      ],
      countryOfOrigin: json['country_of_origin']?.toString(),
      seriesCount: _asInt(json['series_count']),
      topMediaType: json['top_media_type']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type,
      'sub_type': subType,
      'aliases': aliases.map((a) => a.toJson()).toList(),
      'parent_id': parentId,
      'name': name,
      'links': links.map((l) => l.toJson()).toList(),
      'parent': parent?.toJson(),
      'imprints': imprints.map((i) => i.toJson()).toList(),
      'founded': founded,
      'closed': closed,
      'description': description,
      'note': note,
      'canonical_url': canonicalUrl,
      'logo': logo?.toJson(),
      'languages': languages,
      'country_of_origin': countryOfOrigin,
      'series_count': seriesCount,
      'top_media_type': topMediaType,
    };
  }
}

class PublisherLink {
  final String type;
  final String link;
  final String language;

  PublisherLink({
    required this.type,
    required this.link,
    required this.language,
  });

  factory PublisherLink.fromJson(Map<String, dynamic> json) {
    return PublisherLink(
      type: JsonUtils.stringOr(json['type']),
      link: JsonUtils.stringOr(json['link']),
      language: JsonUtils.stringOr(json['language']),
    );
  }

  Map<String, dynamic> toJson() {
    return {'type': type, 'link': link, 'language': language};
  }
}

class PublisherAlias {
  final String language;
  final String type;
  final String title;
  final String? note;

  PublisherAlias({
    required this.language,
    required this.type,
    required this.title,
    this.note,
  });

  factory PublisherAlias.fromJson(Map<String, dynamic> json) {
    return PublisherAlias(
      language: JsonUtils.stringOr(json['language']),
      type: JsonUtils.stringOr(json['type']),
      title: JsonUtils.stringOr(json['title']),
      note: json['note']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {'language': language, 'type': type, 'title': title, 'note': note};
  }
}

class SimilarPublisher {
  final String id;
  final String name;
  final String? canonicalUrl;
  final int hits;
  final double score;

  const SimilarPublisher({
    required this.id,
    required this.name,
    this.canonicalUrl,
    this.hits = 0,
    this.score = 0,
  });

  factory SimilarPublisher.fromJson(Map<String, dynamic> json) =>
      SimilarPublisher(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        canonicalUrl: json['canonical_url']?.toString(),
        hits: JsonUtils.toDouble(json['hits'])?.toInt() ?? 0,
        score: JsonUtils.toDouble(json['score']) ?? 0,
      );
}
