enum ExportFormat {
  mangaBaka('json', 'application/json'),
  myAnimeList('xml', 'application/xml'),
  csv('csv', 'text/csv'),
  plain('txt', 'text/plain');

  const ExportFormat(this.extension, this.mimeType);

  final String extension;
  final String mimeType;
}

class LibraryExport {
  const LibraryExport({
    required this.text,
    required this.count,
    this.leftOut = const [],
  });

  final String text;

  /// How many series are in it.
  final int count;

  /// Titles the format has no way to name, such as a series without a MyAnimeList page.
  final List<String> leftOut;
}
