part of 'library_service.dart';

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
