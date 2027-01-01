import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/database/database.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/exceptions/server_api_exception.dart';
import 'package:mangabaka_app/core/network/api_client.dart';
import 'package:mangabaka_app/core/utils/content_rating_filter.dart';
import 'package:mangabaka_app/features/library/services/authorized_api.dart';
import 'package:mangabaka_app/features/library/services/mappers/db_to_api_mapper.dart';
import 'package:mangabaka_app/features/profile/models/year_in_review.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/services/reading_history_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class YearInReviewService {
  /// MangaBaka logs reading since August 2025, so 2026 is the first whole year.
  static const int firstYear = 2026;
  static const String _featuredKey = 'year_in_review_featured';
  static const int _batchLimit = 100;

  final ReadingHistoryService _history;
  final AppDatabase _db;
  final ProfileAuthService _auth;
  final AuthorizedApi _api;
  final DateTime Function() _clock;

  /// Kept until the app closes only: a log that is still filling can change it.
  List<String>? _nothingToFeature;

  YearInReviewService({
    required ReadingHistoryService history,
    required AppDatabase database,
    required ProfileAuthService auth,
    http.Client? client,
    DateTime Function()? clock,
  }) : _history = history,
       _db = database,
       _auth = auth,
       _api = AuthorizedApi(auth: () => auth, client: client),
       _clock = clock ?? DateTime.now;

  /// The years that are over, newest first.
  List<int> get years => [
    for (var year = _clock().year - 1; year >= firstYear; year--) year,
  ];

  /// Last year through January and February, if the account read anything in it that the
  /// settings show. That it did is kept on the device: a year that is over does not change.
  Future<int?> featured() async {
    final now = _clock();
    final year = now.year - 1;
    final account = _auth.cachedProfile?.id;
    if (account == null || now.month > DateTime.february || year < firstYear) {
      return null;
    }
    final hidden = ContentRatingFilter.excludedByPreference();
    final asked = [account, '$year', ...hidden];
    if (listEquals(_nothingToFeature, asked)) return null;
    final prefs = await SharedPreferences.getInstance();
    if (listEquals(prefs.getStringList(_featuredKey), asked)) return year;

    final read = await _history.hasAny(
      DateTime(year),
      (card) =>
          isInYear(card, year) &&
          isReading(card) &&
          !hidden.contains(card.series.contentRating.toLowerCase()),
    );
    if (_auth.cachedProfile?.id != account) return null;
    if (!read) {
      _nothingToFeature = asked;
      return null;
    }
    await prefs.setStringList(_featuredKey, asked);
    return year;
  }

  Future<YearInReview> load(int year) async {
    final owner = (_auth.cachedProfile ?? await _auth.fetchProfile()).id;
    final cards = await _history.since(DateTime(year));
    return buildYearInReview(
      year,
      owner: owner,
      cards: cards,
      library: await _library({
        for (final card in cards)
          if (isInYear(card, year)) card.series.id,
      }),
      hiddenRatings: ContentRatingFilter.excludedByPreference().toSet(),
    );
  }

  /// What of [review] others may see. Asks the account what is public right now, and throws
  /// rather than guess when that fails.
  Future<YearHighlights> shareable(YearInReview review) async {
    final public = await _publicAmong([
      for (final s in review.series)
        if (s.forEveryone) s.series.id,
    ]);
    if (_auth.cachedProfile?.id != review.owner) {
      throw SessionExpiredException();
    }
    return review.shareable(public);
  }

  Future<Map<String, LibraryRead>> _library(Set<String> ids) async {
    final entries = _db.libraryEntriesTable;
    final query = _db.select(entries).join([
      innerJoin(
        _db.seriesTable,
        _db.seriesTable.id.equalsExp(entries.seriesId),
      ),
    ])..where(entries.seriesId.isIn(ids));
    return {
      for (final row in await query.get())
        row.readTable(entries).seriesId: (
          series: DbToApiMapper.seriesFromDb(row.readTable(_db.seriesTable)),
          rating: row.readTable(entries).rating ?? 0,
        ),
    };
  }

  /// The [ids] that are in the library and not private. The library on the device can't tell:
  /// it may still hold a series that was made private or taken out elsewhere.
  Future<Set<String>> _publicAmong(List<String> ids) async {
    const operation = 'check which series are public';
    final public = <String>{};
    for (var i = 0; i < ids.length; i += _batchLimit) {
      final uri = ApiClient.uri('${AppConstants.baseApiUrl}/my/library/batch', {
        'series_id': ids.skip(i).take(_batchLimit),
      });
      final response = await _api.send(
        operation,
        (client, headers) => client.get(uri, headers: headers),
        json: false,
      );
      if (response.statusCode != 200) {
        throw ServerApiException.fromResponse(
          response.statusCode,
          response.body,
          operation: operation,
        );
      }
      public.addAll(
        ApiClient.decode(
          response.body,
          operation: operation,
          parse: (json) => [
            for (final entry in json['data'] as List)
              if (!(entry['is_private'] as bool))
                '${entry['series_id'] as int}',
          ],
        ),
      );
    }
    return public;
  }
}
