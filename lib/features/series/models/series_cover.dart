class SeriesCover {
  /// The image id `banner_image_id` takes.
  final int? id;
  final String? type;
  final String? language;
  final String? note;
  final String? index;
  final String? url;
  final String? urlX150;
  final String? urlX250;
  final String? urlX350;
  final String? contentRating;
  final int? width;
  final int? height;

  SeriesCover({
    this.id,
    this.type,
    this.language,
    this.note,
    this.index,
    this.url,
    this.urlX150,
    this.urlX250,
    this.urlX350,
    this.contentRating,
    this.width,
    this.height,
  });

  factory SeriesCover.fromJson(Map<String, dynamic> json) {
    final raw = json['image']?['raw'];
    return SeriesCover(
      id: json['id'] is num ? (json['id'] as num).toInt() : null,
      type: json['type']?.toString() ?? '',
      language: json['language']?.toString() ?? '',
      note: json['note']?.toString(),
      index: json['index']?.toString() ?? '',
      url: json['image']?['raw']?['url']?.toString(),
      urlX150: json['image']?['x150']?['x1']?.toString(),
      urlX250: json['image']?['x250']?['x1']?.toString(),
      urlX350: json['image']?['x350']?['x1']?.toString(),
      contentRating: json['content_rating']?.toString(),
      width: raw is Map && raw['width'] is num
          ? (raw['width'] as num).toInt()
          : null,
      height: raw is Map && raw['height'] is num
          ? (raw['height'] as num).toInt()
          : null,
    );
  }
}
