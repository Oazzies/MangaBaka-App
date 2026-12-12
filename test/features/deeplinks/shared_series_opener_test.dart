import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/deeplinks/services/shared_series_opener.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/source_lookup/models/source_link.dart';
import 'package:mangabaka_app/features/source_lookup/models/source_lookup_exception.dart';
import 'package:mangabaka_app/features/source_lookup/services/source_lookup_service.dart';

import '../../support/fixtures.dart';

class _FakeLookup extends Fake implements SourceLookupService {
  final pending = <SourceLink, Completer<Series>>{};

  @override
  Future<Series> resolve(SourceLink link) =>
      (pending[link] ??= Completer<Series>()).future;
}

void main() {
  const a = SourceLink(SeriesSource.anilist, '1');
  const b = SourceLink(SeriesSource.myAnimeList, '2');
  late _FakeLookup lookup;
  late SharedSeriesOpener opener;

  setUp(() {
    lookup = _FakeLookup();
    opener = SharedSeriesOpener(lookup);
  });

  test('the newest share wins whatever order the answers come in', () async {
    final first = opener.resolveLatest(a);
    final second = opener.resolveLatest(b);

    lookup.pending[b]!.complete(Fixtures.series(2));
    lookup.pending[a]!.complete(Fixtures.series(1));

    expect((await second)?.id, Fixtures.series(2).id);
    expect(await first, isNull);
  });

  test('a newer link of another kind drops a lookup in flight', () async {
    final first = opener.resolveLatest(a);
    opener.supersede();
    lookup.pending[a]!.complete(Fixtures.series(1));

    expect(await first, isNull);
  });

  test('a stale failure stays quiet', () async {
    final first = opener.resolveLatest(a);
    opener.supersede();
    lookup.pending[a]!.completeError(
      const SourceLookupException(SourceLookupFailure.notFound),
    );

    expect(await first, isNull);
  });

  test('a current failure reaches the caller', () async {
    final first = opener.resolveLatest(a);
    lookup.pending[a]!.completeError(
      const SourceLookupException(SourceLookupFailure.notFound),
    );

    await expectLater(first, throwsA(isA<SourceLookupException>()));
  });
}
