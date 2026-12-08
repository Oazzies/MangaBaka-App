import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/features/browse/models/search_filters.dart';
import 'package:mangabaka_app/features/series/controllers/series_filter_drawer_controller.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';

class _FakeSearchService implements SeriesSearchService {
  Completer<void>? gate;
  bool fail = false;

  @override
  Future<List<Map<String, dynamic>>> getGenres() async {
    await gate?.future;
    if (fail) throw Exception('offline');
    return [
      {'value': 'action', 'label': 'Action'},
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> getTags() async {
    await gate?.future;
    return [
      {'id': 7, 'name': 'Isekai'},
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMetadata implements MetadataService {
  @override
  String? getTagId(String tagName) => tagName == 'Cached' ? '99' : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeSearchService service;
  late SeriesFilterDrawerController controller;

  setUp(() async {
    await resetServiceLocator();
    service = _FakeSearchService();
    controller = SeriesFilterDrawerController(
      vsync: const TestVSync(),
      searchService: service,
    );
  });

  tearDown(() async {
    controller.dispose();
    await resetServiceLocator();
  });

  group('vocabularies', () {
    test('report loading only while the first load runs', () async {
      expect(controller.isLoadingMetadata, isFalse);

      service.gate = Completer<void>();
      var notified = 0;
      controller.addListener(() => notified++);
      final load = controller.loadMetadata();
      expect(controller.isLoadingMetadata, isTrue);
      expect(notified, 1);

      service.gate!.complete();
      await load;
      expect(controller.isLoadingMetadata, isFalse);
      expect(controller.genres.single['value'], 'action');
      expect(controller.tags.single['name'], 'Isekai');
      expect(notified, 2);
    });

    test('a failed load leaves the pickers empty and stops loading', () async {
      service.fail = true;
      await controller.loadMetadata();

      expect(controller.isLoadingMetadata, isFalse);
      expect(controller.genres, isEmpty);
      expect(controller.tags, isEmpty);
    });

    test('a load settling after dispose does not notify', () async {
      final other = SeriesFilterDrawerController(
        vsync: const TestVSync(),
        searchService: service..gate = Completer<void>(),
      );
      final load = other.loadMetadata();
      other.dispose();
      service.gate!.complete();
      await load;
    });
  });

  group('resolveTagId', () {
    test('reads loaded tags case-insensitively', () async {
      await controller.loadMetadata();
      expect(controller.resolveTagId('isekai'), '7');
    });

    test('falls back to the metadata cache, or null without one', () {
      expect(controller.resolveTagId('Cached'), isNull);
      getIt.registerSingleton<MetadataService>(_FakeMetadata());
      expect(controller.resolveTagId('Cached'), '99');
    });

    test('an unknown tag name leaves the filters closed', () {
      controller.toggleTagByName('Nope');
      expect(controller.filters, isNull);
    });
  });

  group('toggles', () {
    test('the first toggle opens the drawer with that value', () {
      controller.toggleGenre('action');
      expect(controller.isOpen, isTrue);
      expect(controller.filters!.genre, ['action']);
      expect(controller.drawerAnimation.isAnimating, isTrue);
    });

    test('toggling a value twice removes it and keeps the others', () {
      controller
        ..toggleType('manga')
        ..toggleType('manhwa')
        ..toggleType('manga');
      expect(controller.filters!.type, ['manhwa']);
    });

    test('each list toggle writes its own field', () async {
      await controller.loadMetadata();
      controller
        ..toggleStatus('releasing')
        ..toggleStaff('Oda')
        ..togglePublisher('Shueisha')
        ..toggleTagByName('Isekai');
      final f = controller.filters!;
      expect(f.status, ['releasing']);
      expect(f.staff, ['Oda']);
      expect(f.publisher, ['Shueisha']);
      expect(f.tag, ['7']);
    });

    test('a year toggles a one-year range on and off', () {
      controller.toggleYear(2001);
      expect(controller.filters!.publishedYearLower, 2001);
      expect(controller.filters!.publishedYearUpper, 2001);

      controller.toggleYear(2001);
      expect(controller.filters!.publishedYearLower, isNull);
      expect(controller.filters!.publishedYearUpper, isNull);
    });

    test('replaceFilters swaps the filters without animating', () {
      controller.replaceFilters(SearchFilters(genre: const ['drama']));
      expect(controller.filters!.genre, ['drama']);
      expect(controller.drawerAnimation.isAnimating, isFalse);
    });
  });

  testWidgets('close clears the filters once the slide-out ends', (
    tester,
  ) async {
    controller.toggleGenre('action');
    await tester.pump(const Duration(milliseconds: 400));
    controller.close();
    expect(controller.filters, isNotNull);
    await tester.pumpAndSettle();
    expect(controller.filters, isNull);
  });
}
