enum SeriesSource {
  anilist('anilist'),
  myAnimeList('my-anime-list'),
  mangaUpdates('manga-updates'),
  kitsu('kitsu'),
  animePlanet('anime-planet');

  final String apiPath;

  const SeriesSource(this.apiPath);
}

class SourceLink {
  final SeriesSource source;
  final String id;

  /// MangaUpdates' old numeric `series.html?id=` ids, which `/v1/source` does not know.
  final bool legacyId;

  const SourceLink(this.source, this.id, {this.legacyId = false});

  bool get isKitsuSlug =>
      source == SeriesSource.kitsu && int.tryParse(id) == null;

  @override
  bool operator ==(Object other) =>
      other is SourceLink &&
      other.source == source &&
      other.id == id &&
      other.legacyId == legacyId;

  @override
  int get hashCode => Object.hash(source, id, legacyId);

  @override
  String toString() => 'SourceLink(${source.apiPath}/$id)';
}
