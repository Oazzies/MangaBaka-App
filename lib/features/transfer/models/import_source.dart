import 'package:mangabaka_app/features/transfer/models/import_entry.dart';

/// Where a list can come from, in the order the import offers them.
enum ImportSource {
  aniList(
    'AniList',
    logo: 'assets/import/anilist.png',
    profile: TrackerSite.aniList,
  ),
  myAnimeList(
    'MyAnimeList',
    logo: 'assets/import/myanimelist.png',
    extensions: ['xml', 'gz'],
    exportPage: 'https://myanimelist.net/panel.php?go=export',
  ),
  kitsu('Kitsu', logo: 'assets/import/kitsu.png', profile: TrackerSite.kitsu),
  mangaUpdates(
    'MangaUpdates',
    logo: 'assets/import/mangaupdates.png',
    extensions: ['json', 'txt', 'csv'],
    exportPage: 'https://www.mangaupdates.com/lists/',
    hasSeveralFiles: true,
  ),
  mihon(
    'Mihon',
    logo: 'assets/import/mihon.png',
    extensions: ['tachibk', 'proto', 'gz'],
  ),
  comick(
    'ComicK',
    logo: 'assets/import/comick.webp',
    extensions: ['csv', 'json'],
    exportPage: 'https://comick.dev/export',
  ),
  mangaBaka(
    'MangaBaka',
    logo: 'assets/mangabaka512.png',
    extensions: ['json', 'gz'],
  ),
  file(null);

  const ImportSource(
    this.siteName, {
    this.logo,
    this.profile,
    this.extensions = const [],
    this.exportPage,
    this.hasSeveralFiles = false,
  });

  /// Null for a file of any kind.
  final String? siteName;
  final String? logo;

  /// Set when the list is read by user name instead of from a file.
  final TrackerSite? profile;
  final List<String> extensions;

  /// Where the site hands out its export.
  final String? exportPage;
  final bool hasSeveralFiles;

  static const anyExtension = [
    'txt',
    'csv',
    'json',
    'xml',
    'gz',
    'tachibk',
    'proto',
  ];

  List<String> get fileTypes => extensions.isEmpty ? anyExtension : extensions;

  /// Whether there is something to do before a file can be picked.
  bool get needsStep => profile != null || exportPage != null;
}
