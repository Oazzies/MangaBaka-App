import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/features/collections/screens/collection_detail_screen.dart';
import 'package:mangabaka_app/features/collections/services/collection_service.dart';
import 'package:mangabaka_app/features/series/models/series_collection.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/test_app.dart';

class _Works extends Fake implements CollectionService {
  final int perPage;
  final requested = <int>[];
  bool fail = false;
  bool priced = false;

  _Works(this.perPage);

  @override
  Future<PagedList<SeriesWork>> fetchCollectionWorks(
    String collectionId, {
    int page = 1,
    int limit = 30,
  }) async {
    requested.add(page);
    if (fail) throw Exception('offline');
    return PagedList([
      for (var i = 0; i < perPage; i++)
        SeriesWork(
          id: '$page-$i',
          subTitle: 'Vol $page-$i',
          countType: 'volume',
          releaseDate: priced ? '2026-10-16' : '',
          priceString: priced ? '\$12.99' : null,
          sequenceString: '$i',
          pages: 0,
        ),
    ], hasNext: page < 3);
  }
}

final _collection = SeriesCollection(
  id: 'c1',
  title: 'Collection',
  format: 'tankobon',
  type: 'manga',
  status: 'ongoing',
  medium: 'print',
  publisherName: 'Publisher',
  editionName: 'Standard Edition',
  countMain: 3,
);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SettingsManager.resetForTesting();
    await SettingsManager().init();
    await resetServiceLocator();
  });

  tearDown(resetServiceLocator);

  Future<_Works> pump(WidgetTester tester, int perPage) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final works = _Works(perPage);
    getIt.registerSingleton<CollectionService>(works);
    await tester.pumpWidget(
      MaterialApp(home: CollectionDetailScreen(collection: _collection)),
    );
    await tester.pumpAndSettle();
    return works;
  }

  testWidgets('a first page shorter than the screen still pages on', (
    tester,
  ) async {
    final works = await pump(tester, 1);
    expect(works.requested, [1, 2, 3]);
  });

  testWidgets('scrolling after a failure waits for the retry button', (
    tester,
  ) async {
    final works = await pump(tester, 30);
    works.fail = true;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -20000));
    await tester.pumpAndSettle();
    final afterFailure = works.requested.length;

    await tester.drag(find.byType(CustomScrollView), const Offset(0, 300));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(works.requested.length, afterFailure);

    works.fail = false;
    await tester.ensureVisible(find.byType(MbSecondaryButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(MbSecondaryButton));
    await tester.pumpAndSettle();
    expect(works.requested.length, greaterThan(afterFailure));
  });

  group('a volume with a date and a price fits its tile', () {
    setUpAll(loadAppFonts);

    for (final (width, scale) in [
      (360.0, 1.0),
      (393.0, 0.85),
      (393.0, 1.0),
      (412.0, 1.3),
      (412.0, 2.0),
      (1300.0, 1.0),
    ]) {
      testWidgets('$width wide, text ×$scale', (tester) async {
        tester.view
          ..physicalSize = Size(width, 1200)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        getIt.registerSingleton<CollectionService>(_Works(6)..priced = true);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(inkPalette, showTooltips: false),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: CollectionDetailScreen(collection: _collection),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('\$12.99'), findsWidgets);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
