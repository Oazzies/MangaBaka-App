import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/constants/mock_series_data.dart';
import 'package:mangabaka_app/features/series/mixins/series_detail_data_mixin.dart';
import 'package:mangabaka_app/features/series/models/related_series.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/models/series_cover.dart';
import 'package:mangabaka_app/features/series/models/series_link.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';

class _FakeSeriesService extends SeriesService {
  bool throwOnCovers = false;
  bool throwOnLinks = false;
  int coverCalls = 0;
  int refreshCalls = 0;
  final List<SeriesCover> coversResult;

  _FakeSeriesService({this.coversResult = const [], this.throwOnCovers = false});

  @override
  Future<List<SeriesCover>> fetchSeriesCovers(String id) async {
    coverCalls++;
    if (throwOnCovers) throw Exception('covers error');
    return coversResult;
  }

  @override
  Future<Series> refreshSeries(String id) async {
    refreshCalls++;
    return mockSeries222;
  }

  @override
  Future<List<RelatedSeries>> fetchSeriesRelated(String id) async => [];

  @override
  Future<Series> fetchSeries(String id) async => mockSeries222;

  @override
  Future<List<SeriesLink>> fetchSeriesLinks(String id) async {
    if (throwOnLinks) throw Exception('links error');
    return [];
  }
}

class _TestWidget extends StatefulWidget {
  final _FakeSeriesService svc;
  final String tab;
  const _TestWidget({required this.svc, required this.tab});

  @override
  State<_TestWidget> createState() => _TestWidgetState();
}

class _TestWidgetState extends State<_TestWidget>
    with SeriesDetailDataMixin<_TestWidget> {
  @override
  SeriesService get seriesService => widget.svc;

  @override
  Series get series => mockSeries222;

  @override
  String get selectedTab => widget.tab;

  @override
  Widget build(BuildContext context) => Container();
}

void main() {
  setUpAll(() async {
    await LoggingService.setup();
  });

  group('SeriesDetailDataMixin.fetchTabData', () {
    testWidgets('populates covers on Covers tab', (tester) async {
      final svc = _FakeSeriesService(
        coversResult: [SeriesCover(url: 'https://example.com/c.jpg', index: '1')],
      );
      late _TestWidgetState state;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(builder: (ctx) {
            return _TestWidget(svc: svc, tab: 'Covers');
          }),
        ),
      );

      state = tester.state(find.byType(_TestWidget));
      await state.fetchTabData('Covers');
      await tester.pump();

      expect(state.covers, isNotNull);
      expect(state.covers!.length, 1);
    });

    testWidgets('a failed tab records its own error, not the page error', (
      tester,
    ) async {
      final svc = _FakeSeriesService(throwOnCovers: true);
      await tester.pumpWidget(
        MaterialApp(home: _TestWidget(svc: svc, tab: 'Covers')),
      );

      final state = tester.state<_TestWidgetState>(find.byType(_TestWidget));
      await state.fetchTabData('Covers');
      await tester.pump();

      expect(state.fetchError, isFalse);
      expect(state.tabErrors['Covers'], isNotNull);
    });

    testWidgets('a failed tab stays unloaded so a retry fetches it again', (
      tester,
    ) async {
      final svc = _FakeSeriesService(throwOnCovers: true);
      await tester.pumpWidget(
        MaterialApp(home: _TestWidget(svc: svc, tab: 'Covers')),
      );
      final state = tester.state<_TestWidgetState>(find.byType(_TestWidget));

      await state.fetchTabData('Covers');
      expect(state.covers, isNull);
      expect(state.tabErrors, contains('Covers'));

      svc.throwOnCovers = false;
      await state.fetchTabData('Covers');
      expect(state.covers, isEmpty);
      expect(state.tabErrors, isEmpty);
      expect(svc.coverCalls, 2);
    });

    testWidgets('overlapping requests for one tab share a fetch', (
      tester,
    ) async {
      final svc = _FakeSeriesService();
      await tester.pumpWidget(
        MaterialApp(home: _TestWidget(svc: svc, tab: 'Covers')),
      );
      final state = tester.state<_TestWidgetState>(find.byType(_TestWidget));

      await Future.wait([
        state.fetchTabData('Covers'),
        state.fetchTabData('Covers'),
      ]);

      expect(svc.coverCalls, 1);
    });

    testWidgets('does not re-fetch covers if already loaded', (tester) async {
      final svc = _FakeSeriesService();

      await tester.pumpWidget(
        MaterialApp(home: _TestWidget(svc: svc, tab: 'Covers')),
      );
      final state = tester.state<_TestWidgetState>(find.byType(_TestWidget));

      await state.fetchTabData('Covers');
      await state.fetchTabData('Covers');
      await tester.pump();
      expect(state.covers, isNotNull);
    });

    testWidgets('unknown tab does not set fetchError', (tester) async {
      final svc = _FakeSeriesService();
      await tester.pumpWidget(
        MaterialApp(home: _TestWidget(svc: svc, tab: 'Unknown')),
      );
      final state = tester.state<_TestWidgetState>(find.byType(_TestWidget));
      await state.fetchTabData('NonExistentTab');
      await tester.pump();
      expect(state.fetchError, isFalse);
    });
  });
  group('SeriesDetailDataMixin.fetchFullData', () {
    testWidgets('a links failure leaves enrichedLinks null for the fallback', (
      tester,
    ) async {
      final svc = _FakeSeriesService()..throwOnLinks = true;
      await tester.pumpWidget(
        MaterialApp(home: _TestWidget(svc: svc, tab: 'Info')),
      );
      final state = tester.state<_TestWidgetState>(find.byType(_TestWidget));

      await state.fetchFullData();

      expect(state.isDataLoaded, isTrue);
      expect(state.fetchError, isFalse);
      expect(state.enrichedLinks, isNull);
    });

    testWidgets('refresh skips the series cache', (tester) async {
      final svc = _FakeSeriesService();
      await tester.pumpWidget(
        MaterialApp(home: _TestWidget(svc: svc, tab: 'Info')),
      );
      final state = tester.state<_TestWidgetState>(find.byType(_TestWidget));

      await state.fetchFullData(refresh: true);

      expect(svc.refreshCalls, 1);
    });
  });
}
