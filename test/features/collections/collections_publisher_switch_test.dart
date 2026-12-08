import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/collections/models/edition.dart';
import 'package:mangabaka_app/features/collections/screens/collections_browse_screen.dart';
import 'package:mangabaka_app/features/collections/services/collection_service.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';
import 'package:mangabaka_app/features/publisher/services/publisher_search_service.dart';
import 'package:mangabaka_app/features/series/models/series_collection.dart';
import 'package:shared_preferences/shared_preferences.dart';

Publisher _publisher(String id) => Publisher(
  id: id,
  type: 'company',
  subType: 'publisher',
  aliases: const [],
  name: 'Publisher $id',
);

class _Collections extends Fake implements CollectionService {
  final pending = <String, Completer<void>>{};

  @override
  Future<List<Edition>> fetchEditions() async => const [];

  @override
  Future<PagedList<SeriesCollection>> fetchPublisherCollections(
    String publisherId, {
    int page = 1,
    int limit = 25,
  }) async {
    await (pending[publisherId] ??= Completer<void>()).future;
    return PagedList([
      SeriesCollection(
        id: publisherId,
        title: 'Collection of $publisherId',
        format: 'tankobon',
        type: 'manga',
        status: 'ongoing',
        medium: 'print',
        publisherName: 'Publisher $publisherId',
        editionName: '',
        countMain: 1,
      ),
    ], hasNext: false);
  }
}

class _Search extends Fake implements PublisherSearchService {
  @override
  Future<List<Publisher>> searchPublishers({
    String? query,
    int? page,
    int? limit,
    String? sortBy,
  }) async => [_publisher('1'), _publisher('2')];
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    await resetServiceLocator();
    DesktopLayout.debugOverride = false;
  });

  tearDown(() async {
    DesktopLayout.debugOverride = null;
    await resetServiceLocator();
  });

  testWidgets('switching publisher mid-load loads the new one', (tester) async {
    final collections = _Collections();
    getIt
      ..registerSingleton<CollectionService>(collections)
      ..registerSingleton<PublisherSearchService>(_Search());
    await tester.pumpWidget(const MaterialApp(home: CollectionsBrowseScreen()));

    Future<void> pick(String name) async {
      await tester.enterText(find.byType(TextField), 'pub');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      await tester.tap(find.text(name));
      await tester.pump();
    }

    await pick('Publisher 1');
    await tester.tap(find.text('CHANGE'));
    await tester.pump();
    await pick('Publisher 2');

    collections.pending['1']!.complete();
    collections.pending['2']!.complete();
    await tester.pumpAndSettle();

    expect(find.text('Collection of 2'), findsOneWidget);
    expect(find.text('Collection of 1'), findsNothing);
  });
}
