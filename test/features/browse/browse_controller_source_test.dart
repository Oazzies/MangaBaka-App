import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/features/browse/controllers/browse_controller.dart';
import 'package:mangabaka_app/features/browse/models/browse_type.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/browse/services/browse_search_gateway.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/source_lookup/models/source_link.dart';
import 'package:mangabaka_app/features/source_lookup/models/source_lookup_exception.dart';
import 'package:mangabaka_app/features/source_lookup/services/source_lookup_service.dart';

import '../../support/fixtures.dart';

class _CountingGateway extends Fake implements BrowseSearchGateway {
  final queries = <String>[];

  @override
  Future<BrowsePage<Series>> fetchSeries({
    required String query,
    required int page,
    required SearchFilters filters,
    required int alreadyLoaded,
  }) async {
    queries.add(query);
    return BrowsePage(items: [Fixtures.series(3)], total: 1, hasMore: false);
  }

  @override
  Future<BrowsePage<Publisher>> fetchPublishers({
    required String query,
    required int page,
    String? sortBy,
    required int alreadyLoaded,
  }) async => const BrowsePage(items: [], total: 0, hasMore: false);
}

class _FakeLookup extends Fake implements SourceLookupService {
  final pending = <SourceLink, Completer<Series>>{};
  final asked = <SourceLink>[];

  @override
  Future<Series> resolve(SourceLink link) {
    asked.add(link);
    return (pending[link] ??= Completer<Series>()).future;
  }

  void answer(SourceLink link, Series series) =>
      pending[link]!.complete(series);

  void fail(SourceLink link, Object error) =>
      pending[link]!.completeError(error);
}

void main() {
  const anilistUrl = 'https://anilist.co/manga/30013/One-Piece';
  const anilist = SourceLink(SeriesSource.anilist, '30013');
  late _CountingGateway gateway;
  late _FakeLookup lookup;
  late BrowseController controller;

  setUp(() {
    gateway = _CountingGateway();
    lookup = _FakeLookup();
    controller = BrowseController(gateway: gateway, sourceLookup: lookup);
  });

  tearDown(() => controller.dispose());

  void type(String text) {
    controller.searchController.text = text;
    controller.updateSearchQuery(text);
  }

  test('a pasted link resolves at once, without a text search', () async {
    type(anilistUrl);
    expect(controller.isLoading, isTrue);
    expect(lookup.asked, [anilist]);

    lookup.answer(anilist, Fixtures.series(7));
    await pumpEventQueue();

    expect(gateway.queries, isEmpty);
    expect(controller.isLoading, isFalse);
    expect(controller.searchResults.single.id, Fixtures.series(7).id);
    expect(controller.totalResults, 1);
  });

  test('plain text does not look anything up until submit', () async {
    type('one piece');
    expect(lookup.asked, isEmpty);
    expect(gateway.queries, isEmpty);

    expect(await controller.submitSearch(), isNull);
    expect(gateway.queries, ['one piece']);
    expect(lookup.asked, isEmpty);
  });

  test('a link switches the publisher tab back to series', () async {
    controller.setType(BrowseType.publishers);
    await pumpEventQueue();

    type(anilistUrl);
    lookup.answer(anilist, Fixtures.series(1));
    await pumpEventQueue();

    expect(controller.currentType, BrowseType.series);
    expect(controller.searchResults, hasLength(1));
  });

  test('a link with no series shows the localized not-found text', () async {
    type(anilistUrl);
    lookup.fail(
      anilist,
      const SourceLookupException(SourceLookupFailure.notFound),
    );
    await pumpEventQueue();

    expect(
      controller.error,
      LocalizationService().translate('source_link_not_found'),
    );
    expect(controller.searchResults, isEmpty);
    expect(controller.errorRetryable, isFalse);
  });

  test('a network failure maps through ErrorMessages', () async {
    type(anilistUrl);
    final error = NetworkException(message: 'offline');
    lookup.fail(anilist, error);
    await pumpEventQueue();

    expect(controller.error, ErrorMessages.describe(error));
    expect(controller.errorRetryable, isTrue);
  });

  test('an answer for an older link never replaces a newer one', () async {
    const other = SourceLink(SeriesSource.anilist, '3001');
    type('https://anilist.co/manga/300');
    type('https://anilist.co/manga/3001');
    const first = SourceLink(SeriesSource.anilist, '300');

    lookup.answer(other, Fixtures.series(2));
    await pumpEventQueue();
    lookup.answer(first, Fixtures.series(9));
    await pumpEventQueue();

    expect(controller.searchResults.single.id, Fixtures.series(2).id);
  });

  test('submitting a link returns its series to open', () async {
    type(anilistUrl);
    final submitted = controller.submitSearch();
    lookup.answer(anilist, Fixtures.series(4));

    expect((await submitted)?.id, Fixtures.series(4).id);
    expect(gateway.queries, isEmpty);
  });

  test('submitting a link that fails returns nothing to open', () async {
    type(anilistUrl);
    final submitted = controller.submitSearch();
    lookup.fail(
      anilist,
      const SourceLookupException(SourceLookupFailure.notFound),
    );

    expect(await submitted, isNull);
  });
}
