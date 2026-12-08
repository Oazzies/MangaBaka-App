part of 'library_service.dart';

Future<void> _saveEntriesImpl(
  LibraryService self,
  List<api.LibraryEntry> entries,
) async {
  if (entries.isEmpty) return;
  await self._db.transaction(() async {
    await self._db.seriesDao.upsertSeries(
      entries.map((e) => e.series).toList(),
    );
    await self._db.libraryEntriesDao.upsertLibraryEntries(entries);
  });
}

DateTime? _parseAsUtcImpl(String dateStr) {
  if (dateStr.isEmpty) return null;
  final numValue = int.tryParse(dateStr);
  if (numValue != null) {
    if (dateStr.length == 10) {
      return DateTime.fromMillisecondsSinceEpoch(numValue * 1000, isUtc: true);
    }
    if (dateStr.length == 13) {
      return DateTime.fromMillisecondsSinceEpoch(numValue, isUtc: true);
    }
  }
  return DateTime.tryParse(dateStr)?.toUtc();
}

Future<LibraryChangesPage> _fetchChangesImpl(
  LibraryService service,
  String? cursor,
) async {
  final uri = Uri.parse('${AppConstants.baseApiUrlV2}/my/library/changes')
      .replace(
        queryParameters: {
          'limit': '${LibraryService._changesLimit}',
          'cursor': ?cursor,
        },
      );
  service._logger.info('Fetching library changes');

  final response = await service.authorizedApi.send(
    'Fetch library changes',
    (client, headers) => client.get(uri, headers: headers),
    json: false,
  );
  if (response.statusCode == 400) {
    return const LibraryChangesPage(rejected: true);
  }
  if (response.statusCode != 200) {
    service._logger.severe(
      'Fetching library changes failed. Status: ${response.statusCode}',
    );
    throw ApiException(
      message: 'Fetch failed',
      statusCode: response.statusCode,
      code: response.statusCode == 429 ? 'RATE_LIMITED' : null,
    );
  }

  try {
    final body = jsonDecode(response.body);
    final data = body is Map ? body['data'] : null;
    final pagination = body is Map ? body['pagination'] : null;
    if (data is! List) {
      throw ParseException(message: 'Library changes had no data list');
    }
    return LibraryChangesPage(
      items: [
        for (final item in data)
          if (item is Map) item.cast<String, dynamic>(),
      ],
      cursor: pagination is Map ? pagination['cursor']?.toString() : null,
      more: pagination is Map && pagination['more'] == true,
    );
  } on FormatException catch (e, st) {
    service._logger.severe('Failed to parse library changes', e, st);
    throw ParseException(
      message: 'Failed to parse library changes',
      originalError: e,
      stackTrace: st,
    );
  }
}

class LibraryChangesPage {
  final List<Map<String, dynamic>> items;

  final String? cursor;
  final bool more;

  final bool rejected;

  const LibraryChangesPage({
    this.items = const [],
    this.cursor,
    this.more = false,
    this.rejected = false,
  });
}

class FetchPageResult {
  final List<api.LibraryEntry> entries;
  final bool isError;

  final int skipped;
  FetchPageResult({
    required this.entries,
    this.isError = false,
    this.skipped = 0,
  });
}

FetchPageResult _parseLibraryPage(String responseBody) {
  final body = jsonDecode(responseBody);
  final data = body is Map ? body['data'] : null;
  if (data is! List) return FetchPageResult(entries: []);
  // A throw would fail the whole sync, identically on every retry, so bad entries are skipped.
  final entries = <api.LibraryEntry>[];
  var skipped = 0;
  for (final item in data) {
    try {
      entries.add(api.LibraryEntry.fromJson(item as Map<String, dynamic>));
    } catch (e, st) {
      LoggingService.logger.warning('Skipping malformed library entry', e, st);
      skipped++;
    }
  }
  return FetchPageResult(entries: entries, skipped: skipped);
}
